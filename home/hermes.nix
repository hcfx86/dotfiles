# Hermes Agent (Nous Research), the coding agent on the workstation, through
# OpenRouter. The whole agent runs in a rootless Podman container: the sandbox
# data dir and ~/src are mounted rw; ~/dotfiles, the host Nix store and profile
# bins are mounted read-only, as are the generated config, steering and skills.
#
# The OpenRouter key lives in the login keyring (libsecret), unlocked at login,
# and the host wrapper passes it into the container environment; the sandbox
# has no keyring, SSH, kube cache or Podman socket mounted. SSM keeps the copy
# of record (the parameter name comes from local/identifiers.nix):
# `hermes-key-sync` copies it into the keyring, once and after each rotation.
#
# No gateway and no backend service: Hermes runs only when started.
{
  config,
  lib,
  pkgs,
  identifiers,
  hermes-agent,
  ...
}:

let
  hermesPackage = config.services.hermes-agent.package;
  secretTool = "${pkgs.libsecret}/bin/secret-tool";
  # The keyring item's attributes.
  keyAttributes = "service hermes-agent key openrouter-api-key";

  dotfiles = "${config.home.homeDirectory}/dotfiles";
  srcDir = "${config.home.homeDirectory}/src";
  profileBin = "${config.home.profileDirectory}/bin";
  systemBin = "/run/current-system/sw/bin";
  sandboxData = "${config.home.homeDirectory}/.local/share/hermes-sandbox";
  sandboxKubeconfig = "${config.home.homeDirectory}/.local/state/hermes-sandbox/kubeconfig";

  # Keep in step with hermes-agent's flake input (v1.1.0); the image is the
  # upstream Docker release, pinned by digest.
  hermesImage = "docker.io/nousresearch/hermes-agent@sha256:38afae4252f6dddc5a5121f478819e5e87a74ef7b0d9ee8be660209aaa69c068";

  # Copies the key from SSM into the keyring and checks it with OpenRouter. Uses
  # the caller's active AWS session (e.g. after awsume), so the profile is not
  # hardcoded here. The key goes from SSM to the keyring through pipes, never
  # through argv or the terminal.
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
      aws ssm get-parameter --region eu-south-2 \
        --name ${lib.escapeShellArg identifiers.hermes.openrouterKeyParam} \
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
    # Commands run inside the container. Every one that matches a dangerous
    # pattern waits for an answer; there's no "always" allowlist, the config
    # being managed.
    terminal = {
      backend = "local";
    };
    approvals = {
      mode = "manual";
      # Refused outright, even when approved. These match shell commands only,
      # and only literally: a cheap tripwire on top of the container boundary.
      deny = [
        "*secret-tool*"
        "*keepassxc-cli*"
        "*/.aws*"
        "*/.ssh*"
        "*/.kube*"
      ];
    };
    # Right is swallowed while a next-prompt suggestion is pending, because the
    # binding reads a never-assigned `_input_area` (upstream #173306, fixed via
    # PR #173570 — unaudited at this pin). Turn the ghost text off until then.
    display.prompt_suggestions = false;
    # Nix updates it, not `hermes update`.
    updates.check = false;
    # Dotfiles skills mounted read-only; bundled skills live inside the image.
    skills.external_dirs = [ "/opt/data/external_skills" ];
  };

  sandboxConfig = pkgs.writeText "hermes-sandbox-config.yaml" (
    builtins.toJSON (settings // { _config_version = 61; })
  );
  sandboxSoul = pkgs.writeText "hermes-sandbox-SOUL.md" soul;
  sandboxManaged = pkgs.writeText "hermes-sandbox-managed" "home-manager";
  sandboxKubectl = pkgs.writeShellScript "hermes-sandbox-kubectl" ''
    exec ${pkgs.kubectl}/bin/kubectl "$@"
  '';

  # One wrapper per entry point. The container's userns maps its `hermes` user
  # (uid/gid 10000) to the host user, so files created in the mounts stay yours;
  # mounting the canonical skills dir ro breaks startup sync, so curated skills
  # are an external read-only dir and the sandbox's own skills dir is writable.
  wrapper =
    name:
    pkgs.writeShellScript name ''
      set -euo pipefail

      if [ -z "''${OPENROUTER_API_KEY:-}" ]; then
        if ! OPENROUTER_API_KEY=$(${secretTool} lookup ${keyAttributes}) || [ -z "$OPENROUTER_API_KEY" ]; then
          echo "${name}: no OpenRouter key in the keyring. Run hermes-key-sync." >&2
          exit 1
        fi
      fi
      export OPENROUTER_API_KEY

      kube="''${HERMES_SANDBOX_KUBE:-0}"
      if [ "$#" -gt 0 ] && [ "$1" = "--kube" ]; then
        kube=1
        shift
      fi

      data=${lib.escapeShellArg sandboxData}
      mkdir -p "$data" "$data/external_skills"
      # Bind-mount target files must exist or rootless Podman creates them
      # owned by the subuid before mounting over.
      touch "$data/config.yaml" "$data/SOUL.md" "$data/.managed"

      # Git identity is local commit metadata, not a credential; keep it in the
      # sandbox from the host's config so commits use the same identity. Update
      # only those two keys so sandbox-specific aliases/settings in .gitconfig
      # survive the next launch.
      gitName=$(${pkgs.git}/bin/git config --global user.name || true)
      gitEmail=$(${pkgs.git}/bin/git config --global user.email || true)
      if [ -n "$gitName" ] && [ -n "$gitEmail" ]; then
        ${pkgs.git}/bin/git config --file "$data/.gitconfig" user.name "$gitName"
        ${pkgs.git}/bin/git config --file "$data/.gitconfig" user.email "$gitEmail"
      fi

      # Same absolute paths keep ACP file:// URIs and edit paths aligned with
      # the host; workdir follows the caller's project when it is mounted.
      cwd=$(pwd -P)
      workdir=${lib.escapeShellArg srcDir}
      case "$cwd" in
        ${lib.escapeShellArg srcDir}|${lib.escapeShellArg srcDir}/*|${lib.escapeShellArg dotfiles}|${lib.escapeShellArg dotfiles}/*)
          workdir="$cwd"
          ;;
      esac

      args=(
        run --rm
        --userns=keep-id:uid=10000,gid=10000
        --workdir "$workdir"
        -e OPENROUTER_API_KEY
        -e "TERM=''${TERM:-xterm-256color}"
        # Image PATH first so hermes/hermes-acp stay the image's; host tools are
        # appended from read-only Nix profiles (no credentials or sockets).
        -e "PATH=/opt/hermes/bin:/opt/hermes/.venv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:${systemBin}:${profileBin}"
        -e "NIX_CONFIG=experimental-features = nix-command flakes"
        -v "$data:/opt/data"
        -v ${lib.escapeShellArg sandboxConfig}:/opt/data/config.yaml:ro
        -v ${lib.escapeShellArg sandboxSoul}:/opt/data/SOUL.md:ro
        -v ${lib.escapeShellArg sandboxManaged}:/opt/data/.managed:ro
        -v ${lib.escapeShellArg "${dotfiles}/ai/skills"}:/opt/data/external_skills:ro
        -v ${lib.escapeShellArg "${srcDir}:${srcDir}:rw"}
        -v ${lib.escapeShellArg "${dotfiles}:${dotfiles}:ro"}
        -v /nix/store:/nix/store:ro
        -v ${lib.escapeShellArg "${systemBin}:${systemBin}:ro"}
        -v ${lib.escapeShellArg "${profileBin}:${profileBin}:ro"}
      )

      # rustup toolchains live outside the Nix store; read-only is enough unless
      # the agent explicitly needs to add a toolchain (then it can use /opt/data).
      rustupDir=${lib.escapeShellArg "${config.home.homeDirectory}/.rustup"}
      if [ -d "$rustupDir" ]; then
        args+=(
          -v "$rustupDir:/opt/rustup:ro"
          -e RUSTUP_HOME=/opt/rustup
        )
      fi

      if [ "$kube" = 1 ]; then
        if [ ! -r ${lib.escapeShellArg sandboxKubeconfig} ]; then
          echo "${name}: no sandbox kubeconfig; run hermes-kube-token first" >&2
          exit 1
        fi
        args+=(
          -v ${lib.escapeShellArg sandboxKubeconfig}:/opt/data/kubeconfig:ro
          -v ${lib.escapeShellArg sandboxKubectl}:/usr/local/bin/kubectl:ro
          -e KUBECONFIG=/opt/data/kubeconfig
        )
      fi

      ${lib.optionalString (name == "hermes-acp") ''
        set -- hermes-acp "$@"
      ''}
      if [ "${name}" = "hermes-acp" ] || [ ! -t 0 ] || [ ! -t 1 ]; then
        args+=(-i)
      else
        args+=(-it)
      fi

      exec podman "''${args[@]}" ${lib.escapeShellArg hermesImage} "$@"
    '';

  # SOUL.md is Hermes's only always-loaded user file, so the ai steering rules
  # (shared with Kiro) go there, after the persona. The Kiro-only
  # frontmatter is dropped.
  steering =
    name:
    let
      text = builtins.readFile (../ai/steering + "/${name}");
    in
    lib.removePrefix "\n" (builtins.head (builtins.match "---\n.*\n---\n(.*)" text));

  soul =
    lib.concatStringsSep "\n\n" (
      [ (lib.trim (builtins.readFile ../ai/hermes/SOUL.md)) ]
      ++ lib.mapAttrsToList (name: _: lib.trim (steering name)) (builtins.readDir ../ai/steering)
    )
    + "\n";

  # Shared with Kiro (~/.kiro/skills); Hermes keeps the category dir.
  link = path: config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/${path}";
  aiSkills = import ./ai-skills.nix {
    inherit lib;
    root = ../ai/skills;
  };
  hermesSkillLinks = lib.listToAttrs (
    map (
      skill:
      lib.nameValuePair ".hermes/skills/${skill.rel}" {
        source = link "ai/skills/${skill.rel}";
        force = true;
      }
    ) aiSkills
  );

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

  # Shared skills live in dotfiles and are linked out of the store so they stay
  # editable and versioned. Bundled skills ship with Hermes itself.
  home.file = hermesSkillLinks;

  # Only for the declarative config.yaml: no gateway, and backend.mode stays
  # "none". The module marks the config managed, so Hermes refuses to edit it
  # (`hermes config set`, /model --global, "always" approvals); changes go here.
  services.hermes-agent = {
    enable = true;
    hermesHomeFiles."SOUL.md" = soul;
    settings = settings // {
      _config_version = 61;
    };
  };
}
