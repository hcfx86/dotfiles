---
name: terraform-infra
description: "Operate and edit the terraform-infra infrastructure repo."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [terraform, aws, ssm, talos, kubernetes, cluster]
    category: software-development
    related_skills: [renovate-pr-triage, kubernetes-cluster-triage, nix-dotfiles]
---

# terraform-infra operations

## When to Use

Any change under `~/src/<org>/terraform-infra` (Terraform stacks, SSM
secrets, cluster access configs, Talos/Kubernetes version PRs, provider or
lockfile updates) or asking how the cluster credentials are stored/fetched.

The repo is one root Terraform stack with domain modules under `modules/`:
`cluster` (Talos cluster, home workers, namespaces, RBAC and access configs),
`edge` (Cloudflare zone, DNS and tunnel), `regate53`, `home-network`
(RouterOS), `tailscale`, `object-storage` (R2 and B2 buckets), `openrouter`
and `identity` (Cloudflare Access OIDC and AWS IAM). Shared configuration is in
the root `locals.tf`, SSM data sources in `secrets.tf` and published SSM
parameters in `ssm.tf`. Run Terraform from the repository root. Runbooks live
in the `runbooks` submodule.

## Change protocol

Follow the shared change protocol before editing anything: inspect read-only,
then present the proposed changes, alternatives, recommendation and what will
not be touched, and wait for explicit approval. After approval, local branches
and local commits are allowed, but report the branch name and commit hash;
never push, open/edit/close/merge PRs, or run mutating `gh` commands unless the
user asks. Do not upload/delete SSM parameters, delete `.tfvars`, or run
`terraform apply` without explicit approval.

## Auth and secret hygiene

- Assume the AWS role in the same shell command as every AWS/Terraform/SSM
action:

  ```bash
  PATH="$HOME/.nix-profile/bin:$PATH" eval "$($HOME/dotfiles/scripts/infra/aws-assume <aws-profile>)" && aws sts get-caller-identity
  ```

  If MFA is required the script needs `/dev/tty`; ask the user to run
  `awsume <aws-profile>` in their shell rather than looping.
- Never print values from SSM parameters or `.tfvars` files. To migrate a
  tfvars secret, parse the file inside a local script and pass the value
  directly to `aws ssm put-parameter ... --value "$val"`; print only parameter
  names/types. Verify with:

  ```bash
  aws ssm get-parameters-by-path --path <ssm-prefix>/terraform --recursive \
    --query 'Parameters[].[Name,Type]' --output table
  ```

## Secrets convention

All Terraform secret inputs live in SSM under `<ssm-prefix>/terraform/<name>` and are
read through `data "aws_ssm_parameter" "..." { name = "${local.ssm_prefix}/..." }`.
No stack should require a `terraform.tfvars`, `TF_VAR_*`, or env var for a
secret. Packer's `HCLOUD_TOKEN` is still an env var but the runbook reads it
from SSM into the command's environment only.

Workflow for migrating a stack (only after approval; do this before handing off the code change):

1. Confirm which keys are still tfvars/env-loaded: list variable names without
   values (`grep -oE '^[A-Za-z_][A-Za-z0-9_-]*' terraform.tfvars`).
2. Upload missing values to SSM with `aws ssm put-parameter --type SecureString
   --overwrite`; reuse an existing parameter when another stack already owns
   the same secret (for example `cloudflare_api_token`).
3. Add `secrets.tf` with the `aws_ssm_parameter` data sources and switch
   provider/resource references to `.value`. Remove the sensitive `variable`
   blocks. If the stack has no AWS provider, add
   `provider "aws" { region = "eu-south-2" }`, add `hashicorp/aws` to
   `required_providers`, then run `terraform init -backend=false` in that stack
   so `.terraform.lock.hcl` records the AWS provider; commit the lockfile.
4. Run `terraform fmt -check` and `terraform validate`. A worktree has no
   `.terraform` directory: symlink the original checkout's `.terraform` into the
   worktree only for `terraform validate`, then remove the symlink. Validate
   every changed stack independently.
5. After the SSM parameters exist, delete the gitignored `.tfvars` files from
   the workstation so the stack cannot silently fall back to them.

## Terraform apply discipline

- Do not run `terraform apply` against a live stack unless the user asked;
  `terraform plan` is read-only and needs the assumed AWS role/backend.
- Adding `aws_ssm_parameter` resources for parameters that were uploaded
  manually means the next apply adopts/overwrites them into state. Tell the user
  an apply is pending; the values (and wrappers reading them) work immediately.
- Any live `kubectl patch` or manual SSM upload made outside Terraform is drift
  until the matching code lands and is applied; say so explicitly.

## Cluster access configs (no files on the workstation)

The root `ssm.tf` publishes client configs from `modules/cluster` outputs to
SSM (`overwrite = true`):

- `<ssm-prefix>/terraform/talosconfig` — admin Talos config (`SecureString`)
- `<ssm-prefix>/terraform/kubeconfig` — break-glass Kubernetes admin kubeconfig
  (`SecureString`)
- `<ssm-prefix>/terraform/kubeconfig_oidc` — day-to-day OIDC kubeconfig (`String`),
  generated from the `talos_cluster_kubeconfig` cluster CA plus the
  `kubectl oidc-login get-token` exec plugin (issuer, client ID, PKCE S256,
  `offline_access` scopes).

The dotfiles wrappers `scripts/infra/kubectl` and `scripts/infra/talosctl` fetch
those parameters into a private temporary file (`mktemp`, `chmod 600`, `trap
rm`), pass `KUBECONFIG`/`--talosconfig` to the real binary, and clean up.
Explicit `KUBECONFIG`/`TALOSCONFIG`/`--kubeconfig`/`--talosconfig` must win.
`scripts/infra/` is on PATH ahead of the Nix binaries, so wrappers must skip
their own directory when resolving the real binary; the kubectl wrapper must
delegate when `KUBECONFIG` is set or kubelogin's exec-plugin invocation
`kubectl oidc-login ...` recurses. Test with the wrapper directory prepended to
PATH: `kubectl get nodes` and `talosctl -n <ip> version` should work without
`~/.kube/config` or `~/.talos/config`; cleanup leaves no `/tmp/cluster-*` files.
The foundation's repo-local `.talosconfig` (`os:reader`) remains only for
Terraform's local-exec health gates; it is not the human admin credential.

## Talos / Kubernetes upgrade PRs

Merging a Talos bump PR is not the upgrade. Follow the runbook:
build the Packer snapshot for the target version, `terraform plan` (expect every
`hcloud_server` and home worker replaced), dry-run each rendered config, drain
and replace control planes one at a time, then workers, final apply and a clean
plan. Never bump `talos_config_contract` together with `talos_version`.

For a review of an upcoming upgrade, read
`references/talos-upgrade-review.md`: verify the real release notes (a Renovate
PR body can embed the wrong changelog heading), check the cluster's actual
configuration against the release's important changes, and note the upstream
CNI Kubernetes test matrix. Update the workstation `talosctl` to the target
release before rolling when the release changes API redaction or removed
client commands; older clients may need `os:admin` instead of `os:reader`.
