---
name: steam-games
description: "Use when a Steam game fails to start on Linux."
version: 1.0.0
author: owner
license: MIT
metadata:
  hermes:
    tags: [steam, gaming, proton, linux, troubleshooting]
---

# Steam games on Linux

## When to Use

A Steam game does not start, exits immediately, or a user asks why a game/"FM27"-style title won't launch on the workstation. Also when changing something a game's launch depends on (dotfiles scripts, launch options, Proton/Wine overrides).

Paths assume the default location `~/.local/share/Steam` (the single library in `libraryfolders.vdf`).

## Workflow

1. Find the appid. The install dir name is not the appid; map it from the manifests, then confirm the common dir:
   - `grep -H '"name"' ~/.local/share/Steam/steamapps/appmanifest_*.acf`
   - `ls ~/.local/share/Steam/steamapps/common/`
2. Read the launch log first: `~/.local/share/Steam/logs/console-linux.txt`, tail around the last attempt. A failed start shows `chdir ".../common/<Game>"`, `Adding process <pid> for gameID <appid>`, then `Game Recording - game stopped` within the same second. The line between them is usually the real error (e.g. `/bin/sh: line 1: <path>: No such file or directory`).
   - `ERROR: ld.so: object '.../steamrt32/gameoverlayrenderer.so' ... wrong ELF class: ELFCLASS32 ... ignored` is normal noise, not the cause.
3. Inspect the game's launch options. They live per appid in `~/.local/share/Steam/userdata/<steamid>/config/localconfig.vdf` as `"LaunchOptions"` string. Find the owning appid by walking upward to the nearest `"<digits>"` line, or just `grep -n LaunchOptions` and match by the appid context.
4. When the error names a wrapper/script path, check it exists and is executable, then check its git history, not just the filesystem: `git -C ~/dotfiles log --follow --oneline -- scripts/...`. A file moved in the dotfiles repo leaves every launch option pointing at the old path; the error is `No such file or directory` even though the tooling is installed.
5. Report the root cause and a proposal (the user requires a proposal before edits: state options, recommendation, and what is not touched). Do not edit the Steam config before approval.

## Launch options mechanics

- `%command%` is where the real game command goes. Anything before it that is a program is the wrapper; `VAR=value` tokens before `%command%` are env vars inherited by the wrapper and the game (e.g. `WINEDLLOVERRIDES="version,d3d9=n,b" ~/dotfiles/scripts/infra/game %command%`).
- This workstation's gaming wrapper is `~/dotfiles/scripts/infra/game` (`uclampset -m 1024 -- gamemoderun "$@"`), kept in the dotfiles repo. Its header documents that launch options call it. Several games share the same launch-option string, so one stale path breaks all of them at once; fix in dotfiles (symlink or path update) rather than per-game Steam UI edits.

## Pitfalls

- Editing `localconfig.vdf` while Steam is running is lost on exit — Steam rewrites it on shutdown. Close Steam first (`pgrep -a steam`), edit, then restart. The Steam UI (Properties > Launch Options) is the no-close alternative.
- Do not save proposed options as if applied: the user reviews and applies Steam/dotfiles changes themselves per the change protocol; local commits in dotfiles are allowed only for approved work, never push.
- Log file timestamps come from the local clock; `ls -lt ~/.local/share/Steam/logs` finds the newest attempt if the game was launched via the Steam UI.
