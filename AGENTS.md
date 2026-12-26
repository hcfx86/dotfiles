# Guiding principle: single source of truth

This is a personal dotfiles repo (Nix flake + Home Manager, linking plain
config files) spanning several tools (zsh, tmux, nvim, shell scripts, ...)
that don't share a config language or a build step. That makes it easy for the same fact - a path, a color, a
keybinding - to end up hardcoded in three places that quietly drift apart.
Default to avoiding that.

## The rule

Before hardcoding a value (or copy-pasting a block of logic) that already
exists elsewhere in the repo, or that's likely to need changing in more
than one place, ask whether it can be defined once and reused:

- **Shell scripts**: put shared values/functions in a `_common.sh`-style
  file next to the scripts that need them, and `source` it.
- **Rose Pine variant**: everything uses the standard Main variant.
- Before adding a new shared value, check whether an equivalent already
  exists under a different name.
- When you consolidate onto a shared definition, also check for and
  remove now-dead duplicates/leftovers (unused variables, unused config
  blocks) instead of leaving them alongside the new shared one.

## When it genuinely can't be unified

Some boundaries in this repo can't be crossed with a shared file: tmux.conf,
Lua and editorconfig have no common variable or include mechanism. Don't
reach for a build/codegen step to paper over that in a repo this size -
it's not worth the added moving parts for values that change maybe once
every couple of years.

Instead:
- Keep the number of places that must be hand-edited as small as
  possible (e.g. collapse a 3-field match into the same single string
  used elsewhere, even if it can't be a shared variable).
- Add an explicit comment at each hardcoded copy pointing at the other
  copies that must stay in sync, and at the canonical source if there is
  one. See the `[*.sh]` comment in `.editorconfig`, which points at the
  shfmt args in `nvim/.config/nvim/lua/plugins/formatting.lua`.

## When not to abstract

Don't extract a shared file/function for something used exactly once, or
for two values that happen to be equal today but represent unrelated
facts (coincidence, not duplication). The goal is one definition per
*fact*, not the elimination of all repeated characters.

# Guiding principle: comments explain why, not what

- Write a comment only when the code can't explain itself: a non-obvious
  constraint, a workaround for specific tool/library behavior, a reason
  one option was picked over another. If a comment just restates the
  line below it in English (`# Move focus to the parent container` above
  `bindsym $mod+a focus parent`), delete it - the code already says that.
- Don't describe the current state of a file relative to its past self
  ("previously this used X", "renamed from Y", "see git history for the
  old version", "instead of the old rp-bright-cyan name"). That context
  belongs in the commit message, not the file - it rots the moment
  something changes again, and git already has the real history.
- Don't leave a commented-out line/block with no note on why it's kept
  (an alternate value, a disabled option copied from an example config).
  Either delete it or, if it's genuinely worth surfacing as an available
  option, say why in one short line - not by leaving dead code to explain
  itself.
- Keep it short. One line beats a paragraph; a paragraph should be rare
  and reserved for something that's genuinely intricate (e.g. explaining
  a non-obvious GTK layout quirk once, not per occurrence).

# Guiding principle: Nix tracks every dependency

The package lists are the single source of truth for what needs to be
installed for this repo's configs to work: `home/common.nix` for both
machines, `home/linux.nix`/`home/darwin.nix` for one platform,
`hosts/lv426/configuration.nix` for system-wide things. If a change adds a
new binary a config/script/keybinding/formatter/linter shells out to (or
drops one that's no longer called), update the matching list in the same
change, with a short comment when it isn't obvious what uses it. Only what
Nix can't install (Homebrew casks on the Mac, TPM, rustup toolchains) goes
in README.md's Dependencies section. Don't leave a new dependency to be
discovered only by a failing command at runtime.

Flakes only see files git tracks: `git add` a new file before building, or
the build won't find it.
