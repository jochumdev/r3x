{ inputs, ... }:
{
  # NOTE: vaultix.settings.flake (which points vaultix at the project's flake
  # root and per-region secret cache) is deliberately NOT set here: this aspect
  # is published via the r3x den namespace and would close over the publisher's
  # `self`. The project's host glue sets it instead (see r3x-home
  # modules/hosts.nix), where `inputs.self` is the project's own flake.
  r3x.vaultix = {
    os =
      {
        config,
        lib,
        ...
      }:
      let
        # Host directory inside the project tree (e.g. regions/<region>/hosts/<name>),
        # provided by the project's host glue via settings.hostDir. Used to locate
        # the host's public key without hardcoding a project layout in this aspect.
        hostDir = if config ? settings && config.settings ? hostDir then config.settings.hostDir else null;
        hostPubkeyPath =
          if hostDir != null then
            let
              p = hostDir + "/ssh_host_ed25519_key.pub";
            in
            if builtins.pathExists p then p else null
          else
            null;
      in
      {
        imports = [
          inputs.vaultix.nixosModules.default
        ];

        options.vaultix.enable = lib.mkEnableOption "vaultix secret management" // {
          default = true;
        };

        config = lib.mkMerge [
          (lib.mkIf config.vaultix.enable {
            services.userborn.enable = true;

            # Use the host's public key from its project directory if the file exists
            vaultix.settings.hostPubkey = lib.mkIf (hostPubkeyPath != null) (
              lib.mkDefault (lib.removeSuffix "\n" (builtins.readFile hostPubkeyPath))
            );

            vaultix.settings.hostKeys = lib.mkDefault [
              {
                path = "/persist/etc/ssh/ssh_host_ed25519_key";
                type = "ed25519";
              }
            ];

            systemd.services.vaultix-activate.after = [ "systemd-tmpfiles-setup.service" ];
          })
          (lib.mkIf (!config.vaultix.enable) {
            systemd.services.vaultix-activate.enable = false;
          })
        ];
      };
  };
}
