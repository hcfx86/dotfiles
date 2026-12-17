# Must be loaded before compinit.
zmodload zsh/complist

# -C skips the security check; compinit is the slowest part of startup.
mkdir -p "${HOME}/.cache/zsh"
autoload -U compinit
compinit -C -d "${HOME}/.cache/zsh/.zcompdump"
_comp_options+=(globdots)

setopt MENU_COMPLETE
setopt AUTO_LIST
setopt COMPLETE_IN_WORD

zstyle ':completion:*' completer _extensions _complete _approximate

zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.cache/zsh/.zcompcache"
# Complete the alias when _expand_alias is used as a function
zstyle ':completion:*' complete true

zstyle ':completion:*' menu select

# Options for cd rather than the directory stack
zstyle ':completion:*' complete-options true
zstyle ':completion:*' file-sort modification


zstyle ':completion:*:*:*:*:corrections' format '%F{yellow}!- %d (errors: %e) -!%f'
zstyle ':completion:*:*:*:*:descriptions' format '%F{blue}-- %D %d --%f'
zstyle ':completion:*:*:*:*:messages' format ' %F{purple} -- %d --%f'
zstyle ':completion:*:*:*:*:warnings' format ' %F{red}-- no matches found --%f'
# shfmt:ignore:start
zstyle ':completion:*:*:*:*:default' list-colors ${(s.:.)LS_COLORS}
# shfmt:ignore:end

zstyle ':completion:*:*:cd:*' tag-order local-directories directory-stack path-directories

# Group matches under their tag names
zstyle ':completion:*' group-name ''

zstyle ':completion:*:*:-command-:*:*' group-order aliases builtins functions commands

# Exact, then case-insensitive, then partial-word, then substring
zstyle ':completion:*' matcher-list '' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'

zstyle ':completion:*' keep-prefix true

zstyle -e ':completion:*:(ssh|scp|sftp|rsh|rsync):hosts' hosts 'reply=(${=${${(f)"$(cat {/etc/ssh_,~/.ssh/known_}hosts(|2)(N) /dev/null)"}%%[# ]*}//,/ })'
