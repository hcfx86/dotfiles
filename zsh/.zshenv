export EDITOR="nvim"
export VISUAL="nvim"

export CLICOLOR=1

# Machine-specific values (KEEPASS_DB, GOPRIVATE, TOTP_ENTRIES) live outside
# the repo so the public dotfiles carry no internal identifiers.
[[ -r $HOME/.zshenv.local ]] && source $HOME/.zshenv.local

export DOTFILES="$HOME/dotfiles"

export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

export MANPAGER='nvim +Man!'

export SSH_ENV="$HOME/.ssh/agent-environment"

export UNAME_STRING=$(uname -s)

# PATH lives here, not in .zprofile, because tmux panes are non-login shells.
# `-o interactive`, not `-t 0`: stdin isn't always a tty (e.g. tmux panes).
if [[ -o interactive ]]; then
    export PATH=~/.cargo/bin:$PATH # `cargo install`'s target
    export PATH=~/.local/bin:$PATH
    [[ -d ~/.dotnet ]] && export PATH=~/.dotnet:$PATH
    export PATH=$DOTFILES/scripts/infra/:$PATH
    case "$UNAME_STRING" in
        Darwin*)
            # `brew shellenv`'s output, inlined: running it costs ~280ms per
            # shell on the work Mac. Regenerate if the Homebrew prefix moves.
            export HOMEBREW_PREFIX="/opt/homebrew"
            export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
            export HOMEBREW_REPOSITORY="/opt/homebrew"
            fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
            export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
            export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
            # Nix ahead of Homebrew. /etc/zshrc's nix-daemon.sh adds these
            # once per login, so tmux panes would otherwise get Homebrew first.
            export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH"
            ;;
    esac
    # `go env GOPATH` forks the toolchain, so it's cached. An empty value is
    # never cached: it would put a bare "/bin" on PATH in every later shell.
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
