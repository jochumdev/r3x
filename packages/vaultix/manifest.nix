{
  lib,
  pkgs,
  nixosConfigurations ? { },
  vaultixBin,
  regionDir,
}:
let
  configs = lib.filterAttrs (
    _: c: (c.config ? vaultix) && !(c.config._module.args.host.iso or false) && !(c.config ? isoImage)
  ) nixosConfigurations;

  mkProfile =
    c:
    pkgs.writeTextFile {
      name = "vaultix-material-${c.config.networking.hostName}";
      text = builtins.toJSON {
        inherit (c.config.vaultix)
          beforeUserborn
          placeholder
          secrets
          settings
          templates
          ;
      };
    };
in
pkgs.writeTextFile {
  name = "vaultix-manifest.json";
  text = builtins.toJSON {
    inherit vaultixBin regionDir;
    identitiesDir = "${regionDir}/identities";
    cacheDir = "${regionDir}/secrets/cache";
    hosts = map (c: {
      hostName = c.config.networking.hostName;
      profile = "${mkProfile c}";
      secretFiles = lib.mapAttrsToList (
        _: s:
        let
          base = baseNameOf (toString s.file);
        in
        if builtins.stringLength base > 33 && builtins.substring 32 1 base == "-" then
          builtins.substring 33 (-1) base
        else
          base
      ) (c.config.vaultix.secrets or { });
    }) (builtins.attrValues configs);
  };
}
