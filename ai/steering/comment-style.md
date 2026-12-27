---
inclusion: always
---

<!-- Shared by Kiro (~/.kiro/steering/, a link here) and OpenCode (appended to
     ~/.config/opencode/AGENTS.md by home/opencode.nix, minus the frontmatter).
     Edit only this file; `inclusion` is Kiro-only. -->

# Comments explain why, not what

- Write a comment only when the code can't explain itself: a non-obvious
  constraint, a workaround for specific tool/library behavior, a reason one
  option was picked over another. If a comment just restates the line below it
  in English (`# Move focus to the parent container` above
  `bindsym $mod+a focus parent`), delete it - the code already says that.
- Don't describe the current state of a file relative to its past self
  ("previously this used X", "renamed from Y", "see git history for the old
  version"). That context belongs in the commit message, not the file - it
  rots the moment something changes again, and git already has the real
  history.
- Don't leave a commented-out line/block with no note on why it's kept (an
  alternate value, a disabled option copied from an example config). Either
  delete it or, if it's genuinely worth surfacing as an available option, say
  why in one short line - not by leaving dead code to explain itself.
- Keep it short. One line beats a paragraph; a paragraph should be rare and
  reserved for something that's genuinely intricate (e.g. explaining a
  non-obvious GTK layout quirk once, not per occurrence).
