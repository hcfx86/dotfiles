#!/usr/bin/env bash
# Usage: is_vim.sh <tty>
#   tty: Specify tty to check for a focused vim-family editor in that pane.
#
# Exit 0 if a running vim-family process (vim/nvim/vi/view/vimdiff, with or
# without a path prefix or leading `g`) occupies the given tty; non-zero
# otherwise. Used by the tmux pane-navigation bindings to decide whether an
# arrow key should be forwarded to (n)vim or switch tmux panes.
#
# Scanning by tty rather than by process tree keeps this cheap (one scoped `ps`
# per pane switch) and avoids false positives from unrelated backgrounded
# descendants on other ttys. A foreground TUI editor inherits its pane's
# controlling tty, so it always shows up here -- including inside a nested tmux
# session/popup, where the query runs against that inner pane's own tty. The
# state guard `[^TXZ]` excludes stopped (T), dead (X) and zombie (Z) processes,
# so a suspended editor doesn't count as focused.
#
# `ps -o state=,comm= -t <tty>` is portable across BSD (macOS) and GNU (Linux).
tty=$1

ps -o state=,comm= -t "$tty" 2>/dev/null \
    | grep -iqE '^[^TXZ ]+ +(\S+\/)?g?(view|n?vim?x?)(diff)?$'
exit $?
