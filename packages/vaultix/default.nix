{
  lib,
  pkgs,
  symlinkJoin,
  nixosConfigurations ? { },
  vaultixPkg,
  regionDir,
}:
let
  vaultixBin = lib.getExe vaultixPkg;
  manifest = pkgs.callPackage ./manifest.nix {
    inherit vaultixBin nixosConfigurations regionDir;
  };
  edit = pkgs.callPackage ./edit.nix {
    inherit vaultixBin;
    vaultixManifest = manifest;
  };
  renc = pkgs.callPackage ./renc.nix {
    inherit vaultixBin;
    vaultixManifest = manifest;
  };
in
symlinkJoin {
  name = "vaultix-tools";
  paths = [
    edit
    renc
  ];
  passthru = {
    inherit manifest edit renc;
  };
}
