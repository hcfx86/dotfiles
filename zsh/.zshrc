setopt INTERACTIVE_COMMENTS # so pasted "# ..." lines aren't run as commands

# Here, not in .zshenv: /etc/zshrc runs after .zshenv and sets a small
# HISTSIZE. Not exported, so bash subshells don't use the zsh history file.
HISTFILE=~/.zsh_history
HISTSIZE=5000000
SAVEHIST=$HISTSIZE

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

export LESSOPEN="|lesspipe.sh %s"

# Linked by home/common.nix.
_zsh_plugins=~/.local/share/zsh/plugins

# Loaded once: re-sourcing .zshrc would re-wrap its ZLE widgets.
_syntax_highlighting=$_zsh_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
if [[ -z ${_zsh_hl_loaded-} && -r $_syntax_highlighting ]]; then
    source "$_syntax_highlighting"
    typeset -g _zsh_hl_loaded=1
fi
unset _syntax_highlighting

# The default black,bold renders unreadable. Must follow the source above.
ZSH_HIGHLIGHT_STYLES[comment]='fg=245'

if [ -f ~/.zsh_aliases ]; then
    . ~/.zsh_aliases
fi

# Dedupe on re-source. Must precede the fpath assignments below.
typeset -U fpath
# NixOS's /etc/zshrc already adds these; macOS's doesn't.
for _profile in ${(z)NIX_PROFILES}; do
    fpath=("$_profile/share/zsh/site-functions" $fpath)
done
unset _profile
fpath=("$_zsh_plugins/zsh-completions" $fpath)
source "$DOTFILES/zsh/completion.zsh"
# Loaded once, like syntax-highlighting above.
if [[ -z ${_zsh_autosuggest_loaded-} && -r $_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source "$_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
    typeset -g _zsh_autosuggest_loaded=1
fi
unset _zsh_plugins

autoload -Uz vcs_info
setopt prompt_subst

# strftime -r and $EPOCHSECONDS, for _prompt_awsume.
zmodload zsh/datetime

zstyle ':vcs_info:*' enable git

zstyle ':vcs_info:git:*' check-for-changes true
zstyle ':vcs_info:git:*' get-revision false
zstyle ':vcs_info:git:*' stagedstr '+'
zstyle ':vcs_info:git:*' unstagedstr '!'

zstyle ':vcs_info:git*:*' use-simple true

# Seconds; applied by the async worker below.
typeset -g _vcs_info_cache_ttl=30

# tmux window name "<label>: <path>" (e.g. "zsh: nvim/.config/nvim"), set from
# preexec/precmd; automatic-rename is off in .tmux.conf.
typeset -g _wn_last
_wn_set() {
    # Skip the tmux fork when nothing changed.
    [[ $1 == $_wn_last ]] && return
    _wn_last=$1
    tmux rename-window "$1"
}
_wn_rename() { _wn_set "$1: ${(%):-%3~}"; }

function preexec() {
    timer=${timer:-$SECONDS}

    if [[ "$1" == git* || "$1" == "g "* ]]; then
        __GIT_COMMAND_EXECUTED=1
    else
        __GIT_COMMAND_EXECUTED=0
    fi

    if [[ -n "$TMUX" ]]; then
        # An array: subscripting "${${(z)1}[1]}" would give the first character.
        local -a _wn_words=(${(z)1})
        # ssh: the host, since the local path means nothing there.
        if [[ ${_wn_words[1]:t} == ssh && ${#_wn_words} -gt 1 ]]; then
            _wn_set "ssh: ${_wn_words[-1]##*@}"
        else
            _wn_rename "${_wn_words[1]:t}"
        fi
    fi
}

# Async vcs_info: its ~10 git forks stall the prompt ~300ms on the work Mac
# (EndpointSecurity). A subshell computes it; the zle -F callback stores the
# result and repaints, so the segment shows up a beat after the prompt.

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
    # Braces: on a bare `exec`, the 2>/dev/null would apply to the whole shell.
    { exec {fd}<&-; } 2>/dev/null
    _vcs_info_async_fd=''

    # Unguarded: the `zle` option is off in zle -F callbacks, but reset-prompt
    # still works, and a `[[ -o zle ]]` guard would delay the redraw.
    zle reset-prompt 2>/dev/null
    zle -R 2>/dev/null
}

_vcs_info_async_start() {
    # Drop any in-flight worker so a stale result can't land on a newer prompt.
    if [[ -n $_vcs_info_async_fd ]]; then
        zle -F "$_vcs_info_async_fd" 2>/dev/null
        # Braces: see _vcs_info_async_done.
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

# A $(...) in PS1, so `zle reset-prompt` re-runs it with the async result.
# Shorter path inside a repo, to make room for the git segment.
_prompt_pathseg() {
    if [[ -z ${_vcs_info_async_msg} ]]; then
        print -r -- '%F{cyan}%5~%f%b '
    else
        print -r -- "%F{cyan}%3~%f%b ${_vcs_info_async_msg} "
    fi
}

# AWS session set by awsume (zsh/.zsh_aliases), with a countdown that updates
# on each prompt. strftime -r, not `date`, to avoid the GNU/BSD split.
_prompt_awsume() {
    [[ -z ${AWSUME_PROFILE} ]] && return

    # nf-dev-aws, escaped to keep the source ASCII
    local g=$'\ue7ad'

    # Static keys have no expiration.
    if [[ -z ${AWSUME_EXPIRATION} ]]; then
        print -r -- "%F{green}${g} ${AWSUME_PROFILE}%f "
        return
    fi

    local exp
    if ! strftime -r -s exp "%Y-%m-%dT%H:%M:%S" "${AWSUME_EXPIRATION}" 2>/dev/null; then
        print -r -- "%F{green}${g} ${AWSUME_PROFILE}%f "
        return
    fi

    local left=$((exp - EPOCHSECONDS))
    ((left <= 0)) && return

    local human
    if ((left >= 3600)); then
        human="$((left / 3600))h$(((left % 3600) / 60))m"
    elif ((left >= 60)); then
        human="$((left / 60))m"
    else
        human="${left}s"
    fi

    local body="${g} ${AWSUME_PROFILE} ${human}"
    if ((left <= 600)); then
        print -r -- "%K{red}%F{black}${body}%f%k "
    elif ((left <= 1200)); then
        print -r -- "%F{yellow}${body}%f "
    else
        print -r -- "%F{green}${body}%f "
    fi
}

precmd() {
    if [[ -n "$TMUX" ]]; then
        printf '\e]7;file://%s\a' "$PWD"
        _wn_rename zsh
    fi

    PS1=$'%B%(?.%F{240}--.%F{red}!%?)%f '
    PS1+='$(_prompt_pathseg)'
    PS1+='$(_prompt_awsume)'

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
# Added by Kiro CLI
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="${PATH:+$PATH:}$HOME/.local/bin" ;; esac
