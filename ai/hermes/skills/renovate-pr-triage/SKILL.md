---
name: renovate-pr-triage
description: "Use when triaging Renovate/dependency PR backlogs."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [github, renovate, dependencies, pull-requests, triage, ci, kubernetes]
    category: software-development
    related_skills: [github, requesting-code-review, kubernetes-cluster-triage]
---

# Renovate / dependency-PR backlog triage

Review a backlog of open Renovate (or grouped dependency-bump) PRs across many
repos and decide which are mergeable. **Review only by default:** do not merge,
approve, comment, push, or close unless the user explicitly asks. Follow the
shared change protocol: present a proposal and wait for approval before editing.
Local branches and local commits for an agreed fix are allowed, but report the
branch and commit hash; never push to remote branches or run `gh pr create`,
`gh pr edit`, `gh pr close`, `gh pr review`, or `gh pr merge` unless instructed.

## When to Use

- The user asks to review or triage open Renovate/dependency PRs, especially a
  backlog spread across several repositories.
- You owe mergeability verdicts backed by CI results and generated artifacts.
- Dependency bumps touch infrastructure the user runs (Kubernetes, Terraform,
  OS images) and the verdict needs the live deployed state.

## Procedure

1. **Build the repo list from local clones**, including nested clones
   (`find . -maxdepth 4 -name .git -type d`). For each, list open PRs and pull
   full JSON for those in scope; cache the JSON under scratch so later steps do
   not refetch. Exact commands are in `references/commands.md`.
2. **Separate non-Renovate PRs** from the list and check permissions
   (`gh repo view --json viewerPermission`). A PR in an upstream repo where the
   user only has READ is not a merge candidate.
3. **Read the diff and the PR body.** `gh pr view --json files` often omits the
   patch text — use `gh pr diff N -R O/R`. The Renovate body embeds upstream
   release notes; grep for `BREAKING`, `Upgrade Notes`, `deprecated`,
   `removed`, `requires`, `action required`, and repo-specific notes. Note
   whether the body says `Automerge: Enabled/Disabled`.
4. **Triage CI and merge state.** `mergeStateStatus`: `CLEAN` = all good;
   `UNSTABLE` = a non-required check is failing but the PR is still mergeable;
   `BLOCKED` = required check/ruleset failing; `UNKNOWN` = merge ref still being
   computed, refetch. Failing logs: `gh run view RUN_ID --log-failed -R O/R`.
   A green validate job only proves what is already in the repo builds.
5. **Verify committed generated output.** Repos that render charts into
   committed `rendered/` files via Renovate `postUpgradeTasks` can end up with
   the pin bumped in `Taskfile.yml`/values while the generated files are stale
   or only partially updated. A `renovate/artifacts` status of FAILURE
   ("Artifact file update failure") is the signal; it can also come from an
   unrelated component failing in a render-all task, so inspect the PR head's
   files rather than assuming this dependency's output is wrong. A green
   `ci-validate` does not catch stale output, because it validates what is
   already committed. Compare the generated file's embedded `helm.sh/chart:` /
   `image:` version against the new pin on the PR head, and check **every** file
   derived from that pin — one chart rendering into two manifests must update
   both.   Reproduce the repo's render task in a throwaway `git worktree` to see
   what is missing and whether rendering even succeeds; schema validation can
   fail on a chart minor that removed a values key. The Renovate runner's own
   log carries the full `artifactErrors` stderr (`gh run view <run-id> --log -R
   O/renovate-config`, grep `artifactErrors`). The Renovate image has `curl`
   and `install-tool` but not the repo's `helm`, `task`, or `python3`; if the
   helper needs a tool, install a pinned version with `install-tool` and a
   matching `# renovate:` comment in the helper, merge, rerun the Renovate
   workflow, and confirm the new log has no `artifactErrors`. Recipe in
   `references/commands.md`. An artifacts failure is a non-required status in
   these repos, so an `UNSTABLE` PR can still merge; if one does, verify
   `origin/main` immediately (rendered `helm.sh/chart:` vs the Taskfile pin)
   and repair it with a fresh `task render:all` commit/PR. Merging the stale PR
   is not the fix.
6. **Check for inherited breakage** before blaming a PR for a red check. Compare
   with the base branch and check whether the diff touches the failing
   component. A red `main` — commonly after a lockfile-maintenance or grouped
   dependency update — makes every PR fail identically. For Rust git deps,
   inspect `git show <base>:Cargo.lock` and `git log -S <rev>`; when the
   dependency tracks `branch = "main"`, the lock pins an old commit: fix the
   code against the current upstream head and bump the lock pin with
   `cargo update -p <crate>` rather than adapting only to the stale pin, or the
   next lockfile maintenance breaks it again. For grouped bumps, watch for two
   versions of an instrumentation crate in the lockfile (`cargo tree -i <crate>`
   will say the specification is ambiguous); the PR body may warn that an
   upstream crate's metrics silently vanish, and tests asserting the upstream
   metric series will fail. For Nix flakes, a new flake-input module revision
   may default an option to `pkgs.<name>` while the repo supplies it via
   `specialArgs` — fix it by setting the service's package option to
   `<input>.packages.${pkgs.stdenv.hostPlatform.system}.default`.
7. **Cross-check infra PRs against the live cluster** when the repos deploy
   one. Compare deployed images/versions (`kubectl get nodes -o wide`,
   `kubectl get kustomizations -A`, `kubectl get helmreleases -A`,
   `kubectl get deploy,sts,ds -A -o json`) with each PR's target pin. A NotReady
   parent Kustomization blocks its dependents, so a dependent PR has no effect
   until the parent is fixed. Separate stale leftovers (old Error/Completed
   pods whose Deployment is healthy) from live failures by reading logs and
   `describe`; for the remediation workflow use `kubernetes-cluster-triage`.
   For OS/Kubernetes upgrades, read the repo's runbook first:
   "merge is not the upgrade" — snapshot/image build prerequisite, node-by-node
   replacement, config-contract pin that must not move with the version, and
   the CNI/plugin upstream Kubernetes compatibility matrix. The
   `terraform-infra` skill carries the detailed Talos/Kubernetes upgrade review
   checklist.
8. **Classify and report.** Buckets: **MERGE** (CI green, generated output
   complete, no breaking behavior for this deployment), **FIX** (needs
   re-render/values fix, or inherits a red main that must be fixed first),
   **HOLD / CAREFUL** (operational upgrade or behavior change needing a window
   or config/dashboard verification). Lead with one fenced-block table (PR,
   change, CI result, verdict), then per-bucket notes with exact failing
   output, then live cluster state, then a suggested order: fix live incidents
   first, merge safe ones, fix/hold the rest. No markdown tables outside
   fenced blocks.
9. **Fix a flagged PR only when the user asks.** Follow the shared change
   protocol: present the proposed fix and wait for approval before editing.
   Create a local branch/worktree for the fix; do not edit the user's checkout
   in place. If that branch's base is behind current `main`, merge `origin/main`
   into the local branch so the fix does not drop later main changes or regress
   already-rendered files. Make the source fix there — a Renovate lockfile PR
   cannot fix a code incompatibility itself — run the repo's own check (render
   task, `nix flake check`, tests), then commit locally and report the branch,
   commit hash, and diff. Never push to the PR branch, open/edit/close a PR, or
   run `gh pr merge` unless the user explicitly asks. If several Renovate PRs
   inherit the same broken main, prepare one local fix branch and tell the user
   which PRs it applies to rather than pushing to remote branches yourself.
   For a flake input whose module defaults to `pkgs.<name>`, set
   the service package option to
   `<input>.packages.${pkgs.stdenv.hostPlatform.system}.default`. The user
   reviews and pushes the commit; after they merge and Flux applies it, verify
   the GitOps controller has applied the new main revision and the workload
   reports the new version before calling the fix live; Flux applies
   asynchronously. Recipe in `references/commands.md`.
10. **For a whole-org overview or a backlog that stopped moving, check Actions,
    not just PRs.** List open PRs and recent failed/active runs per repo
    (`gh run list -R O/R -L 40 --json ...`), including the repo that runs
    Renovate itself (`renovate-config`'s `renovate` workflow). A failed Renovate
    job stops all new or updated dependency PRs even while existing PRs look
    unchanged. Separate live failures from stale branch runs: a failure on a
    deleted/superseded branch, or on a main that has a later green run, is
    history. For a Renovate App token failure (`Mint a token from the ... App`
    → `401 A JSON web token could not be decoded`), diagnose the App key in
    `references/commands.md`. Keep workflow GitHub App auth current:
    `actions/create-github-app-token` deprecated `app-id` in favour of
    `client-id`, which takes the App's non-numeric `Iv1.…`/`Iv23…` Client ID,
    not the numeric App ID. Migration and verification steps are in
    `references/commands.md`.

## Pitfalls

- Do not treat a failing check as proof the PR caused it — inspect the diff and
  the base branch first.
- Do not trust `renovate/artifacts` success either: partial renders can still be
  committed, and missing generated-file diffs mean the bump is a no-op or
  inconsistent after merge.
- Do not leave worktrees, edits, or generated files in the user's checkouts;
  use the scratch directory and remove worktrees afterward.
- Missing Helm chart values after an upgrade fail at render/schema time, not at
  apply time — run the repo's own render task on the PR head instead of
  reasoning from the release notes alone. When a chart minor removes a values
  key, delete the key, re-render, and inspect the rendered object to confirm
  the chart default preserves the intended field (for example, a Service must
  still render `spec.type: LoadBalancer`).
- In the infra repos `ci-title` accepts only `feat:`, `fix:`, or `chore:` (with an
  optional lowercase scope); `refactor:`, `docs:`, and `perf:` fail even when
  the content is valid. Rename the PR title before waiting on the other
  checks — the title becomes the squash-merge commit subject.
- Run the complete gate chain before calling a PR fixed: a compile error masks
  later steps (`cargo fmt --check`, `clippy -D warnings`, tests, `cargo deny
  check`). A newly published advisory on a transitive crate can block CI even
  after the build is green — fix it (replace the crate) or add a justified
  ignore to `deny.toml`; check `cargo tree -i <crate>` first.
- A green build is not proof a grouped bump is safe: if an instrumentation
  crate's version no longer matches what the upstream crate compiles against,
  its metrics vanish silently. Do not merge that bump until the upstream crate
  moves; close the Renovate PR and add per-package `allowedVersions` holds in
  the repo's `renovate.json` (a closed Renovate PR is recreated otherwise). Hold
  each 0.x package at its own next-minor bound — a shared `<0.25` bound does
  not hold `metrics-exporter-prometheus` 0.18→0.19. Remove the holds when the
  upstream moves. Recipe in `references/commands.md`.
- The release-notes block in a Renovate PR body can be for the wrong release
  or point at the next alpha's changelog heading; verify the claims against the
  upstream release page for the actual tag (`gh release view <tag> -R O/R --json body`)
  before treating a deprecation or breaking change as real.
- `gh pr view --json files` may lack patches; `gh pr diff` is authoritative.
- A GitHub App private key is only useful in a repo whose workflows actually
  reference that secret. Any copy can mint tokens for every repo the App is
  installed on, so an unused copy (for example a rotated key stored in a repo
  that only uses a different App) is both dead weight and extra exposure:
  grep the repo's workflows for the secret name before assuming it is used,
  confirm the repo that runs the workflow has the current key, then delete the
  stray secret/variable.
- `actions/create-github-app-token` deprecated `app-id`: use `client-id` with
  the App's `Iv1.…`/`Iv23…` Client ID, not the numeric App ID. Set the new
  `*_APP_CLIENT_ID` repo variable before merging the workflow change and
  delete the old numeric variable afterward; a Client ID cannot be derived
  from the App ID with a user `gh` token, so ask the user to copy it from the
  App settings.

## Verification

Every claim about CI, mergeability, or cluster state comes from a fresh
`gh`/`kubectl` read. A PR is only "mergeable" after checking its generated
artifacts, breaking-change notes, and (for infra) the deployed versions.
