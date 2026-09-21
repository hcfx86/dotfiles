#!/usr/bin/env bash
# Usage: pane_label.sh <pane_pid> | --selftest
# Prints the tmux pane-border label "<user>: <program>" (or "<user>: ssh <host>"),
# wrapped in red if the process runs as root.
#
# Picks the deepest descendant of pane_pid that is the foreground of its own
# controlling tty (pgid == tpgid). Walking the process tree, rather than reading
# the pane tty's foreground group, is needed because macOS `sudo` runs its command
# on a separate pty. The fg test skips backgrounded jobs and pipe-attached
# children (tpgid 0). Costs one machine-wide `ps -A` per pane per refresh.
set -u

# Reads `ps -o pid=,ppid=,pgid=,tpgid=,ruser=,args=` rows; emits the finished label.
# - ruser, not user: setuid-root tools like macOS /usr/bin/top have effective user root.
# - program = basename of argv[0], not `comm`: macOS truncates comm to 16 chars and it
#   can contain spaces, which shifts the fields after it.
_awk_tree='
    { row[$1]=$0; kids[$2]=kids[$2] " " $1
      if ($4 > 0 && $3 == $4) fg[$1] }
    END {
        if (!(root in row)) { print "?: ?"; exit }
        best=root; bd=-1
        stack[1]=root; depth[root]=0
        for (sp=1; sp>0; ) {
            cur=stack[sp--]
            if ((cur in fg) && (depth[cur]>bd || (depth[cur]==bd && cur+0>best+0))) { bd=depth[cur]; best=cur }
            n=split(kids[cur], child, " ")
            for (i=1; i<=n; i++) { stack[++sp]=child[i]; depth[child[i]]=depth[cur]+1 }
        }
        nf=split(row[best], f)
        prog=f[6]; sub(/.*\//, "", prog); sub(/^-/, "", prog)
        if (prog == "ssh" && nf > 6) { host=f[nf]; sub(/.*@/, "", host); prog=prog " " host }
        label=f[5] ": " prog
        print (f[5] == "root") ? "#[fg=red]" label "#[default]" : label
    }'

# Rows are "pid ppid pgid tpgid user args..."; root 100 is the pane shell.
if [[ ${1:-} == --selftest ]]; then
    _t() { # name expected row...
        local name=$1 want=$2 got
        shift 2
        got=$(printf '%s\n' "$@" | awk -v root=100 "$_awk_tree")
        [[ $got == "$want" ]] || { echo "FAIL: $name -> got [$got], want [$want]"; exit 1; }
        echo "ok: $name"
    }
    U=inaki.dominguez
    _t "bare shell" "$U: zsh" "100 1 100 100 $U -zsh"
    _t "nvim" "$U: nvim" "100 1 100 200 $U /bin/zsh" "200 100 200 200 $U nvim file"
    # sudo runs its command on a child pty
    _t "sudo su pty" "#[fg=red]root: sh#[default]" \
        "100 1 100 200 $U /bin/zsh" "200 100 200 200 root sudo su" "300 200 300 400 root su" \
        "350 300 350 400 root sudo" "400 350 400 400 root -sh"
    _t "sudo su top" "#[fg=red]root: top#[default]" \
        "100 1 100 200 $U /bin/zsh" "200 100 200 200 root sudo su" "400 200 400 500 root -sh" \
        "500 400 500 500 root top"
    _t "bash then top" "$U: top" \
        "100 1 100 300 $U /bin/zsh" "200 100 200 300 $U bash" "300 200 300 300 $U top"
    # full path must not be truncated (the `comm` bug)
    _t "bash cellar path" "$U: bash" \
        "100 1 100 200 $U /bin/zsh" "200 100 200 200 $U /opt/homebrew/Cellar/bash/5.3.20/bin/bash"
    _t "bg ignored" "$U: zsh" "100 1 100 100 $U /bin/zsh" "200 100 200 0 $U node server.js"
    _t "pipe child" "$U: zsh" \
        "100 1 100 100 $U /bin/zsh" "200 100 200 0 $U ps -A" "210 100 210 0 $U awk x"
    _t "ssh user@host" "$U: ssh myhost.example" \
        "100 1 100 200 $U /bin/zsh" "200 100 200 200 $U ssh root@myhost.example"
    _t "ssh plain host" "$U: ssh myhost" \
        "100 1 100 200 $U /bin/zsh" "200 100 200 200 $U ssh myhost"
    echo "all pass"; exit 0
fi

ps -Ao pid=,ppid=,pgid=,tpgid=,ruser=,args= 2>/dev/null | awk -v root="$1" "$_awk_tree"
