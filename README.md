# r3x — reusable Den aspect framework for NixOS fleets

Reusable, project-agnostic NixOS framework built on [Den](https://github.com/denful/den) / [Dendritic](https://dendritic.oeiuwq.com) + flake-parts, with hardware-backed secret management via [Vaultix](https://github.com/milieuim/vaultix).

**r3x contains no project data** — no hosts, users, secrets, identities, or regions. Project repos (e.g. [r3x-home](../r3x-home)) consume r3x as a flake input and import its published den namespace; all project-specific data and glue lives in the project repo.

## Consuming r3x from a project repo

1. **Add r3x as an input.** With the npins/with-inputs setup used here, pin it in `npins` and wire it in `follows.nix` (see [r3x-home/follows.nix](../r3x-home/follows.nix) for a dual-mode setup: live sibling checkout in impure `--file` mode, npins pin in pure flake mode).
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

- **Aspects**: `everywhere`, `base`, `roles`, `disks`, `graphical`, `services`, `containers`, `development`, `virtualization`, `vaultix`, `yubikey`, `nix-settings`, `nix-index`, `nix-registry`, `system-tools`, `cli-tools`, `browser`, `fish`, `games`, `mail`, `pbs-client`, `all-firmware`, `dark-theme`, `kvm-amd`, `hasRole`/`withoutRole` helpers, …
- **Host templates**: `r3x.templates.{desktop, desktop-vm, devcontainer, garmcontainer, live}`

## Required inputs

`den`, `flake-parts`, `nixpkgs`, `home-manager`, `vaultix`, `disko`, `helium`, `nix-index-database`, `nixos-facter-modules`, plus `flake-file`/`flake-aspects`/`import-tree`/`with-inputs` for the unflaked-inputs setup. `impermanence` is only needed if you include `r3x.disks.impermanence`. See [r3x-home/npins](../r3x-home/npins) for a working pin set.

> **Version coupling note**: aspects import input modules (e.g. `inputs.vaultix.nixosModules.default`) via file-level closure, i.e. with the pins of the flake that defined them. Keep input pins in sync between framework and project (r3x-home shares the same npins set); mismatched pins fail loudly at eval time.

## Project glue contract

Published aspects deliberately avoid closing over the publisher's `self`. Projects must provide:

- **`settings.hostDir`** (path): the host's directory in the project tree (e.g. `regions/<region>/hosts/<name>`). Used by `r3x.vaultix` (host pubkey), `r3x.services.garm` (secret `.age` files), and `r3x.templates.desktop` (`settings/facter.json`).
- **`settings.vaultixCache`** (string, optional): override for the per-region vaultix cache path (default `./regions/<region>/secrets/cache`, relative to the flake root).
- **`vaultix.settings.flake`**: set in *project glue*, where `inputs.self` is the project's own flake:

  ```nix
  vaultix.settings.flake = inputs.self // {
    outPath = inputs.self.outPath or ../.;
    vaultix = (inputs.self.vaultix or { }) // {
      cache = "./regions/${region}/secrets/cache";
    };
  };
  ```

See [r3x-home/modules/hosts.nix](../r3x-home/modules/hosts.nix) for a complete reference implementation (regions/ discovery, settings.json merging, user mapping, `settings.*` option declarations, live ISO host).

## Repository layout

```
├── modules/
│   ├── den.nix            # Declares the published 'r3x' den namespace
│   ├── defaults.nix       # Base schema defaults and settings options
│   ├── schema.nix         # Den schema extensions (host.iso, user classes)
│   ├── selftest.nix       # Minimal 'live' self-test host (no project data)
│   ├── r3x/               # Framework aspects (published via denful.r3x)
│   ├── templates/         # Host templates (published as r3x.templates.*)
│   └── flake/             # Flake wiring: formatter, systems, packages, devShell, nixConfig
├── packages/              # Framework packages (cosmic-ext-extra-sessions)
├── default.nix/flake.nix/follows.nix/npins/   # Unflaked-inputs scaffolding
└── Justfile               # fmt only; project ops live in project repos
```

## Self-test

```
nix build .#nixosConfigurations.live.config.system.build.toplevel
```

builds the `live` ISO host (built from `r3x.templates.live`) and proves the framework evaluates standalone, without any project repo.
