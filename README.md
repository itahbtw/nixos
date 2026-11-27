# itah's NixOS configuration

Dendritic NixOS + Home Manager configuration for the `nixos` host.

## Layout

```text
flake.nix                    flake-parts entry point
flake.lock                   pinned inputs
ruff.toml                    Python lint/format policy
lib/mkWritableConfig.nix     shared helper for writable activation copies
modules/
├── features/                self-registering features
├── hosts/nixos/             host bundle + machine facts
├── infrastructure/          flake plumbing, Home Manager base, checks
├── btop/                    raw app config files
├── fastfetch/
├── gtk/
├── kitty/
├── mariadb/                 init.sql bootstrap (no secrets)
├── noctalia/                starship palette template + hook
└── umbriel/
scripts/                     helper scripts (linting)
.githooks/pre-commit         format/lint staged Nix, shell, Python
```

## How features work

Only flake-parts modules live under `modules/`. `import-tree` imports every
`.nix` file there, except paths containing `/_` and `modules/lib/` (reserved for
private helper libraries). A feature registers itself instead of being added to
a central list.

NixOS feature:

```nix
_: {
  flake.modules.nixos.foo = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.foo ];
  };
}
```

Home Manager feature:

```nix
_: {
  flake.modules.homeManager.foo = { pkgs, ... }: {
    home.packages = [ pkgs.foo ];
  };
}
```

Hosts are bundles as well:

```nix
# modules/hosts/nixos/default.nix
{ config, ... }: {
  flake.modules.nixos.host-nixos = {
    imports = [ config.flake.modules.nixos.hostFact-nixos-hardware /* ... */ ];
  };
}
```

`modules/infrastructure/nixos.nix` turns every `flake.modules.nixos.host-<name>`
bundle into `nixosConfigurations.<name>` and composes all non-host modules into
it automatically. Machine facts (disks, hostname, timezone, user) are registered
as `hostFact-<name>-*` and only pulled in by that host's bundle, so adding
`modules/hosts/<name>/default.nix` is enough to support a second host.

Host-agnostic features are exported as `flake.nixosModules` /
`flake.homeManagerModules` (host facts excluded). Attribute keys sort
alphabetically; never rely on file order for precedence — use `imports` or
`lib.mkBefore`/`mkAfter`.

Common features are enabled on every host. A feature that should be optional
declares an `enable` option and guards its body with `lib.mkIf` — see
`modules/features/ocr.nix` (`programs.ocr.enable`, default `true`). A host can
set it to `false` in one of its `hostFact-*` modules. Keep the default `true`
for features already enabled on this machine so existing hosts do not change.

Raw config files belong in `modules/<app>/` and are referenced from the
matching feature module. Private helper code goes in root `lib/` or under any
`_`-prefixed path, which `import-tree` ignores.

### Choosing a config mechanism

Prefer the native NixOS/Home Manager module option when one exists (for example
`programs.noctalia.settings` or `programs.yazi`). For static configs with no
native option, use a read-only `xdg.configFile` symlink (GTK, zathura). Only when
an app rewrites its own config at runtime use a writable activation copy via
`lib/mkWritableConfig.nix` (btop, kitty, umbriel); `fastfetch` is a special case
that merges theme colors into its JSONC during activation. Writable copies stay
in `modules/<app>/` and are overwritten on every activation.

## Common commands

| Command | Purpose |
| --- | --- |
| `nrs` | `nh os switch ~/Nixos` |
| `nrb` | `nh os boot ~/Nixos` |
| `nrt` | `nh os test ~/Nixos` |
| `nru` | `nh os switch ~/Nixos --update` |
| `nrr` | `nh os rollback` |
| `nfu` | `cd ~/Nixos && nix flake update` |
| `nrd` | dry-build with `nh os switch ~/Nixos -n` |
| `ndiff` | diff current system against `./result` |
| `ngc` | `nh clean all --optimise` |

The aliases come from `modules/features/shell.nix` and work in both bash and
fish.

## Validation

```bash
nix fmt
nix flake check --no-build
nixos-rebuild dry-build --flake ~/Nixos#nixos
```

`nix flake check --no-build` runs `statix`, `deadnix`, `nixfmt`, `shellcheck`
(for `scripts/*.sh` and `modules/noctalia/*.sh`), and `umbriel config validate`,
and evaluates every NixOS toplevel without building it. `nixos-rebuild
dry-build` builds the system without switching. `nix develop` provides the same
tools for manual use, plus `ruff` for any future Python scripts. The `unknown
flake output 'modules'` and `'homeManagerModules'` warnings are benign
(dendritic/export outputs).

## Updates and maintenance

Automatic upgrades, garbage collection, and the periodic `nix.optimise` service
are disabled (no auto-upgrade module, no `nix.gc`, no `nix.optimise`). Files are
still deduplicated as they enter the store via
`nix.settings.auto-optimise-store = true` in `modules/features/nix.nix`; set it
to `false` there if you want optimisation to be fully manual. This host tracks
`nixpkgs-unstable` and `linuxPackages_latest`, so updates are manual:

```bash
nfu                          # cd ~/Nixos && nix flake update
nrs                          # rebuild/switch with the updated lock
sudo nix-collect-garbage -d  # remove old generations
sudo nix-store --optimise    # deduplicate the store
ngc                          # nh clean all --optimise
```

Review `ndiff` after a rebuild and use `nrr` to roll back if needed. Commit
`flake.lock` after a successful `nfu` + `nrs` so input updates are pinned. Keep
`nixpkgs-unstable` and `linuxPackages_latest`; do not downgrade them.

## Credentials

This repository is public and contains **no credentials or encrypted secret
files**. Do not commit passwords, tokens, keys, or sops-encrypted blobs here.

- The website database password lives in the root-only file
  `/root/mariadb-website-password`; `services.websiteDbPasswordFile` in
  `modules/features/mariadb.nix` points the password service at it.
- `modules/features/keyring.nix` enables GNOME Keyring as the desktop Secret
  Service provider; it stores no credentials in the repo.

Any credential that was ever published must be rotated — removing it from git
history does not invalidate it.

## Git hooks

`.githooks/pre-commit` formats and lints staged Nix, shell, and Python files.
Enable it once per clone:

```bash
git config core.hooksPath .githooks
```

## Notes

- `features/nvim.nix` bootstraps LazyVim via home-manager. It is
  intentionally mutable so you can edit the Neovim config normally.
- `kitty`, `btop`, `fastfetch`, and `umbriel` use activation copies so their
  configs stay writable. Writes are atomic (temp file + `mv`), and runtime
  edits are overwritten on the next activation. Noctalia also writes theme
  files at runtime.
- `starship.toml` is a writable activation copy too: `modules/features/shell.nix`
  replaces Home Manager's symlink after `linkGeneration` so the Noctalia palette
  hook can inject colors.
- Host bundles (`host-<name>`) import that machine's `hostFact-<name>-*` modules,
  while all other modules are composed into every host. If a host should not
  have a common feature, give that feature an explicit `enable` option instead
  of maintaining a separate module list. Common features that reference
  `users.users.itah` assume that user exists on every host.

## For coding agents

This file is the single source of project documentation; there is no separate
`AGENTS.md`. Run the validation commands above before reporting a change, and
keep `nixfmt` authoritative for formatting.

- Never commit credentials, keys, tokens, or encrypted secret blobs to this
  public repository.
- Do not switch (`nrs`), commit, or push unless the user explicitly asks.
  `nrd` builds without switching and is safe to run at any time.
- New files must be `git add`ed before rebuilding — flakes only see tracked
  files.
- Attribute keys sort alphabetically; never encode precedence in file order.
  Use explicit `imports` or `lib.mkBefore`/`lib.mkAfter`.
- Prefer native module options; use `xdg.configFile` symlinks for static configs
  and `lib/mkWritableConfig.nix` only for runtime-mutable ones.
- For an opt-in feature, copy `modules/features/ocr.nix`: declare an `enable`
  option defaulting to `true` and guard the body with `lib.mkIf`.
