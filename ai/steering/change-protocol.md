---
inclusion: always
---

# Change protocol

Read-only investigation is always allowed: reading files, `git log/show/diff`,
listing repos and PRs, `kubectl get/describe/logs`, read-only `gh pr view` /
`gh pr checks` / `gh run view`, and `terraform plan`/`validate`.

Do not change anything until the user has seen and approved a proposal.

## Before changing anything

Reply with:

- **Understood** — what the user is asking for.
- **Proposed changes** — the repos, branches/worktrees, files, and commands
  involved.
- **Options considered** — realistic alternatives and their tradeoffs.
- **Recommendation** — which option you recommend and why.
- **Not touching** — what stays out of scope.

Then stop and wait for an explicit go-ahead. If the scope changes while
working, stop and ask again. Approval applies to the change described, not a
blanket permission for later steps.

Changes include, but are not limited to: editing or deleting files, `git add` /
`git commit` / `git switch`, creating or removing worktrees, `git push`, any
mutating `gh` command, writing to AWS/SSM, `terraform apply`/`import`/state
changes, `kubectl` mutations (patch, delete, apply, drain, rollout restart),
and workstation/system changes.

## Git and GitHub

- Local branches and local commits are allowed for approved work.
- Always report the branch name(s), commit hash(es), and changed files so the
  user can review the commit history.
- Never push a branch, delete a remote branch, or run `gh pr create`, `gh pr
  edit`, `gh pr close`, `gh pr review`, or `gh pr merge` unless the user
  explicitly asks for that action.
- Leave commits for the user to review and push. Do not merge PRs yourself.

## Reporting

When finished, report what changed, the branch and commit containing it, what
was verified, and any remaining state (for example, a pending `terraform
apply` or something that still needs to be pushed).
