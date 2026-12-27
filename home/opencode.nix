# OpenCode (anomalyco), the coding agent on the workstation, through OpenRouter.
# The whole agent runs in a rootless Podman container: the sandbox data dir and
# ~/src are mounted rw; ~/dotfiles, the host Nix store and profile bins are
# mounted read-only, as are the generated config, instructions and skills.
#
# The OpenRouter key lives in the login keyring (libsecret), unlocked at login,
# and the host wrapper passes it into the container environment; the sandbox
# has no keyring, SSH, kube cache or Podman socket mounted. SSM keeps the copy
# of record (the parameter name comes from local/identifiers.nix):
# `opencode-key-sync` copies it into the keyring, once and after each rotation.
#
# The container (opencode-sandbox) is long-lived: every session and ACP client
# execs into the same container, so they share one server/data dir. No host
# service runs; the container starts on first use.
{
  config,
  lib,
  pkgs,
  identifiers,
  ...
}:

let
  secretTool = "${pkgs.libsecret}/bin/secret-tool";
  # The keyring item's attributes; `opencode-key-sync` stores the same pair.
  keyAttributes = "service opencode key openrouter-api-key";

  dotfiles = "${config.home.homeDirectory}/dotfiles";
  srcDir = "${config.home.homeDirectory}/src";
  profileBin = "${config.home.profileDirectory}/bin";
  systemBin = "/run/current-system/sw/bin";
  sandboxData = "${config.home.homeDirectory}/.local/share/opencode-sandbox";

  # Upstream Docker release, pinned by digest. The image is Alpine plus the
  # opencode binary and ripgrep; the wrapper overrides its entrypoint to keep
  # the container alive, and runs `opencode` from the image's PATH.
  opencodeImage = "ghcr.io/anomalyco/opencode:2.3.0@sha256:998e3e184c650e603d8bacb5cbeaeb090837078262c25521a7136b0375d2b652";

  # Copies the key from SSM into the keyring and checks it with OpenRouter. Uses
  # the caller's active AWS session (e.g. after awsume), so the profile is not
  # hardcoded here. The key goes from SSM to the keyring through pipes, never
  # through argv or the terminal.
  keySync = pkgs.writeShellApplication {
    name = "opencode-key-sync";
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
        ${secretTool} store --label "OpenRouter key for OpenCode" ${keyAttributes}

      # Label and limit only: the label shows the key's first and last
      # characters, nothing more.
      ${secretTool} lookup ${keyAttributes} |
        sed 's/^/Authorization: Bearer /' |
        curl -fsS -H @- https://openrouter.ai/api/v1/key |
        jq -r '"opencode-key-sync: stored \(.data.label), limit $\(.data.limit) \(.data.limit_reset)"'
    '';
  };

  # Main work routes through Switchyard's default pair, chosen from the
  # top-spend models that pass the account's OpenRouter allowlist; `auto`
  # needs no judge call, so requests stay inside the open-weight pool.
  # Maintenance agents are pinned to the cheap fast model so titles, summaries
  # and compaction never pay routing overhead or land on a large model.
  settings = {
    "$schema" = "https://opencode.ai/config.json";
    model = "openrouter/nvidia/switchyard";
    agents = {
      title.model = "openrouter/qwen/qwen4-35b-a3b";
      summary.model = "openrouter/qwen/qwen4-35b-a3b";
      compaction.model = "openrouter/qwen/qwen4-35b-a3b";
    };
    providers = {
      openrouter = {
        models = {
          # Switchyard picks its own efficient/capable pair from the allowlist.
          "nvidia/switchyard" = {
            modelID = "nvidia/switchyard";
            name = "Switchyard";
            capabilities = {
              tools = true;
              input = [
                "text"
                "image"
              ];
              output = [ "text" ];
            };
            body = {
              plugins = [
                {
                  id = "switchyard-router";
                  algorithm = "auto";
                }
              ];
            };
          };
        };
      };
    };
    share = "disabled";
    update = "disable";
    shell = "${systemBin}/bash";
    skills = [ "/opt/data/external_skills" ];
    permissions = [ ];
  };

  # Theme is terminal-derived and follows the terminal appearance, so the TUI
  # does not override the terminal palette.
  cliSettings = {
    "$schema" = "https://opencode.ai/v2/cli.json";
    theme = {
      name = "system";
      mode = "system";
    };
  };

  # Steering files are shared with Kiro; their frontmatter is Kiro-only, so
  # OpenCode gets the bodies joined as its global AGENTS.md.
  readSteering =
    name:
    let
      text = builtins.readFile (../ai/steering + "/${name}");
    in
    lib.removePrefix "\n" (builtins.head (builtins.match "---\n.*\n---\n(.*)" text));
  instructions =
    lib.concatStringsSep "\n\n" (
      lib.mapAttrsToList (name: _: lib.trim (readSteering name)) (builtins.readDir ../ai/steering)
    )
    + "\n";

  sandboxConfig = pkgs.writeText "opencode-sandbox-config.json" (builtins.toJSON settings);
  sandboxCli = pkgs.writeText "opencode-sandbox-cli.json" (builtins.toJSON cliSettings);
  sandboxInstructions = pkgs.writeText "opencode-sandbox-AGENTS.md" instructions;

  containerName = "opencode-sandbox";
  # Bind mounts are fixed at container creation, so the wrapper recreates the
  # container when these inputs change. Bump the version when the create-time
  # args change in a way the listed paths do not capture.
  sandboxSpec = builtins.hashString "sha256" (
    builtins.toJSON [
      1
      opencodeImage
      sandboxConfig
      sandboxCli
      sandboxInstructions
      sandboxData
      dotfiles
      srcDir
      systemBin
      profileBin
      "${config.home.homeDirectory}/.rustup"
    ]
  );

  # One wrapper, exec'ing into the long-lived container. The container's userns
  # maps its uid/gid 10000 to the host user, so files created in the mounts stay
  # yours; mounting the canonical skills dir ro breaks startup sync, so curated
  # skills are an external read-only dir and the sandbox's own skills dir is
  # writable.
  wrapper = pkgs.writeShellScriptBin "opencode" ''
    set -euo pipefail

    if [ -z "''${OPENROUTER_API_KEY:-}" ]; then
      if ! OPENROUTER_API_KEY=$(${secretTool} lookup ${keyAttributes}) || [ -z "$OPENROUTER_API_KEY" ]; then
        echo "opencode: no OpenRouter key in the keyring. Run opencode-key-sync." >&2
        exit 1
      fi
    fi
    export OPENROUTER_API_KEY

    data=${lib.escapeShellArg sandboxData}
    mkdir -p "$data" "$data/external_skills" "$data/.config/opencode"
    # Bind-mount target files must exist or rootless Podman creates them
    # owned by the subuid before mounting over.
    touch "$data/.config/opencode/opencode.json" "$data/.config/opencode/AGENTS.md" "$data/.config/opencode/cli.json"

    # Git identity is local commit metadata, not a credential; keep it in the
    # sandbox from the host's config so commits use the same identity. Update
    # only those two keys so sandbox-specific aliases/settings in .gitconfig
    # survive the next launch.
    gitName=$(${pkgs.git}/bin/git config --global --includes user.name || true)
    gitEmail=$(${pkgs.git}/bin/git config --global --includes user.email || true)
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

    container=${lib.escapeShellArg containerName}
    image=${lib.escapeShellArg opencodeImage}
    spec=${lib.escapeShellArg sandboxSpec}
    # Image PATH first so `opencode` stays the image's; host tools are appended
    # from read-only Nix profiles (no credentials or sockets).
    path="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:${systemBin}:${profileBin}"

    # rustup toolchains live outside the Nix store; read-only is enough unless
    # the agent explicitly needs to add a toolchain (then it can use /opt/data).
    rustupDir=${lib.escapeShellArg "${config.home.homeDirectory}/.rustup"}
    rustup_mount=()
    if [ -d "$rustupDir" ]; then
      rustup_mount=(-v "$rustupDir:/opt/rustup:ro" -e RUSTUP_HOME=/opt/rustup)
    fi

    # One container, created on first use and reused by every session. stdout
    # belongs to the command (opencode acp's JSON-RPC stream), so setup output
    # stays off it. A changed spec replaces the container, which ends any
    # session attached to it.
    (
      ${pkgs.util-linux}/bin/flock 9
      # podman run -d leaves a container (conmon) alive for the container's
      # lifetime; close the lock fd for podman so the inherited lock does not
      # outlive this block and block every later wrapper invocation.
      podman() { command podman "$@" 9>&-; }
      if podman container inspect "$container" >/dev/null 2>&1; then
        current=$(podman container inspect -f '{{ index .Config.Labels "opencode-sandbox.spec" }}' "$container" 2>/dev/null || true)
        if [ "$current" != "$spec" ]; then
          echo "opencode: sandbox spec changed, recreating $container" >&2
          podman rm -f "$container" >/dev/null
        fi
      fi
      if podman container inspect "$container" >/dev/null 2>&1; then
        if [ "$(podman container inspect -f '{{ .State.Running }}' "$container")" != true ]; then
          podman start "$container" >/dev/null
        fi
      else
        run_args=(
          -d
          --name "$container"
          --label "opencode-sandbox.spec=$spec"
          --userns=keep-id:uid=10000,gid=10000
          --entrypoint /bin/sh
          -e OPENROUTER_API_KEY
          -e "TERM=''${TERM:-xterm-256color}"
          -e "PATH=$path"
          -e "NIX_CONFIG=experimental-features = nix-command flakes"
          -e HOME=/opt/data
          -v "$data:/opt/data"
          -v ${lib.escapeShellArg sandboxConfig}:/opt/data/.config/opencode/opencode.json:ro
          -v ${lib.escapeShellArg sandboxCli}:/opt/data/.config/opencode/cli.json:ro
          -v ${lib.escapeShellArg sandboxInstructions}:/opt/data/.config/opencode/AGENTS.md:ro
          -v ${lib.escapeShellArg "${dotfiles}/ai/skills"}:/opt/data/external_skills:ro
          -v ${lib.escapeShellArg "${srcDir}:${srcDir}:rw"}
          -v ${lib.escapeShellArg "${dotfiles}:${dotfiles}:ro"}
          -v /nix/store:/nix/store:ro
          -v ${lib.escapeShellArg "${systemBin}:${systemBin}:ro"}
          -v ${lib.escapeShellArg "${profileBin}:${profileBin}:ro"}
        )
        run_args+=("''${rustup_mount[@]}")
        # The image's ENTRYPOINT is opencode; replace it with a keep-alive.
        podman run "''${run_args[@]}" "$image" -c 'while true; do sleep 3600; done' >/dev/null
      fi
    ) 9>"$data/.podman-container.lock"

    exec_args=(
      --user 10000:10000
      --workdir "$workdir"
      -e OPENROUTER_API_KEY
      -e "TERM=''${TERM:-xterm-256color}"
      -e "PATH=$path"
      -e "NIX_CONFIG=experimental-features = nix-command flakes"
      -e HOME=/opt/data
    )
    if [ -d "$rustupDir" ]; then
      exec_args+=(-e RUSTUP_HOME=/opt/rustup)
    fi
    if [ ! -t 0 ] || [ ! -t 1 ]; then
      exec_args+=(-i)
    else
      exec_args+=(-it)
    fi

    exec podman exec "''${exec_args[@]}" "$container" opencode "$@"
  '';
in
{
  home.packages = [
    wrapper
    keySync
  ];
}
