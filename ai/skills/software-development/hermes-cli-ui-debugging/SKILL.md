---
name: hermes-cli-ui-debugging
description: "Diagnose Hermes CLI composer bugs from installed source."
version: 1.0.0
author: Hermes Agent
license: MIT
metadata:
  hermes:
    tags: [hermes, cli, tui, prompt_toolkit, keybindings, debugging]
---

# Debugging Hermes CLI composer / keybinding issues

The bundled `hermes-agent` skill is the reference for using/configuring Hermes; this skill is the procedure for diagnosing why a key, prompt, or rendering behaviour in the classic CLI is wrong. It is read-only investigation — propose a fix, do not edit `~/.hermes` config or the dotfiles flake without approval.

## When to Use

Load this when a key, prompt, or rendering behaviour in the Hermes classic CLI misbehaves (arrow key dead, Tab/Ctrl shortcut swallowed, prompt ghost text wrong) and you need the cause from the installed code rather than guesses.

## Procedure

1. **Locate the installed source.** `hermes --version` prints `Install directory:`. The Python package tree is `<that dir>/lib/python*/site-packages` (or read the `hermes` wrapper's store path for Nix installs). Note the `upstream <rev>` line; it tells you which commit the bug report should be compared against.
2. **Find every binding for the key.** Hermes adds its own prompt_toolkit `KeyBindings` in `hermes_cli/cli_tui_mixin.py` (`_tui_build_key_bindings`, `_tui_bind_editor_and_stash`, `_tui_bind_overlay_navigation`) and `hermes_cli/cli_backtrack.py`. Then check prompt_toolkit's defaults in `prompt_toolkit/key_binding/bindings/{basic,emacs,auto_suggest,completion,vi}.py`.
   - prompt_toolkit chooses the **last** matching binding for a key; a Hermes binding registered after the defaults silently shadows `forward-char` / `self-insert`.
   - Four common right-arrow overrides exist: Hermes next-prompt suggestion accept, prompt_toolkit auto-suggest accept, emacs shift-selection cancel, vi bindings.
3. **Evaluate the filter against real production wiring.** A binding's `filter=Condition(lambda: ...)` can be true for the wrong reason. Smell: a helper (e.g. `prompt_suggestion.painted_suggestion(cli)`) reads state through `getattr(cli, "_input_area", None)` — if no production code assigns that attribute, the helper always sees an empty buffer, the filter matches unconditionally, then the handler re-reads `event.current_buffer`, sees the real state and returns `False` (no-op) — and the default action never runs. Symptom: one key is dead while its siblings (Left, Ctrl+F, Option+Left/Right) keep working, and only in sessions where some feature produced the hiding state (e.g. after a completed turn publishes a prompt suggestion).
   - Confirm by grepping both sides: `grep -rn "_input_area" <site-packages>` — assignments vs reads. Test harnesses often stub the attribute, masking the omission.
4. **Check whether a config flag gates the hiding feature.** Grep the config key across the tree: `grep -rn "<key>" <site-packages> --include=*.py`. A default in `hermes_cli/config_defaults.py` alone proves nothing — the feature is off only if some consumer actually reads it via `cfg_get(...)` (e.g. `agent/prompt_suggestion.py`). Workaround: `hermes config set <key> <val>` then relaunch Hermes — except on a home-manager-managed install, where it refuses ("this Hermes installation is managed by home-manager"); there the key goes in the dotfiles `services.hermes-agent.settings` block (see Nix specifics below).
5. **Check upstream before proposing code.** `web_search` for the symptom on `site:github.com/NousResearch/hermes-agent`; issues/PRs usually name the exact binding line. If the fix PR is still open (verify `main` raw source via `curl -sL https://raw.githubusercontent.com/NousResearch/hermes-agent/main/<path>`), prefer the config workaround; do not present an unmerged patch as a shipped fix.

## Nix / home-manager specifics

The binary is a Nix store path; Hermes self-update does not apply and the store tree is read-only. The version comes from the dotfiles `flake.nix` input pin (`hermes-agent`, and `hermes --version`'s `upstream <rev>` is the `flake.lock` node rev).

On a home-manager-managed install the config flag workaround is NOT `hermes config set` — the module sets `HERMES_MANAGED`, so Hermes refuses any config write. Add the key to `services.hermes-agent.settings` in `home/hermes.nix` (e.g. `display.prompt_suggestions = false;`), verify without switching by building the activation package with a path flake (`nix build --no-link --print-out-paths "path:$HOME/dotfiles#nixosConfigurations.<host>.config.home-manager.users.<user>.home.activationPackage"`), find the generated yaml next to `hermes-config-merge` in that generation's `activate` (`grep -n hermes-config`), and grep it for the key; then let the user run `nixos-rebuild switch` (sudo password). The module deep-merges the generated yaml into `~/.hermes/config.yaml` on activation, so runtime keys already written by Hermes (onboarding state, `_config_version`) survive.

A code fix (missing attribute assignment, etc.) needs a patched package/overlay in the dotfiles repo plus a rebuild — never edit the store tree, and never hand-edit `~/.hermes/config.yaml` even when the CLI refuses `config set`.

## Output

Report the root cause (file + binding + why the filter matches), the upstream status verified this session, and concrete workarounds ordered by cost (keys that still work, config flag, patched package). End with a proposal and wait for approval before mutating config, dotfiles, or the flake pin.
