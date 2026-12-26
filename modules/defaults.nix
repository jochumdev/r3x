{ den, lib, ... }:
{
  den.migrations.user-host-content.acknowledged = true;

  den.schema.host = {
    includes = [ den.batteries.mutual-provider ];
  };

  # Project user.classes content (homeManager) from host-scope aspect
  # includes into every user's home, the same way nixos content lands on
  # the host. Requires host aspect content to live in den.aspects.<name>
  # (see modules/hosts.nix). Lets templates and host aspects include user
  # packages directly.
  den.schema.user.includes = [ den.batteries.host-aspects ];

  den.schema.hm-host.includes = [
    {
      nixos = {
        home-manager.backupFileExtension = lib.mkDefault "backup";
        home-manager.overwriteBackup = lib.mkDefault true;
      };
    }
  ];

  den.default = {
    settings.region = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };

    settings.users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "r3j0" ];
      description = "List of users for this host.";
    };

    nixos = {
      system.stateVersion = lib.mkDefault "26.05";
    };
    darwin.system.stateVersion = lib.mkDefault 6;

    includes = [
      den.provides.define-user
      den.provides.hostname
      den.provides.inputs'
      den.provides.self'
    ];
  };
}
