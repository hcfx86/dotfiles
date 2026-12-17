#!/usr/bin/env bash
# Usage: is_vim.sh <tty>
#
# Exits 0 if a vim-family editor runs on the pane's tty, so tmux forwards the
# navigation key instead of switching panes. By tty rather than process tree:
# one cheap `ps`, and no false positives from descendants on other ttys.
# [^TXZ] skips stopped, dead and zombie processes, e.g. a suspended editor.
tty=$1

ps -o state=,comm= -t "$tty" 2>/dev/null \
    | grep -iqE '^[^TXZ ]+ +(\S+\/)?g?(view|n?vim?x?)(diff)?$'
exit $?
