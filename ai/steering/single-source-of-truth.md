---
inclusion: always
---

<!-- Shared by Kiro (~/.kiro/steering/, a link here) and OpenCode (appended to
     ~/.config/opencode/AGENTS.md by home/opencode.nix, minus the frontmatter).
     Edit only this file; `inclusion` is Kiro-only. -->

# Single source of truth

Before hardcoding a value (or copy-pasting a block of logic) that already
exists elsewhere in the repo, or that's likely to need changing in more than
one place, ask whether it can be defined once and reused:

- **Shell scripts**: put shared values/functions in a `_common.sh`-style file
  next to the scripts that need them, and `source` it.
- Before adding a new shared value, check whether an equivalent already exists
  under a different name.
- When you consolidate onto a shared definition, also check for and remove
  now-dead duplicates/leftovers (unused variables, unused config blocks)
  instead of leaving them alongside the new shared one.
- Where tools can't share a definition (no common variable or include
  mechanism), don't reach for a build/codegen step in a small repo. Keep the
  number of places that must be hand-edited as small as possible, and add an
  explicit comment at each hardcoded copy pointing at the other copies that
  must stay in sync and at the canonical source if there is one.
- Don't abstract something used exactly once, or two values that happen to be
  equal today but represent unrelated facts (coincidence, not duplication).
  The goal is one definition per *fact*, not the elimination of all repeated
  characters.
