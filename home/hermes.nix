# Hermes Agent (Nous Research), the coding agent on workstation, through OpenRouter.
#
# The OpenRouter key is never on disk here. `hermes` and `hermes-acp` are
# wrappers that read it from SSM (/ssm/prefix/workstation/hermes-openrouter-api-key,
# created by terraform-infra/openrouter) on every start, through aws-assume in a
# subshell, so the AWS credentials never reach Hermes or the commands it runs.
# Rotating the key is a `terraform apply -replace` there; the next start here
# picks it up.
#
# No gateway and no backend service: Hermes runs only when started, in a
# terminal or from nvim (agentic.nvim, nvim/lua/plugins/ai.lua).
{
  config,
  lib,
  pkgs,
  hermes-agent,
  ...
}:

let
  hermesPackage = config.services.hermes-agent.package;

  # Prints the key on stdout. Without a cached MFA session, aws-assume asks for
  # a code on the terminal; with none (setsid below), it fails instead.
  fetchKey = pkgs.writeShellScript "hermes-openrouter-key" ''
    set -euo pipefail
    export PATH=${
      lib.makeBinPath [
        pkgs.bash
        pkgs.awscli2
        pkgs.jq
        pkgs.coreutils
      ]
    }
    if ! creds=$(${config.home.homeDirectory}/dotfiles/scripts/infra/aws-assume aws-profile); then
      echo "hermes: no AWS session for aws-profile. Run \`awsume aws-profile\` in a terminal, then retry." >&2
      exit 1
    fi
    eval "$creds"
    aws ssm get-parameter --region eu-south-2 \
      --name /ssm/prefix/workstation/hermes-openrouter-api-key \
      --with-decryption --query Parameter.Value --output text
  '';

  # A key already in the environment wins, so a shell that has one doesn't
  # hit SSM again. $1 is the real binary; `detach` runs the fetch without a
  # controlling terminal, for nvim, where an MFA prompt would land in the UI.
  wrapper =
    name: detach:
    pkgs.writeShellScript name ''
      if [ -z "''${OPENROUTER_API_KEY:-}" ]; then
        OPENROUTER_API_KEY=$(${lib.optionalString detach "${pkgs.util-linux}/bin/setsid --wait "}${fetchKey} </dev/null) || exit 1
        export OPENROUTER_API_KEY
      fi
      exec ${hermesPackage}/bin/${name} "$@"
    '';

  # The package with its two entry points swapped for the wrappers. The rest
  # (hermes-agent, the legacy runner) is linked as is.
  wrappedPackage = pkgs.symlinkJoin {
    name = "hermes-agent-openrouter-${hermesPackage.version or "unstable"}";
    paths = [ hermesPackage ];
    postBuild = ''
      rm $out/bin/hermes $out/bin/hermes-acp
      ln -s ${wrapper "hermes" false} $out/bin/hermes
      ln -s ${wrapper "hermes-acp" true} $out/bin/hermes-acp
    '';
  };
in
{
  imports = [ hermes-agent.homeManagerModules.default ];

  programs.hermes-agent = {
    enable = true;
    package = wrappedPackage;
  };

  # Only for the declarative config.yaml: no gateway, and backend.mode stays
  # "none". The module marks the config managed, so Hermes refuses to edit it
  # (`hermes config set`, /model --global, "always" approvals); changes go here.
  services.hermes-agent = {
    enable = true;
    settings = {
      model = {
        provider = "openrouter";
        # Cheap and good at coding, troubleshooting and docs. Canonical slugs
        # and the allowed models: terraform-infra/openrouter/models.tf.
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
      # Commands run here, as user. Every one that matches a dangerous pattern
      # waits for an answer; there's no "always" allowlist, the config being
      # managed.
      terminal = {
        backend = "local";
        # Where hermes was started, the repo being worked on. The module's
        # default is workingDirectory, the home directory.
        cwd = ".";
      };
      approvals.mode = "manual";
      # Nix updates it, not `hermes update`.
      updates.check = false;
    };
  };
}
