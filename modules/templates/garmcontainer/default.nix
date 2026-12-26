{
  lib,
  r3x,
  ...
}:
{
  r3x.templates.garmcontainer = {
    includes = [
      r3x.roles.devshell
      r3x.base.lxc-container
      r3x.nix-settings
      r3x.vaultix
      r3x.services.garm
      r3x.services.openssh
      r3x.system-tools
    ];

    nixos =
      { ... }:
      {
        users.users.root.hashedPassword = "!";
        users.users.root.initialHashedPassword = lib.mkForce null;
        security.pam.services.login.allowNullPassword = lib.mkForce false;

        # The garm module passes its config secrets through systemd credentials
        # (LoadCredential=), which only works when /run has shared mount
        # propagation. Inside an Incus container /run is private by default,
        # which leaves $CREDENTIALS_DIRECTORY unset and makes the module's
        # pre-start script fail.
        boot.specialFileSystems."/run".options = [ "rshared" ];
      };
  };
}
