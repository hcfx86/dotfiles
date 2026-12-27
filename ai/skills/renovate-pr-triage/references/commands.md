# Commands and reference tables

## Survey

```bash
# repos from local clones, including nested ones
for d in */ ; do [ -d "$d/.git" ] && echo "$d $(git -C "$d" remote get-url origin 2>/dev/null)"; done
find . -maxdepth 4 -name .git -type d

# open PRs per repo
gh pr list -R "$r" --state open --limit 100 \
  --json number,title,author,createdAt,isDraft,headRefName,baseRefName,mergeable,mergeStateStatus,statusCheckRollup

# full detail for one PR (cache to scratch/<repo>_<n>.json)
gh pr view "$n" -R "$r" --json number,title,body,url,author,createdAt,updatedAt,isDraft,mergeable,mergeStateStatus,headRefName,headRefOid,baseRefName,additions,deletions,changedFiles,files,labels,reviewDecision,statusCheckRollup,comments,commits,reviews
```

For non-Renovate PRs in the list, check whether the repo is the user's:
`gh repo view -R O/R --json viewerPermission,isFork,parent`.

## CI and statuses

`statusCheckRollup` mixes check runs (`name`, `status`, `conclusion`) and commit
statuses (`context`, `state`). For a status such as `renovate/artifacts`, the
description (e.g. "Artifact file update failure") is only on the commit-status
endpoint:

```bash
gh api "repos/O/R/commits/$SHA/status" --jq '.statuses[] | "\(.context) \(.state) \(.description)"'
gh api "repos/O/R/commits/$SHA/check-runs" --jq '.check_runs[] | "\(.name) \(.status) \(.conclusion)"'
```

`mergeStateStatus` meanings:

```
CLEAN     every required check passed, no conflicts
UNSTABLE  a non-required check/status failed; PR is still mergeable
BLOCKED   a required check or ruleset condition failed, or conflicts exist
UNKNOWN   GitHub has not finished computing the merge ref; refetch
```

Failing job logs: find the run ID in a check's `detailsUrl`, then
`gh run view <RUN_ID> --log-failed -R O/R`.

## Checking committed generated output

```bash
# what the generated file on the PR head actually claims
gh api "repos/O/R/contents/components/07-logging/rendered/alloy.yaml?ref=$HEAD_SHA" \
  -H 'Accept: application/vnd.github.raw' | grep -E 'helm.sh/chart:|image:'

# what the pin says
gh pr diff "$n" -R "$r" | grep -E '^[+-].*(VERSION|image|version)'
```

Reproduce the render in a worktree (never in the user's checkout):

```bash
SCRATCH="$HOME/.cache/scratch"
mkdir -p "$SCRATCH"
git worktree add --detach "$SCRATCH/wt" HEAD
git -C "$SCRATCH/wt" fetch origin pull/N/head
git -C "$SCRATCH/wt" reset --hard FETCH_HEAD
( cd "$SCRATCH/wt" && task render:<name> )
git -C "$SCRATCH/wt" status --short
# cleanup
git worktree remove --force "$SCRATCH/wt"
```

If the render task fails, capture the exact schema/values error and report the
PR as FIX. If it succeeds and files change, list which generated files the PR
is missing. If the error is a values key the chart removed, delete the key and
re-render, then verify the rendered resource still has the intended default
(e.g. the Traefik Service remains `spec.type: LoadBalancer`).

## Post-merge rendered-output drift

`renovate/artifacts` is a non-required status, so a PR with stale rendered files
can merge with `UNSTABLE` and leave `main` with the Taskfile pin ahead of the
committed output. After merging any rendered-change PR, compare the pin with
the chart version embedded in each derived rendered file:

```bash
git fetch origin
git show origin/main:Taskfile.yml | awk '/render:<chart>:/{f=1} f&&/VERSION:/{print; exit}'
git show origin/main:components/.../rendered/<file>.yaml | grep -m1 'helm.sh/chart:'
```

Repair in a worktree off `origin/main`:

```bash
SCRATCH="$HOME/.cache/scratch"
mkdir -p "$SCRATCH"
git worktree add -b fix/render-drift "$SCRATCH/render" origin/main
cd "$SCRATCH/render"
task render:all
git status --short          # expect only the stale components/*/rendered files
git diff --stat
git add <changed rendered files>
git commit -m "fix: re-render <components>"
git push -u origin fix/render-drift
# write the body to a file; backticks in a double-quoted --body run as commands
gh pr create --title "fix: re-render <components>" --body-file "$SCRATCH/body.md"
```

Get the PR green and merge it; the live cluster only receives the corrected
manifests once `main` changes.

## Renovate artifactErrors / post-upgrade render helper

When a Renovate branch warns `artifactErrors`, read the Renovate runner log —
the truncated status description hides the failing tool:

```bash
gh run list -R O/renovate-config --workflow renovate -L 5 \
  --json databaseId,createdAt,status,conclusion
gh run view <run-id> -R O/renovate-config --log > "$SCRATCH/renovate.log"
grep -nE 'artifactErrors|Failed to run task|executable file not found|ERROR' \
  "$SCRATCH/renovate.log"
```

Renovate's `postUpgradeTasks` run inside the Renovate image, which has `curl`
and `install-tool` but not necessarily the repo's render tools. A missing tool
aborts `task render:all` (for example `python3: executable file not found in
$PATH` in `split-crds`), leaving the branch with partial or stale rendered
manifests. Fix the repo's render helper, not the PR branch — install the tool
with `install-tool` and a pinned version that Renovate can bump:

```bash
# renovate: datasource=github-releases packageName=containerbase/python-prebuild
PYTHON_VERSION="3.14.10"

if ! command -v python3 >/dev/null; then
  install-tool python "${PYTHON_VERSION}"
fi
```

Keep the helper's existing pattern for `helm` and `task` (the script pipes all
output to stderr because Renovate reports only stderr). Merge the helper fix,
then verify with a manual Renovate run:

```bash
gh workflow run renovate.yml -R O/renovate-config
gh run list -R O/renovate-config --workflow renovate -L 1 \
  --json databaseId,status,conclusion,createdAt
gh run view <run-id> -R O/renovate-config --log | grep -c artifactErrors
# expect 0, and no 'executable file not found' / 'Failed to run task'
```

After the rerun, existing Renovate branches should be rebased and re-rendered;
confirm their PR diffs contain the rendered manifest changes as well as the pin.

## Inherently broken main

```bash
# did the PR touch the failing crate/dependency at all?
gh pr diff "$n" -R "$r" | grep -i <failing-dep>

# when did the failing pin change, and what does base pin?
git log -S '<rev-or-version>' --oneline -- path/to/lockfile
git show <base-commit>:Cargo.lock | grep -A3 'name = "<crate>"'

# failing runs on the base branch (if any)
gh run list -R O/R -b main -L 10 --json workflowName,conclusion,createdAt,headSha
```

## Fixing a flagged PR on its branch

```bash
# worktree on the Renovate branch (never edit the user's main checkout)
SCRATCH="$HOME/.cache/scratch"
mkdir -p "$SCRATCH"
git worktree add -b <branch> "$SCRATCH/wt" origin/<branch>
# a stale Renovate branch can reintroduce old rendered files; sync main first
git -C "$SCRATCH/wt" merge --no-edit origin/main
# edit, then run the repo's own gate; examples:
( cd "$SCRATCH/wt" && nix flake check --print-build-logs )
# or: task render:<name>; cargo test --locked; etc.

# commit and push the fix to the PR branch
git -C "$SCRATCH/wt" add -p
git -C "$SCRATCH/wt" commit -m "fix(scope): <what the bump broke>"
git -C "$SCRATCH/wt" push origin HEAD:<branch>

# wait for the rerun; checks may be absent for the first few seconds
gh pr checks <n> -R O/R --watch --interval 15
gh pr view <n> -R O/R --json state,mergeStateStatus,autoMergeRequest
```

When `renovate.json` has `lockFileMaintenance.automerge: true`, the PR merges
itself once the new checks pass — do not leave the user to merge it manually.

Nix flake-input module default failure:

```text
error: <name> cannot be found in pkgs
```

A new revision of a flake input's NixOS module sets its package option default
with `pkgs.<name>`, but nixpkgs does not contain the package — the repo supplies
it through `specialArgs`. Inspect the input's package attributes and pin the
option explicitly:

```bash
nix eval --json github:OWNER/REPO/<rev>#packages.x86_64-linux --apply builtins.attrNames
# e.g. ["comin","default",...]; default is the built package
```

```nix
services.<name> = {
  enable = true;
  package = <input>.packages.${pkgs.stdenv.hostPlatform.system}.default;
};
```

## Rust dependency tracking a git branch

When `Cargo.toml` pins `git = "...", branch = "main"`, Cargo.lock still pins
the commit that was current when the lock was refreshed. A base break caused
by that moving branch is fixed against the current upstream head, not the old
pin:

```bash
# update every crate from that git source to the branch's current head
cargo update -p <crate>
# confirm the source rev in Cargo.lock changed for all sibling crates
grep -A2 'name = "<crate>"' Cargo.lock

# one crate, or two versions?
cargo tree -i metrics --locked       # errors if both 0.24 and 0.25 are present
cargo tree -p hickory-server -e features --locked | grep metrics

# run the full CI gate, in order, because a compile error masks later steps
cargo fmt --check
cargo clippy --all-targets --locked -- -D warnings
cargo test --locked -- --include-ignored
cargo deny check
```

`cargo deny check` fetches the live advisory database. An unmaintained-crate
advisory with no safe upgrade blocks CI after a build fix; either replace the
crate or add the advisory ID to `[advisories].ignore` with a one-line reason.
If a test asserts an upstream crate's metric series, treat a duplicate
instrumentation crate version in the lock as a real failure, not test flake —
hold the bump until the upstream crate moves to the new version.

## Holding an incompatible metrics/instrumentation family

When the upstream crate still records into the old `metrics` generation, keep
the app and exporter on the matching line and stop Renovate recreating the PR.
A closed Renovate PR is "Immortal" and gets recreated on the next run unless a
config hold lands. Add per-package rules to the repo's `renovate.json` (they
merge into any existing group rule):

```json
{
  "description": "hickory-server still records into metrics 0.24; 0.25 splits the recorder and hickory's series vanish.",
  "matchPackageNames": ["metrics"],
  "allowedVersions": "<0.25"
},
{
  "matchPackageNames": ["metrics-exporter-prometheus"],
  "allowedVersions": "<0.19"
},
{
  "matchPackageNames": ["metrics-util"],
  "allowedVersions": "<0.21"
}
```

Use each package's own next-minor bound: in 0.x, 0.18→0.19 is a minor, so a
shared `<0.25` bound would still allow the exporter bump and
`cargo tree -i metrics` would remain ambiguous. Merge the config PR through the
normal gate, close the old PR with the failing-test/duplicate-version reason,
and verify `cargo tree -i metrics --locked` shows one version. Delete the rules
once the upstream Cargo.toml moves to the new metrics generation.

## Shared fix for several Renovate PRs

When one main break blocks several Renovate PRs, create one fix branch/PR and
check that it merges cleanly into each Renovate branch before pushing:

```bash
# one fix branch already pushed as origin/fix-branch
for br in renovate/a renovate/b; do
  git merge-tree --write-tree --messages origin/fix-branch "origin/$br" >/dev/null \
    && echo "$br clean" || echo "$br conflicts"
done

# merge the fix into each Renovate branch and push
git worktree add --detach "$SCRATCH/pr-a" origin/renovate/a
git -C "$SCRATCH/pr-a" merge --no-edit origin/fix-branch
git -C "$SCRATCH/pr-a" push origin HEAD:renovate/a
```

This makes every PR's checks run against the fix immediately. Whichever PR
merges first (an automerged one can squash the whole branch) carries the fix
to main; close the standalone fix PR as superseded if its content is already
in main.

## Live cluster cross-check

```bash
kubectl get nodes -o wide
kubectl get kustomizations -A
kubectl get helmreleases -A
kubectl get deploy,sts,ds -A -o json   # extract container images
kubectl get events -A --sort-by=.lastTimestamp
kubectl get alerts,providers,receivers,imagerepositories -A   # Flux API usage
```

Check the repo's runbooks/README for the upgrade procedure before judging an
OS/Kubernetes version bump: which image/snapshot must be built first, whether
the upgrade replaces nodes, and which config-format pin must stay unchanged.
Then check the CNI's upstream documentation for the Kubernetes versions it is
tested against.

## Renovate runner and App token failures

An all-repo overview needs failed Actions as well as open PRs. List recent runs
per repo and isolate active failures from stale branch history:

```bash
gh run list -R O/R -L 40 --json databaseId,workflowName,displayTitle,headBranch,status,conclusion,createdAt,url
```

The Renovate scheduler is the workflow in the config repo (`renovate.yml`), not
a workflow in each target repo:

```bash
gh run list -R O/renovate-config --workflow renovate -L 10 \
  --json databaseId,status,conclusion,createdAt,event,url
gh run view <run-id> --log-failed -R O/renovate-config
```

Secrets and variables expose names and update timestamps (never values), which
is enough to correlate a rotation with a failure:

```bash
gh api repos/O/R/actions/secrets \
  --jq '.secrets[] | "\(.name) updated \(.updated_at)"'
gh api repos/O/R/actions/variables \
  --jq '.variables[] | "\(.name)=\(.value) updated \(.updated_at)"'
grep -rnE 'secrets\.|vars\.' .github/workflows
```

Diagnosis for `actions/create-github-app-token`:

- `Mint a token from the ... App` fails with `401 A JSON web token could not be
  decoded` at `/users/<owner>/installation`: the JWT is signed with a key the
  App no longer accepts — a key was rotated/deleted in App settings, the App
  ID does not match, or the secret exists in a different repo than the workflow
  that runs. Compare the workflow repo's secret `updated_at` with the last green
  run; if another repo got a new `*_APP_PRIVATE_KEY` at the same time, the
  rotation landed in the wrong repo.
- The `app-id` input deprecation warning is not the failure.
- `action_required` on a PR check usually means a workflow is waiting for
  maintainer approval, not a failed test.

Fix and verify:

```bash
# 1. GitHub App settings -> Generate a private key
# 2. set it and the App's Client ID on the repo whose workflow mints the token
gh secret set <NAME>_APP_PRIVATE_KEY --repo O/R < <new>.private-key.pem
gh variable set <NAME>_APP_CLIENT_ID --repo O/R --body <client-id>
# 3. run it and confirm the run succeeds
gh workflow run <workflow>.yml -R O/R
gh run list -R O/R --workflow <workflow> -L 2
```

### Migrating `app-id` to `client-id`

`actions/create-github-app-token` deprecated the `app-id` input in favour of
`client-id`. The Client ID is the non-numeric string (`Iv1.…` or `Iv23…`) in
the App's settings under **About**; it is not the numeric App ID and cannot be
fetched with a user `gh` token for a private App. Ask the user to copy it.

Migrate without breaking the scheduled workflow:

1. Set the new repo variable first
   (`gh variable set <NAME>_APP_CLIENT_ID --repo O/R --body <client-id>`).
   Leave the old `*_APP_ID` variable in place: `main` still references it.
2. Change the workflow input from
   `app-id: ${{ vars.<NAME>_APP_ID }}` to
   `client-id: ${{ vars.<NAME>_APP_CLIENT_ID }}`, and update runbooks that
   name the variables.
3. Verify on the branch before merge — `workflow_dispatch` works from a
   non-default branch and repo variables/secrets are available there:
   `gh workflow run <workflow>.yml -R O/R --ref <branch>`. Check that the
   `Mint a token from the ... App` step succeeds
   (`gh run view <run-id> --json jobs --jq '.jobs[].steps[] | {name,conclusion}'`);
   the full Renovate step may run for minutes, so stop once token minting is
   green.
4. After the PR merges, delete the old variable:
   `gh variable delete <NAME>_APP_ID --repo O/R`.

`ci-title` in these repos accepts only `feat`, `fix`, or `chore` prefixes — a
`docs:` PR title fails even for docs-only changes; use `chore(secrets): ...`
for runbook edits.

Per-repo App keys only split ownership; any key mints tokens for every repo the
App is installed on. Grep the workflows before blaming or copying a key: a repo
whose workflows never reference the secret (for example it only uses a
different App) holds an unused stray key. After the real workflow repo is
green, delete the stray secret and variable there, and delete the App-side key
fingerprint only if it is not the key the working repo uses.
