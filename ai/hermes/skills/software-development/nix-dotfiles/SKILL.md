---
name: nix-dotfiles
description: "Edit and verify the Nix/Home Manager dotfiles repo."
version: 1.0.0
author: owner
license: MIT
metadata:
  hermes:
    tags: [nixos, home-manager, dotfiles, flake, hermes]
    related_skills: [hermes-agent]
---

# Nix dotfiles (the repo)

## When to Use

Any change under `~/dotfiles` (Nix modules, Home Manager packages, linked config files, shared agent rules), or verifying/building the flake before switching.

The dotfiles repo at `~/dotfiles` is one flake: `nixosConfigurations.<host>` (NixOS) and `homeConfigurations."<user>"` (work Mac). Home Manager links plain config files out of the store (`mkOutOfStoreSymlink`), so file edits apply without a rebuild; `.nix` edits need `nixos-rebuild switch --flake ~/dotfiles --sudo` or `home-manager switch --flake ~/dotfiles`.

## Workflow

1. Read `CLAUDE.md` and the relevant `home/*.nix` before editing; it states the single-source-of-truth rule (one definition per fact, symlink or compose, never copy text into a second file).
2. Make the change through the Nix module that owns the target, not by hand-editing files under `$HOME`.
3. `git add` every new file BEFORE evaluating/building: flakes only see git-tracked files, and an untracked file makes `builtins.readFile` or `linkEach` fail or silently miss.
4. Format `.nix` with `nixfmt` on the touched file so the repo check stays clean.
5. Verify without sudo:
   - Full system: `nix build --no-link --print-out-paths .#nixosConfigurations.<host>.config.system.build.toplevel`
   - Home Manager only: `nix build --no-link --print-out-paths .#nixosConfigurations.<host>.config.home-manager.users.<user>.home.activationPackage`
   - Confirm what activation will do: `grep -n '<target path>' <activationPackage>/activate`.
   - Inspect an evaluated generated value: `nix eval --raw .#nixosConfigurations.<host>.config.home-manager.users.<user>.<attr path>`.
6. If sudo needs a password, stop at verified build. Optionally copy the single generated file into `$HOME` if the user wants it live now, and tell them the rebuild command for the rest.

## Patterns

- `scripts/infra/` is prepended to PATH for interactive shells, ahead of the Nix profile. A wrapper there that shares a name with a real binary (`kubectl`, `talosctl`, `aws-assume`) must resolve the real binary by skipping its own directory or it recurses; it must also defer to the real command when the caller sets the explicit config env var/flag (`KUBECONFIG`, `TALOSCONFIG`, `--kubeconfig`, `--talosconfig`). A `kubectl` wrapper that fetches its config from SSM must delegate when `KUBECONFIG` is already set because kubelogin's exec plugin invokes `kubectl oidc-login ...` from inside the wrapper's child process. Test a new wrapper with the script directory prepended to PATH.
- The user's dotfiles checkout may have local-only commits ahead of `origin/main`; make PR changes in a worktree based on `origin/main` and never pull/rebase or copy files into their working tree behind their back.
- Shared steering/rules for agents: keep one canonical file under `ai/.kiro/steering/`; symlink `ai/.claude/rules/` entries to it, and for Hermes append the same files (Kiro frontmatter stripped) to `~/.hermes/SOUL.md` via `services.hermes-agent.hermesHomeFiles."SOUL.md"` in `home/hermes.nix`. Hermes has no always-on rules directory; SOUL.md is the only always-loaded user file, and skills are on-demand.
- Per-file links keep agent state dirs out of the repo: `linkEach` in `home/common.nix` reads the directory with `builtins.readDir` and symlinks only named files, so new files in `ai/.kiro/steering/` are picked up automatically.
- Platform split: `home/common.nix` (both), `home/linux.nix` + `home/hermes.nix` (<host> only), `home/darwin.nix` (Mac only). The Mac config does not receive the `hermes-agent` flake input, so Hermes config belongs in `home/hermes.nix`.
- Repo comment convention: point at sibling copies that must stay in sync (see the header comment in `ai/.kiro/steering/*.md` and `.editorconfig`).
