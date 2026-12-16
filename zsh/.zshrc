setopt INTERACTIVE_COMMENTS # off by default; without it, pasted "# ..." lines error as "command not found"

# Here, not in .zshenv: /etc/zshrc (macOS and NixOS alike) runs after .zshenv
# and sets its own small HISTSIZE/SAVEHIST. Not exported, so bash subshells
# don't pick up the zsh history file.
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

DISABLE_AUTO_TITLE="true"

export LESSOPEN="|lesspipe.sh %s"

# Linked by home/common.nix.
_zsh_plugins=~/.local/share/zsh/plugins

# Guarded: a machine that hasn't installed it yet shouldn't error on every shell.
# Second guard (_zsh_hl_loaded): re-sourcing .zshrc would otherwise re-wrap
# already-wrapped ZLE widgets. The plugin doesn't support being loaded twice.
_syntax_highlighting=$_zsh_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
if [[ -z ${_zsh_hl_loaded-} && -r $_syntax_highlighting ]]; then
    source "$_syntax_highlighting"
    typeset -g _zsh_hl_loaded=1
fi
unset _syntax_highlighting

# Default is fg=black,bold, which renders as unreadable dim gray. Must follow the source above.
ZSH_HIGHLIGHT_STYLES[comment]='fg=245'

if [ -f ~/.zsh_aliases ]; then
    . ~/.zsh_aliases
fi

# -U dedupes so re-sourcing this file doesn't stack the same dir (mirrors
# `typeset -U path` in .zshenv). Must precede the fpath assignment below.
typeset -U fpath
# Completions shipped by Nix-installed tools. NixOS's /etc/zshrc already adds
# these; macOS's doesn't.
for _profile in ${(z)NIX_PROFILES}; do
    fpath=("$_profile/share/zsh/site-functions" $fpath)
done
unset _profile
fpath=("$_zsh_plugins/zsh-completions" $fpath)
source "$DOTFILES/zsh/completion.zsh"
# Guard (see syntax-highlighting above): autosuggestions also wraps ZLE widgets,
# so re-sourcing .zshrc must not load it a second time.
if [[ -z ${_zsh_autosuggest_loaded-} && -r $_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source "$_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
    typeset -g _zsh_autosuggest_loaded=1
fi
unset _zsh_plugins

autoload -Uz vcs_info
setopt prompt_subst

# strftime -r (used by _prompt_awsume to parse AWSUME_EXPIRATION) and $EPOCHSECONDS.
zmodload zsh/datetime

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
_wn_rename() { _wn_set "$1: ${(%):-%3~}"; }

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

# The awsume function (scripts/infra/aws-assume) sets AWSUME_PROFILE and
# AWSUME_EXPIRATION (local time, "YYYY-mm-ddTHH:MM:SS") in this shell. Both are plain env
# vars, so this segment needs no subprocess. It's referenced from PS1 via $(...)
# under prompt_subst, so the countdown refreshes on each prompt draw (Enter);
# it doesn't tick live. strftime -r (zsh/datetime, loaded above) parses the
# timestamp identically on macOS and Linux, avoiding the GNU/BSD `date` split.
_prompt_awsume() {
    [[ -z ${AWSUME_PROFILE} ]] && return

    # Nerd Font AWS glyph (nf-dev-aws, U+E7AD) via codepoint escape so the source
    # stays plain ASCII. The plain-Unicode cloud ☁ (U+2601) rendered undersized.
    local g=$'\ue7ad'

    if [[ -z ${AWSUME_EXPIRATION} ]]; then
        # A profile with no expiration (e.g. plain credentials, no assumed role).
        print -r -- "%F{green}${g} ${AWSUME_PROFILE}%f "
        return
    fi

    local exp
    if ! strftime -r -s exp "%Y-%m-%dT%H:%M:%S" "${AWSUME_EXPIRATION}" 2>/dev/null; then
        # Unparseable timestamp: show the profile without a misleading countdown.
        print -r -- "%F{green}${g} ${AWSUME_PROFILE}%f "
        return
    fi

    local left=$((exp - EPOCHSECONDS))
    # Expired: drop the segment entirely.
    ((left <= 0)) && return

    # Compact "1h23m" / "45m" / "30s".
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
        # <=10 min: red background, dark text — the loudest warning.
        print -r -- "%K{red}%F{black}${body}%f%k "
    elif ((left <= 1200)); then
        # <=20 min: yellow text, normal background.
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
