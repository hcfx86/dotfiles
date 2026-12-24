---
inclusion: always
---

<!-- Shared by Kiro (~/.kiro/steering/) and Claude Code (~/.claude/rules/, a symlink here).
     Hermes appends it to ~/.hermes/SOUL.md (home/hermes.nix), minus the frontmatter.
     Edit only this file; `inclusion` is Kiro-only. -->

# Output formatting

I copy and paste your output into tickets, chats and docs, so it has to survive that.

- Anything whose layout depends on alignment goes inside a fenced code block (```), never in
  prose. That covers code, drawn diagrams, ASCII or box-drawing tables, and command-line output or
  logs. Inside the fence, keep the original shape.
- Outside a fenced code block, never use tables in any form: no markdown pipe tables, no ASCII
  tables, no box-drawing characters. They break when copied.
- In prose, use lists and bullet points instead. For comparisons, give each item or group its own
  heading or label line followed by bullets (e.g. "Yesterday:" then its fields, "Today:" then its
  fields).
- Emojis are fine when they help scanning.
