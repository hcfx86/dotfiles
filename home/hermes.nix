# Hermes Agent (Nous Research), the coding agent on the workstation, through OpenRouter.
#
# The OpenRouter key lives in the login keyring (libsecret), unlocked at login,
# so `hermes` and `hermes-acp` start without prompts, in a terminal or from
# nvim (agentic.nvim, nvim/lua/plugins/ai.lua). SSM keeps the copy of record
# (the parameter name is read from ~/.config/hermes-agent/openrouter-key-param):
# `hermes-key-sync` copies it into the keyring, once and after each rotation.
#
# No gateway and no backend service: Hermes runs only when started.
{
  config,
  lib,
  pkgs,
  hermes-agent,
  ...
}:

let
  hermesPackage = config.services.hermes-agent.package;
  secretTool = "${pkgs.libsecret}/bin/secret-tool";
  # The keyring item's attributes.
  keyAttributes = "service hermes-agent key openrouter-api-key";

  # Copies the key from SSM into the keyring and checks it with OpenRouter. The
  # one step that needs AWS, so the one that may ask for an MFA code. The key
  # goes from SSM to the keyring through pipes, never through argv or the
  # terminal.
  keySync = pkgs.writeShellApplication {
    name = "hermes-key-sync";
    runtimeInputs = [
      pkgs.bash
      pkgs.awscli2
      pkgs.jq
      pkgs.curl
      pkgs.coreutils
    ];
    text = ''
      profile_file=${config.home.homeDirectory}/.config/hermes-agent/aws-profile
      param_file=${config.home.homeDirectory}/.config/hermes-agent/openrouter-key-param
      [ -r "$profile_file" ] || { echo "hermes-key-sync: missing $profile_file" >&2; exit 1; }
      [ -r "$param_file" ] || { echo "hermes-key-sync: missing $param_file" >&2; exit 1; }
      creds=$(${config.home.homeDirectory}/dotfiles/scripts/infra/aws-assume "$(cat "$profile_file")")
      eval "$creds"
      aws ssm get-parameter --region eu-south-2 \
        --name "$(cat "$param_file")" \
        --with-decryption --query Parameter.Value --output text |
        tr -d '\n' |
        ${secretTool} store --label "OpenRouter key for Hermes" ${keyAttributes}

      # Label and limit only: the label shows the key's first and last
      # characters, nothing more.
      ${secretTool} lookup ${keyAttributes} |
        sed 's/^/Authorization: Bearer /' |
        curl -fsS -H @- https://openrouter.ai/api/v1/key |
        jq -r '"hermes-key-sync: stored \(.data.label), limit $\(.data.limit) \(.data.limit_reset)"'
    '';
  };

  # A key already in the environment wins.
  wrapper =
    name:
    pkgs.writeShellScript name ''
      if [ -z "''${OPENROUTER_API_KEY:-}" ]; then
        if ! OPENROUTER_API_KEY=$(${secretTool} lookup ${keyAttributes}) || [ -z "$OPENROUTER_API_KEY" ]; then
          echo "${name}: no OpenRouter key in the keyring. Run hermes-key-sync." >&2
          exit 1
        fi
        export OPENROUTER_API_KEY
      fi
      exec ${hermesPackage}/bin/${name} "$@"
    '';

  # SOUL.md is Hermes's only always-loaded user file, so the ai steering rules
  # (shared with Kiro and Claude) go there, after the persona. The Kiro-only
  # frontmatter is dropped.
  steering =
    name:
    let
      text = builtins.readFile (../ai/.kiro/steering + "/${name}");
    in
    lib.removePrefix "\n" (builtins.head (builtins.match "---\n.*\n---\n(.*)" text));

  soul =
    lib.concatStringsSep "\n\n" (
      [ (lib.trim (builtins.readFile ../ai/hermes/SOUL.md)) ]
      ++ lib.mapAttrsToList (name: _: lib.trim (steering name)) (builtins.readDir ../ai/.kiro/steering)
    )
    + "\n";

  # The package with its two entry points swapped for the wrappers. The rest
  # (hermes-agent, the legacy runner) is linked as is.
  wrappedPackage = pkgs.symlinkJoin {
    name = "hermes-agent-openrouter-${hermesPackage.version or "unstable"}";
    paths = [ hermesPackage ];
    postBuild = ''
      rm $out/bin/hermes $out/bin/hermes-acp
      ln -s ${wrapper "hermes"} $out/bin/hermes
      ln -s ${wrapper "hermes-acp"} $out/bin/hermes-acp
    '';
  };
in
{
  imports = [ hermes-agent.homeManagerModules.default ];

  programs.hermes-agent = {
    enable = true;
    package = wrappedPackage;
  };

  home.packages = [ keySync ];

  # Custom Hermes skills live in dotfiles and are linked out of the store so
  # they stay editable and versioned. Bundled skills ship with Hermes itself.
  home.file = {
    ".hermes/skills/renovate-pr-triage" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/ai/hermes/skills/renovate-pr-triage";
      force = true;
    };
    ".hermes/skills/software-development/terraform-infra" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/ai/hermes/skills/software-development/terraform-infra";
      force = true;
    };
    ".hermes/skills/software-development/kubernetes-cluster-triage" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/ai/hermes/skills/software-development/kubernetes-cluster-triage";
      force = true;
    };
    ".hermes/skills/software-development/nix-dotfiles" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/ai/hermes/skills/software-development/nix-dotfiles";
      force = true;
    };
  };

  # Only for the declarative config.yaml: no gateway, and backend.mode stays
  # "none". The module marks the config managed, so Hermes refuses to edit it
  # (`hermes config set`, /model --global, "always" approvals); changes go here.
  services.hermes-agent = {
    enable = true;
    hermesHomeFiles."SOUL.md" = soul;
    settings = {
      model = {
        provider = "openrouter";
        # Cheap and good at coding, troubleshooting and docs. Canonical slugs
        # and the allowed models are managed in the infrastructure repo.
        default = "deepseek/deepseek-v4.1-flash-1214";
      };
      # When the default fails, the strongest open-weight coder.
      fallback_model = {
        provider = "openrouter";
        model = "moonshotai/kimi-k3.1-pro";
      };
      provider_routing = {
        # The account policy already refuses hosts that train on prompts.
        data_collection = "deny";
        # Only hosts that support the request's parameters (tools, above all).
        require_parameters = true;
      };
      # Commands run here, as the current user. Every one that matches a dangerous pattern
      # waits for an answer; there's no "always" allowlist, the config being
      # managed.
      terminal = {
        backend = "local";
        # Where hermes was started, the repo being worked on. The module's
        # default is workingDirectory, the home directory.
        cwd = ".";
      };
      approvals = {
        mode = "manual";
        # Refused outright, even when approved. The agent runs as the user, with the
        # session bus, so it could otherwise read the keyring (this key, and
        # the kp* helpers' cached KeePassXC master password), KeePassXC, and
        # the AWS and SSH credentials. These match shell commands only, and
        # only literally: a cheap tripwire, not a boundary.
        deny = [
          "*secret-tool*"
          "*keepassxc-cli*"
          "*/.aws*"
          "*/.ssh*"
        ];
      };
      # Nix updates it, not `hermes update`.
      updates.check = false;
    };
  };
}
