# r3x — reusable Den aspect framework for NixOS fleets

Reusable, project-agnostic NixOS framework built on [Den](https://github.com/denful/den) / [Dendritic](https://dendritic.oeiuwq.com) + flake-parts, with hardware-backed secret management via [Vaultix](https://github.com/milieuim/vaultix).

**r3x contains no project data** — no hosts, users, secrets, identities, or regions. Project repos (e.g. [r3x-home](https://github.com/jochumdev/r3x-home)) consume r3x as a flake input and import its published den namespace; all project-specific data and glue lives in the project repo.

r3x is a **standard flake**: inputs are declared in `flake.nix` and pinned by `flake.lock`.

## Consuming r3x from a project repo

1. **Add r3x as a flake input** (`github:…`, `git+https://…`, or a local `path:`). With the npins/with-inputs setup used by r3x-home, r3x's _declared_ inputs are resolved **from the consumer's own pins by name** — see [r3x-home/follows.nix](https://github.com/jochumdev/r3x-home/blob/main/follows.nix) for a dual-mode setup (live sibling checkout in impure `--file` mode, npins pin in pure flake mode). Plain flake consumers get r3x's `flake.lock` pins transitively as usual.
2. **Import the published namespace** in your den module:

   ```nix
   # modules/den.nix
   { inputs, den, ... }:
   {
     imports = [
       inputs.den.flakeModule
       (inputs.den.namespace "r3x" [ inputs.r3x ])   # reads the denful.r3x flake output
     ];
     config._module.args.__findFile = den.lib.__findFile;
   }
   ```

3. **Include aspects in your hosts**, e.g. `den.aspects.myhost.includes = [ r3x.everywhere r3x.templates.devcontainer ];`

## What's published (flake output `denful.r3x`)

- **Aspects**: `everywhere`, `base`, `roles`, `disks`, `graphical`, `services`, `containers`, `development`, `virtualization`, `vaultix`, `yubikey`, `nix-settings`, `nix-index`, `nix-registry`, `system-tools`, `cli-tools`, `browser`, `fish`, `games`, `mail`, `pbs-client`, `all-firmware`, `dark-theme`, `kvm-amd`, …
- **Host templates** (also under `denful.r3x`): `r3x.templates.{desktop, desktop-vm, devcontainer, garmcontainer, live}`
- **Library** (flake output `lib`): `hostsBySystem`, `hasRole`/`withoutRole` policy helpers, `mkVaultixTools` (see below). Helpers live in `lib`, not the namespace: den's namespace import strips `__functor` from imported values and re-normalizes attrsets into aspects, which breaks functor-valued helpers for consuming projects.

## Inputs

Inputs are declared in `flake.nix` (den, nixpkgs, flake-parts, import-tree, home-manager, vaultix, disko, helium, flake-utils, systems, nix-index-database, nixos-facter-modules, treefmt-nix) and pinned by `flake.lock`. Consumers using with-inputs resolve them **from their own pin set by name** — every declared input name must exist in the consumer's inputs (r3x-home's npins provides all of them).

`impermanence` is intentionally _not_ declared: oddlama/impermanence is not a flake, and `r3x.disks.impermanence` (which references `inputs.impermanence`) is unused by all current hosts. Projects wanting that aspect must provide the input themselves.

## Project glue contract

Published aspects deliberately avoid closing over the publisher's `self`. Projects must provide:

- **`settings.hostDir`** (path): the host's directory in the project tree (e.g. `region/hosts/<name>` in r3x-home). Used by `r3x.vaultix` (host pubkey), `r3x.services.garm` (secret `.age` files), and `r3x.templates.desktop` (`settings/facter.json`).
- **`settings.usersDir`** (path): the project's users directory holding per-user files (e.g. `modules/users` in r3x-home). Used by `r3x.yubikey` to locate `<user>/u2f_mappings` for `/etc/u2f_mappings`. Framework aspects must never reference project files by relative path — in the split layout those paths dangle inside the framework repo and silently drop files.
- **`settings.vaultixCache`** (string, optional): override for the vaultix cache path (r3x-home defaults to `./region/secrets/cache`, relative to the flake root).
- **`vaultix.settings.flake`**: set in _project glue_, where `inputs.self` is the project's own flake:

  ```nix
  vaultix.settings.flake = inputs.self // {
    outPath = inputs.self.outPath or ../.;
    vaultix = (inputs.self.vaultix or { }) // {
      cache = "./region/secrets/cache";
    };
  };
  ```

See [r3x-home/modules/hosts.nix](https://github.com/jochumdev/r3x-home/blob/main/modules/hosts.nix) for a complete reference implementation (single-region `region/` discovery, settings.json merging, user mapping, `settings.*` option declarations, live ISO host).

## Vaultix tooling (`lib.mkVaultixTools`)

The vaultix ops tools (manifest generator + `vaultix-edit`/`vaultix-renc` wrappers with YubiKey detection) ship in this repo at `packages/vaultix/` and are exposed as a parameterized library function so each project builds them against its own configurations and layout:

```nix
# project perSystem module (see r3x-home/modules/flake/packages.nix)
vaultixTools = inputs.r3x.lib.mkVaultixTools {
  inherit pkgs;
  nixosConfigurations = inputs.self.nixosConfigurations or { };
  regionDir = "region";   # region directory, relative to the flake root
  # vaultixPkg = inputs.vaultix.packages.${system}.default;  # optional override
};
# exposes: vaultixTools.{ manifest, edit, renc } and the symlinkJoin'd tools
```

The tools assume the region layout: `<regionDir>/identities/*.txt`, `<regionDir>/hosts/<host>/`, `<regionDir>/users/<user>/secrets/`, cache at `<regionDir>/secrets/cache/<host>/`. CLIs: `vaultix-edit <file> [--stdin] [--no-renc]` and `vaultix-renc [file]` (paths relative to the flake root, or bare names searched under the region dir).

## Repository layout

```
├── flake.nix/flake.lock   # Standard flake: declared inputs + locked pins
├── modules/
│   ├── den.nix            # Declares the published 'r3x' den namespace
│   ├── defaults.nix       # Base schema defaults and settings options
│   ├── schema.nix         # Den schema extensions (host.iso, user classes)
│   ├── lib.nix            # flake.lib output: hostsBySystem, mkVaultixTools
│   ├── selftest.nix       # Minimal 'live' self-test host (no project data)
│   ├── r3x/               # Framework aspects (published via denful.r3x)
│   ├── templates/         # Host templates (published as r3x.templates.*)
│   └── flake/             # Flake wiring: imports, dendritic, formatter, systems
├── packages/
│   ├── cosmic-ext-extra-sessions/
│   └── vaultix/           # vaultix tools (manifest, edit, renc)
├── .envrc                 # direnv (use nix) + treefmt project root
└── Justfile               # fmt only; project ops live in project repos
```

## Self-test

```
nix build .#nixosConfigurations.live.config.system.build.toplevel
```

builds the `live` ISO host (from `r3x.templates.live`) and proves the framework evaluates standalone, without any project repo.
