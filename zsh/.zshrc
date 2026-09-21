setopt INTERACTIVE_COMMENTS # off by default; without it, pasted "# ..." lines error as "command not found"
setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt SHARE_HISTORY

bindkey -e

bindkey '^R' history-incremental-search-backward
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line
bindkey '^K' kill-line

bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word

setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

DISABLE_AUTO_TITLE="true"

case "$UNAME_STRING" in
    Linux*) {
        _syntax_highlighting=/usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
        (($+commands[lesspipe])) && eval "$(lesspipe)"
    } ;;
    Darwin*) {
        # HOMEBREW_PREFIX (set in .zshenv) avoids a slow `brew --prefix` fork per shell
        _syntax_highlighting="${HOMEBREW_PREFIX}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
        export LESSOPEN="|${HOMEBREW_PREFIX}/bin/lesspipe.sh %s"
    } ;;
    *) ;;
esac

# Guarded: a machine that hasn't installed it yet shouldn't error on every shell.
[[ -r ${_syntax_highlighting-} ]] && source "$_syntax_highlighting"
unset _syntax_highlighting

# Default is fg=black,bold, which renders as unreadable dim gray. Must follow the source above.
ZSH_HIGHLIGHT_STYLES[comment]='fg=245'

if [ -f ~/.zsh_aliases ]; then
    . ~/.zsh_aliases
fi

fpath=("$DOTFILES/zsh/zsh-completions/src" $fpath)
source "$DOTFILES/zsh/completion.zsh"
source "$DOTFILES/zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"

autoload -Uz vcs_info
setopt prompt_subst

zstyle ':vcs_info:*' enable git

zstyle ':vcs_info:git:*' check-for-changes true
zstyle ':vcs_info:git:*' get-revision false
zstyle ':vcs_info:git:*' stagedstr '+'
zstyle ':vcs_info:git:*' unstagedstr '!'

zstyle ':vcs_info:git*:*' use-simple true

# How long a scan stays fresh. Applied by the async worker below, which is the
# only thing that ever calls vcs_info.
typeset -g _vcs_info_cache_ttl=30

# Name the tmux window "<label>: <path>", path cut to its last 3 segments
# (e.g. "zsh: nvim/.config/nvim"). Driven by preexec/precmd; automatic-rename is
# off in .tmux.conf.
typeset -g _wn_last
_wn_set() {
    # Skips the tmux fork when nothing changed (e.g. Enter on an empty prompt).
    [[ $1 == $_wn_last ]] && return
    _wn_last=$1
    tmux rename-window "$1"
}
_wn_rename() { _wn_set "$1: ${(%):-%3~}" }

function preexec() {
    timer=${timer:-$SECONDS}

    if [[ "$1" == git* || "$1" == "g "* ]]; then
        __GIT_COMMAND_EXECUTED=1
    else
        __GIT_COMMAND_EXECUTED=0
    fi

    if [[ -n "$TMUX" ]]; then
        # Named array: subscripting the scalar "${${(z)1}[1]}" yields the first character.
        local -a _wn_words=(${(z)1})
        # ssh: show the typed host (last word, user@ stripped); the local path is meaningless.
        if [[ ${_wn_words[1]:t} == ssh && ${#_wn_words} -gt 1 ]]; then
            _wn_set "ssh: ${_wn_words[-1]##*@}"
        else
            _wn_rename "${_wn_words[1]:t}"
        fi
    fi
}

# Async vcs_info: vcs_info forks ~10 git subprocesses, and on my work Mac each
# fork is expensive (EndpointSecurity + Gatekeeper), running it inline stalls the
# prompt ~250-350ms. Instead a subshell computes the vcs_info string off the
# hot path; when it finishes, the zle -F callback stores the result and repaints
# via `zle reset-prompt`. No git runs in the foreground, so on first entry to a
# repo the segment appears a beat later rather than blocking.

typeset -g _vcs_info_async_msg=''
typeset -g _vcs_info_async_fd=''

_vcs_info_async_done() {
    local fd=$1
    local line result=''
    while IFS= read -r -u "$fd" line; do
        result+="$line"$'\n'
    done
    _vcs_info_async_msg="${result%$'\n'}"

    zle -F "$fd" 2>/dev/null
    # NOTE: a trailing `2>/dev/null` on a bare `exec` would permanently redirect
    # THIS shell's fd 2 to /dev/null (redirects on a command-less `exec` aren't
    # scoped to the close). Wrap in `{ ... }` so the redirect scopes to the group.
    { exec {fd}<&-; } 2>/dev/null
    _vcs_info_async_fd=''

    # zle -F callbacks run outside a widget, so the `zle` option is off while
    # idle at the prompt. reset-prompt is still valid here; guarding on
    # `[[ -o zle ]]` would (and did) suppress the redraw until the next keypress.
    zle reset-prompt 2>/dev/null
    zle -R 2>/dev/null
}

_vcs_info_async_start() {
    # Drop any in-flight worker so a stale result can't land on a newer prompt.
    if [[ -n $_vcs_info_async_fd ]]; then
        zle -F "$_vcs_info_async_fd" 2>/dev/null
        # See note in _vcs_info_async_done: scope the redirect with `{ ... }`.
        { exec {_vcs_info_async_fd}<&-; } 2>/dev/null
        _vcs_info_async_fd=''
    fi

    local ttl=$_vcs_info_cache_ttl
    # A git command just ran, so bypass the cache for one fresh scan.
    if [[ $__GIT_COMMAND_EXECUTED -eq 1 ]]; then
        ttl=0
        __GIT_COMMAND_EXECUTED=0
    fi

    exec {_vcs_info_async_fd}< <(
        zstyle ':vcs_info:git*:*' cache-ttl "$ttl"
        vcs_info
        print -r -- "${vcs_info_msg_0_}"
    )
    zle -F "$_vcs_info_async_fd" _vcs_info_async_done
}

# Referenced from PS1 via $(...) under prompt_subst so that `zle reset-prompt`
# re-runs it and picks up the async-updated msg without a new prompt cycle. The
# width switches (%5~ outside a repo, %3~ inside) to match the segment's length.
_prompt_pathseg() {
    if [[ -z ${_vcs_info_async_msg} ]]; then
        print -r -- '%F{cyan}%5~%f%b '
    else
        print -r -- "%F{cyan}%3~%f%b ${_vcs_info_async_msg} "
    fi
}

precmd() {
    if [[ -n "$TMUX" ]]; then
        printf '\e]7;file://%s\a' "$PWD"
        _wn_rename zsh
    fi

    PS1=$'%B%(?.%F{240}--.%F{red}!%?)%f '
    PS1+='$(_prompt_pathseg)'

    if [ $timer ]; then
        timer_show=$(($SECONDS - $timer))
        if [ $timer_show -gt 3 ]; then
            PS1+=$'%F{240}-- %ftook %F{red}${timer_show}s %f'
        fi
        unset timer
    fi

    PS1+=$'\n;; '

    _vcs_info_async_start
}
zstyle ':vcs_info:git*' formats "%F{red}⎇  %b %F{blue}[%c%u] %F{240}(%F{red}%m%F{240})%f" # branch [staged unstaged(+untracked)] (misc(ahead/behind))

zstyle ':vcs_info:git*+set-message:*' hooks git-extra

function +vi-git-extra() {
    if [[ -n ${hook_com[branch]} ]]; then
        if git rev-parse --verify ${hook_com[branch]}@{upstream} >/dev/null 2>&1; then
            local ahead_behind=$(git rev-list --left-right --count HEAD...${hook_com[branch]}@{upstream} 2>/dev/null)
            local split=($=ahead_behind)
            local ahead=$split[1]
            local behind=$split[2]
            [[ $ahead -gt 0 ]] && hook_com[misc]+="+"${ahead}
            [[ $behind -gt 0 ]] && hook_com[misc]+=${hook_com[misc]:+"/"}"-"${behind}
        fi

        if [[ -n $(git ls-files --others --exclude-standard 2>/dev/null) ]]; then
            hook_com[unstaged]+='?'
        fi
    fi
}
