export EDITOR="nvim"
export VISUAL="nvim"

export CLICOLOR=1

export KEEPASS_DB=~/Nextcloud/.keepass/localvault.kdbx

export DOTFILES="$HOME/dotfiles"

# colored GCC warnings and errors
export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

export MANPAGER='nvim +Man!'

export SSH_ENV="$HOME/.ssh/agent-environment"

export GOPRIVATE="gitlab.feedzai.com,git.hcf.zone"

export UNAME_STRING=$(uname -s)

# Interactive shells (e.g. new tmux windows): set PATH so we don't need a login shell.
# Tmux uses non-login shell by default; this avoids slow .zprofile on every new window.
# `-o interactive`, not `-t 0`: stdin isn't always a tty in interactive shells (e.g. tmux panes).
if [[ -o interactive ]]; then
    # Inside the interactive guard so non-interactive shells skip the work.
    # rustup comes from Nix, so there's no ~/.cargo/env; this is `cargo install`'s target.
    export PATH=~/.cargo/bin:$PATH
    export PATH=~/.local/bin:$PATH
    [[ -d ~/.dotnet ]] && export PATH=~/.dotnet:$PATH
    export PATH=$DOTFILES/scripts/hcf/:$PATH
    case "$UNAME_STRING" in
        Darwin*)
            # Hardcoded equivalent of `eval "$(/opt/homebrew/bin/brew shellenv)"`.
            # Shelling out to the brew wrapper forks a process (~280ms on this
            # machine, where EndpointSecurity/Gatekeeper tax every fork/exec) on
            # every interactive shell -- i.e. every tmux pane/window. The output
            # is static, so we inline it. Re-run `brew shellenv` and update these
            # if the Homebrew prefix ever moves.
            export HOMEBREW_PREFIX="/opt/homebrew"
            export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
            export HOMEBREW_REPOSITORY="/opt/homebrew"
            fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
            export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
            export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
            # Home Manager's packages ahead of Homebrew's. /etc/zshrc's
            # nix-daemon.sh adds these only once per login, so child shells
            # (tmux panes) would otherwise end up with Homebrew first.
            export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH"
            ;;
    esac
    # `go env GOPATH` forks the toolchain, so the answer is cached. Both the read
    # (-s, not -f) and the write insist on a non-empty value: a shell started
    # before go was installed would otherwise cache "" and prepend a bare "/bin"
    # to PATH on every later shell, with no way to invalidate it.
    _gopath_cache="${HOME}/.cache/zsh/go-gopath"
    [[ -s $_gopath_cache ]] && _gopath=$(<"$_gopath_cache")
    if [[ -z ${_gopath-} ]] && (($+commands[go])); then
        _gopath=$(go env GOPATH)
        [[ -n $_gopath ]] && mkdir -p "${_gopath_cache:h}" && print -r -- "$_gopath" >"$_gopath_cache"
    fi
    [[ -n ${_gopath-} ]] && export PATH="$_gopath/bin:$PATH"
    unset _gopath _gopath_cache
fi

typeset -U path
