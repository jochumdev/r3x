{ inputs, ... }:
{
  r3x.nix-index.homeManager = {
    imports = [
      inputs.nix-index-database.homeModules.nix-index
    ];
    programs.nix-index.enable = true;
    programs.nix-index.enableFishIntegration = true;
    programs.nix-index-database.comma.enable = true;
  };
}
