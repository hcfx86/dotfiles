# Home Manager config shared by the NixOS workstation (home/linux.nix) and the
# Mac (home/darwin.nix). Packages listed here are everything the configs in
# this repo shell out to on both platforms.
{
  config,
  lib,
  pkgs,
  pkgs-unstable,
  identifiers,
  ...
}:

let
  # zsh/.zshenv ($DOTFILES) and hosts/workstation/configuration.nix (root's
  # vimrc) assume the same checkout path.
  dotfiles = "${config.home.homeDirectory}/dotfiles";

  # Out-of-store: edits apply without a rebuild, and nvim can write its pack
  # lockfile back into the repo.
  link = path: config.lib.file.mkOutOfStoreSymlink "${dotfiles}/${path}";

  # File by file, so whatever else the agents keep in ~/.kiro stays out of the
  # repo.
  linkEach =
    src: dest:
    lib.mapAttrs' (
      name: _: lib.nameValuePair "${dest}/${name}" { source = link "ai/${src}/${name}"; }
    ) (builtins.readDir (../ai + "/${src}"));

  # The same skills serve Kiro (flat ~/.kiro/skills/<name>) and Hermes (category
  # dirs kept under ~/.hermes/skills).
  aiSkills = import ./ai-skills.nix {
    inherit lib;
    root = ../ai/skills;
  };
  kiroSkillLinks = lib.listToAttrs (
    map (
      skill: lib.nameValuePair ".kiro/skills/${skill.name}" { source = link "ai/skills/${skill.rel}"; }
    ) aiSkills
  );
in
{
  home.stateVersion = "26.11";

  home.packages = with pkgs; [
    # Shell
    tmux
    fzf # also fzf-lua's backend
    ripgrep # fzf-lua live grep
    fd # fzf-lua file picker
    tree
    lesspipe
    cbonsai
    jq # scripts/infra/aws-assume
    awscli2 # scripts/infra/aws-assume
    keepassxc # keepassxc-cli for the kp*/totp helpers in zsh/.zsh_aliases
    curl
    git
    gh
    git-lfs # git/.gitconfig's [filter "lfs"]
    pipx

    # Neovim and what its LSP/formatter/linter configs call by name
    pkgs-unstable.neovim # 0.13; the 26.11 release stays on 0.12
    tree-sitter # nvim-treesitter builds parsers with it
    lua-language-server
    stylua
    luajitPackages.luacheck
    prettier
    prettierd
    nodejs # npm, for per-project prettier plugins (see README)
    shfmt
    shellcheck
    bash-language-server
    yamlfmt
    ruff
    markdownlint-cli2
    terraform
    packer # builds the cluster's Talos snapshots
    terraform-ls
    tflint
    nixd
    nixfmt

    # Go
    go
    gopls
    gofumpt
    gotools # goimports
    golangci-lint
    delve # nvim-dap's Go adapter

    # Day-to-day tools outside the nvim/shell configs
    ansible
    kubebuilder
    kubectl
    kubelogin-oidc # kubectl oidc-login: the cluster's Cloudflare Access login
    kubernetes-helm
    helm-docs
    kubeconform # validates rendered helm/k8s manifests
    go-task # task, the Taskfile runner
    pyright
    snyk
    yaml-language-server

    # Rust: toolchains and rust-analyzer come from rustup itself (README)
    rustup
    cargo-deny

    nerd-fonts.jetbrains-mono
  ];

  home.file = {
    ".zshenv".source = link "zsh/.zshenv";
    ".zprofile".source = link "zsh/.zprofile";
    ".zshrc".source = link "zsh/.zshrc";
    ".zsh_aliases".source = link "zsh/.zsh_aliases";
    # Derived from local/identifiers.nix; edit that file and rebuild, not these.
    ".zshenv.local" = {
      text = ''
        export KEEPASS_DB=${identifiers.keepassDb}
        export GOPRIVATE="${identifiers.goPrivate}"
        typeset -A TOTP_ENTRIES
        TOTP_ENTRIES=(${
          lib.concatStringsSep " " (
            lib.mapAttrsToList (
              name: entry: "${lib.escapeShellArg name} ${lib.escapeShellArg entry}"
            ) identifiers.totpEntries
          )
        })
      '';
    };
    ".config/cluster-access/kubeconfig-param".text = identifiers.cluster.kubeconfigParam + "\n";
    ".config/cluster-access/talosconfig-param".text = identifiers.cluster.talosconfigParam + "\n";

    ".tmux.conf".source = link "tmux/.tmux.conf";
    ".is_vim.sh".source = link "tmux/.is_vim.sh";
    ".pane_label.sh".source = link "tmux/.pane_label.sh";

    ".gitconfig".source = link "git/.gitconfig";
    # Gitignored, per machine. Git skips a missing include, so a dangling link
    # is harmless.
    ".gitconfig.local".source = link "git/.gitconfig.local";

    ".curl-format.txt".source = link "curl/.curl-format.txt";
  }
  // linkEach "steering" ".kiro/steering"
  // kiroSkillLinks;

  xdg.configFile = {
    "nvim".source = link "nvim/.config/nvim";
    "ghostty".source = link "ghostty/.config/ghostty";
  };

  # One fixed path on both OSes for zsh/.zshrc to load the plugins from.
  xdg.dataFile = {
    "zsh/plugins/zsh-syntax-highlighting".source =
      "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";
    "zsh/plugins/zsh-autosuggestions".source =
      "${pkgs.zsh-autosuggestions}/share/zsh/plugins/zsh-autosuggestions";
    "zsh/plugins/zsh-completions".source = "${pkgs.zsh-completions}/share/zsh/site-functions";
  };
}
