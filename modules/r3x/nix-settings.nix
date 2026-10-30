{ inputs, ... }:
{
  r3x.nix-settings = {
    os =
      { pkgs, config, ... }:
      {
        nix = {
          channel.enable = false;
          nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
          optimise.automatic = true;
          settings = {
            experimental-features = [
              "nix-command"
              "flakes"
            ];
            trusted-users = [
              "root"
              "@wheel"
            ];
          };
          gc = pkgs.lib.optionalAttrs config.nix.enable {
            automatic = true;
            options = "--delete-older-than 7d";
          };
        };
      };
  };
}
