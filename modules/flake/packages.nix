{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages = {
        cosmic-ext-extra-sessions = pkgs.callPackage ../../packages/cosmic-ext-extra-sessions { };
      };
    };
}
