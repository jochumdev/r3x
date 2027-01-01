{
  ...
}:
{
  r3x.development.nodejs = {
    homeManager =
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          nodejs
        ];
      };
  };
}
