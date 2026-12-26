{
  ...
}:
{
  r3x.development.gcc = {
    homeManager =
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          gcc
        ];
      };
  };
}
