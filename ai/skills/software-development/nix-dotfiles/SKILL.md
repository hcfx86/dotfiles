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

1. Follow the shared steering (under `ai/steering/`) and read the relevant `home/*.nix` before editing; the single-source-of-truth rule means one definition per fact, linked or composed, never copied into a second file.
2. Make the change through the Nix module that owns the target, not by hand-editing files under `$HOME`.
3. `git add` every new file BEFORE evaluating/building: flakes only see git-tracked files, and an untracked file makes `builtins.readFile` or `linkEach` fail or silently miss.
4. Format `.nix` with `nixfmt` on the touched file so the repo check stays clean.
5. Verify without sudo, using `path:$HOME/dotfiles#...` (NOT `.#...` and NOT bare `path:.`): `local/identifiers.nix` is untracked, so a git-ref flake fails with "Path 'local/identifiers.nix' ... is not tracked by Git"; a bare `path:.` is evaluated as a plain directory, not a flake (`does not provide attribute 'packages.<system>.default'`). The `#attr` part makes it a flake ref:
   - Full system: `nix build --no-link --print-out-paths "path:$HOME/dotfiles#nixosConfigurations.<host>.config.system.build.toplevel"`
   - Home Manager only: `nix build --no-link --print-out-paths "path:$HOME/dotfiles#nixosConfigurations.<host>.config.home-manager.users.<user>.home.activationPackage"`
   - Confirm what activation will do: `grep -n '<target path>' <activationPackage>/activate`.
   - Inspect an evaluated generated value: `nix eval --raw "path:$HOME/dotfiles#nixosConfigurations.<host>.config.home-manager.users.<user>.<attr path>"`.
6. If sudo needs a password, stop at verified build. Optionally copy the single generated file into `$HOME` if the user wants it live now, and tell them the rebuild command for the rest.

## Patterns

- `scripts/infra/` is prepended to PATH for interactive shells, ahead of the Nix profile. A wrapper there that shares a name with a real binary (`kubectl`, `talosctl`, `aws-assume`) must resolve the real binary by skipping its own directory or it recurses; it must also defer to the real command when the caller sets the explicit config env var/flag (`KUBECONFIG`, `TALOSCONFIG`, `--kubeconfig`, `--talosconfig`). A `kubectl` wrapper that fetches its config from SSM must delegate when `KUBECONFIG` is already set because kubelogin's exec plugin invokes `kubectl oidc-login ...` from inside the wrapper's child process. Test a new wrapper with the script directory prepended to PATH.
- The user's dotfiles checkout may have local-only commits ahead of `origin/main`; never pull/rebase or copy files into their working tree behind their back. Check `git log --oneline origin/main..HEAD` first: when the only local commits are already merged upstream (squashed PR), base the new work on `origin/main` with `git switch -c <branch> origin/main` — a normal checkout, since the tree is clean and the old branch keeps its commits. Use a worktree only when the current checkout cannot be disturbed (the user dislikes worktrees for review).
- Hermes config is declarative here: `services.hermes-agent.settings` in `home/hermes.nix` (nested attrset -> yaml keys). The module sets `HERMES_MANAGED`, so the CLI refuses `hermes config set` / `/model --global`; never hand-edit `~/.hermes/config.yaml`. To verify a settings change without switching, build the activation package and read the generated yaml in the store path named next to `hermes-config-merge` in the activation script (`grep -n hermes-config` in `activate`); activation deep-merges it into `~/.hermes/config.yaml`, preserving runtime-written keys.
- Shared steering for agents: one canonical file per rule under `ai/steering/`. Kiro gets each file in `~/.kiro/steering/` via `linkEach`; Hermes appends the same files (Kiro frontmatter stripped) to `~/.hermes/SOUL.md` via `services.hermes-agent.hermesHomeFiles."SOUL.md"` in `home/hermes.nix`. Hermes has no always-on rules directory; SOUL.md is the only always-loaded user file, and skills are on-demand.
- Shared skills: `ai/skills/<name>/SKILL.md` or `ai/skills/<category>/<name>/SKILL.md`. `home/ai-skills.nix` discovers every directory holding a `SKILL.md`; `home/common.nix` links them flat into `~/.kiro/skills/<name>` and `home/hermes.nix` into `~/.hermes/skills/<rel>` (category kept). Both agents read the same folder: the frontmatter `name` must equal the folder name, the description stays under 1024 chars, and Hermes-only `metadata` is ignored by Kiro.
- Per-file links keep agent state dirs out of the repo: `linkEach` in `home/common.nix` reads the directory with `builtins.readDir` and symlinks only named files, so new files in `ai/steering/` or `ai/skills/` are picked up automatically.
- Platform split: `home/common.nix` (both), `home/linux.nix` + `home/hermes.nix` (<host> only), `home/darwin.nix` (Mac only). The Mac config does not receive the `hermes-agent` flake input, so Hermes config belongs in `home/hermes.nix`.
- Nix tracks every dependency: the package lists are the single source of truth (`home/common.nix` for both machines, `home/linux.nix`/`home/darwin.nix` per platform, `hosts/workstation/configuration.nix` for system-wide things). When a config/script/keybinding/formatter/linter starts or stops shelling out to a binary, update the matching list in the same change, with a short comment when it isn't obvious what uses it. Only what Nix can't install (Homebrew casks, TPM, rustup toolchains, kiro-cli) goes in README.md's Dependencies section.
- Some facts can't be shared across tools (tmux.conf, Lua, `.editorconfig` have no common variable/include mechanism): keep the hand-edited copies as few as possible and point at them with a comment (see the `[*.sh]` comment in `.editorconfig` pointing at the shfmt args in `nvim/.config/nvim/lua/plugins/formatting.lua`).
- Rose Pine (Main) variant throughout: Ghostty, tmux, nvim.
- Repo comment convention: point at sibling copies that must stay in sync (see the header comment in `ai/steering/*.md` and `.editorconfig`).
