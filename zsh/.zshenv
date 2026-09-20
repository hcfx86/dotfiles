export EDITOR="nvim"
export VISUAL="nvim"

export HISTFILE=~/.zsh_history
export HISTSIZE=5000000
export SAVEHIST=$HISTSIZE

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
if [[ -t 0 ]]; then
    # Sourced here (inside the interactive guard) rather than at top level so
    # non-interactive shells skip the extra work. Left as a `source` per request.
    . "$HOME/.cargo/env"
    export PATH=~/.local/bin:$PATH
    export PATH=~/.dotnet:$PATH
    export PATH=$DOTFILES/scripts/hcf/:$PATH
    case "$UNAME_STRING" in
        Linux*)
            eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
            export PATH=$PATH:/snap/bin
            ;;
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
            ;;
    esac
    if [[ -f "${HOME}/.cache/zsh/go-gopath" ]]; then
        export PATH="$(cat "${HOME}/.cache/zsh/go-gopath")/bin:$PATH"
    else
        export PATH="$(go env GOPATH)/bin:$PATH"
        mkdir -p "${HOME}/.cache/zsh" && go env GOPATH >"${HOME}/.cache/zsh/go-gopath" 2>/dev/null
    fi
    # Tell tmux our cwd early so tmux-window-name plugin can show the directory (not "-")
    [[ -n "$TMUX" ]] && printf '\e]7;file://%s\a' "$PWD"
fi

typeset -U path
