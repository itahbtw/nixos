# AGENTS.md

Guidance for coding agents working in this repository.

## Layout

- `flake.nix`: flake-parts entry point; `modules/` is imported recursively.
- `modules/features/`: one self-registering NixOS/HM module per feature.
- `modules/hosts/nixos/`: host composition and hardware.
- `modules/infrastructure/`: flake plumbing, HM base, checks.
- `modules/<app>/`: raw config files copied into writable XDG paths.
- `lib/mkWritableConfig.nix`: shared helper for writable activation copies.
- `scripts/`: helper scripts (shellcheck-clean).
- `ruff.toml`: Python lint/format policy for any future scripts.

## Validation

Run these before reporting a change:

```bash
nix fmt
nix flake check --no-build
nixos-rebuild dry-build --flake ~/Nixos#nixos
```

- `nix flake check --no-build` runs `statix`, `deadnix`, `nixfmt`, `shellcheck`,
  and `umbriel config validate`, and evaluates every NixOS toplevel without
  building it.
- `nixos-rebuild dry-build` builds the system without switching.
- `nix develop` provides the same tools for manual use, plus `ruff` for any
  future Python scripts.
- `unknown flake output 'modules'` and `'homeManagerModules'` are benign.

## Build / switch

- Dry build: `nrs -n` (alias for `nh os switch ~/Nixos -n`) or
  `nixos-rebuild dry-build --flake ~/Nixos#nixos`.
- Switch: `nrs`; boot-only: `nrb`; temporary test: `nrt`; rollback: `nrr`.
- Do not switch or commit unless the user explicitly asks.

## Maintenance is manual

Automatic upgrades, `nix.gc`, and the periodic `nix.optimise` service are
intentionally disabled. `nix.settings.auto-optimise-store = true`
(`modules/features/nix.nix`) still deduplicates files as they enter the store.
Run when needed:

```bash
nfu                          # cd ~/Nixos && nix flake update
nrs                          # rebuild with the updated lock
sudo nix-collect-garbage -d  # remove old generations
sudo nix-store --optimise    # deduplicate store
ngc                          # nh clean all --optimise
```

## Secrets

Machine secrets are sops-nix + age encrypted and committed under `secrets/`,
decrypted to `/run/secrets/` at activation:

- `mariadb-website-password` → `/run/secrets/mariadb-website-password`

The age key is `/var/lib/sops-nix/key.txt`. Back it up — without it `secrets/`
is unrecoverable. `modules/features/secrets.nix` skips sops entirely when no
encrypted file exists, so a fresh clone still evaluates.

Edit a secret with:

```bash
sudo SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt \
  sops --input-type binary secrets/<file>
```

## Writable configs

`btop`, `kitty`, `umbriel`, `fastfetch`, and `starship` are activation copies,
not store symlinks. Writes are atomic (temp file + `mv`). Runtime edits to
those files are overwritten on the next `home-manager` activation.

## Rules

- Keep `nixpkgs-unstable` and `linuxPackages_latest`; do not downgrade them.
- LibreOffice runs the stock package on the pinned nixpkgs; the SDPR override
  for tdf#168910 was dropped once 26.8.2 shipped. Restore it only if downgrading
  below that version.
- Commit `flake.lock` after a successful `nfu` + `nrs` so input updates are pinned.
- Follow existing formatting; `nixfmt` is authoritative.
- Prefer native module options; use `xdg.configFile` symlinks for static configs
  and `lib/mkWritableConfig.nix` only for runtime-mutable ones.
- For a feature that should be opt-in, copy `modules/features/ocr.nix`: declare
  `<namespace>.<name>.enable` with `default = true` and guard its body with
  `lib.mkIf config.<namespace>.<name>.enable`. Hosts can disable it in a
  `hostFact-*` module without changing shared module lists.
