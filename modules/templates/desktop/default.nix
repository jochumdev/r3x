{
  inputs,
  lib,
  r3x,
  ...
}:
{
  flake-file.inputs.nixos-facter-modules.url = "github:numtide/nixos-facter-modules";

  r3x.templates.desktop = {
    includes = [
      r3x.roles.desktop
      r3x.base.baremetal
      # r3x.disks.impermanence
      r3x.disks.btrfs
      r3x.nix-settings
      r3x.vaultix
      r3x.services.pipewire
      r3x.services.openssh
      r3x.services.cosmic-greeter
      r3x.graphical.niri-cosmic
      r3x.all-firmware
      r3x.yubikey
      r3x.pbs-client
      r3x.system-tools
      r3x.containers.podman
      r3x.services.incus
    ];

    nixos =
      {
        config,
        pkgs,
        ...
      }:
      let
        # Host directory inside the project tree (e.g. regions/<region>/hosts/<name>),
        # provided by the project's host glue via settings.hostDir.
        hostDir = if config ? settings && config.settings ? hostDir then config.settings.hostDir else null;
        facterPath =
          if hostDir != null then
            let
              p = hostDir + "/settings/facter.json";
            in
            if builtins.pathExists p then p else null
          else
            null;
      in
      {
        imports = [
          inputs.nixos-facter-modules.nixosModules.facter
        ];

        facter.reportPath = lib.mkIf (facterPath != null) facterPath;

        users.users.root.hashedPassword = "!";
        users.users.root.initialHashedPassword = lib.mkForce null;
        security.pam.services.login.allowNullPassword = lib.mkForce false;

        powerManagement.cpuFreqGovernor = "performance";

        boot.kernelModules = [ "kvm-amd" ];

        fonts.packages = with pkgs; [
          udev-gothic-nf
        ];
      };
  };
}
