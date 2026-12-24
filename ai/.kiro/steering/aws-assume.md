---
inclusion: always
---

<!-- Shared by Kiro (~/.kiro/steering/) and Claude Code (~/.claude/rules/, a symlink here).
     Hermes appends it to ~/.hermes/SOUL.md (home/hermes.nix), minus the frontmatter.
     Edit only this file; `inclusion` is Kiro-only. -->

# AWS access: always assume a role first

Before running ANY command that needs AWS credentials (`aws`, `terraform`, `terragrunt`,
`kubectl` against EKS, SDK scripts, etc.), load credentials for a profile from `~/.aws/config`
with the `aws-assume` script from the dotfiles repo. Never use static keys, never read
`~/.aws/credentials`, and never print or log credential values.

## The script

- Path: `$HOME/dotfiles/scripts/infra/aws-assume` (macOS: `/Users/<you>/...`, Linux: `/home/<you>/...`;
  the dotfiles repo is always cloned to `~/dotfiles`).
- It does NOT set credentials itself. It prints `export ...` lines on stdout (and a status
  line on stderr) that must be `eval`ed in the same shell.
- It needs bash 5+, `aws` and `jq`, all installed by Home Manager. macOS `/bin/bash` is 3.2, so
  the Nix profile must come first in PATH. On NixOS they're already on PATH, and the extra PATH
  entry below is a harmless no-op.
- The `awsume` shell function in `~/.zsh_aliases` does the same thing, but it is NOT available
  in my non-interactive shell. Do not call `awsume`; call the script by path.

## Exact command form

Each shell command I run is a separate process, so the role MUST be assumed in the same
command as the AWS action, joined with `&&`. The same line works on macOS (zsh) and Linux (bash):

```bash
PATH="$HOME/.nix-profile/bin:$PATH" eval "$($HOME/dotfiles/scripts/infra/aws-assume PROFILE)" && aws sts get-caller-identity
```

Replace `PROFILE` with a profile name from `~/.aws/config` (list them with
`grep '^\[profile' ~/.aws/config`). Replace the trailing command with the real action.

To clear a session: `eval "$($HOME/dotfiles/scripts/infra/aws-assume -u)"`.

## Rules

1. If the user did not name a profile (or an environment that clearly maps to one), ASK which
   profile to use. Never guess. Never default to a production profile (e.g. `example-vendor-prod`,
   `example-vendor-prod-us1`, `example-corp-us-*`/`example-corp-eu-*` customer locations) without explicit
   confirmation.
2. The first time per session, run `aws sts get-caller-identity` after assuming, and check the
   account/role matches what the user intended before doing anything else.
3. Prefer read-only actions. Ask for confirmation before mutating AWS resources (create, update,
   delete, `terraform apply`, etc.).
4. MFA: for MFA-protected profiles the script reads a code from `/dev/tty`, which I do not have.
   It reuses a cached MFA session (`~/.aws/cli/cache/aws-assume-*.json`) until it expires. If the
   script fails with `no terminal to read the MFA code from` or asks for a code, STOP. Do not retry
   in a loop. Tell the user to run `awsume PROFILE` once in their own terminal, then retry.
5. Set a command timeout of ~30 seconds so a stuck MFA prompt cannot hang the session.
6. Expired credentials (`ExpiredToken`, `AWSUME_EXPIRATION` in the past): re-run the assume
   command. Do not switch to another profile to work around an error.
