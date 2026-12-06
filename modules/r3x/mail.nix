{ ... }:
{
  r3x.mail = {
    homeManager =
      { pkgs, ... }:
      {
        home.packages = [ pkgs.thunderbird ];
      };
  };
}
