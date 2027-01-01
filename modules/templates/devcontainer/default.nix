{
  lib,
  r3x,
  ...
}:
{
  r3x.templates.devcontainer = {
    includes = [
      r3x.roles.devshell
      r3x.base.lxc-container
      r3x.containers.docker
      r3x.containers.podman
      r3x.nix-settings
      r3x.vaultix
      r3x.services.openssh
      r3x.system-tools
      r3x.development.python
      r3x.development.nodejs
    ];

    nixos =
      { ... }:
      {
        users.users.root.hashedPassword = "!";
        users.users.root.initialHashedPassword = lib.mkForce null;
        security.pam.services.login.allowNullPassword = lib.mkForce false;
      };
  };
}
