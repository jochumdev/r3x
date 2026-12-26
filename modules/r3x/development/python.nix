{
  ...
}:
{
  r3x.development.python = {
    homeManager =
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          # Python package & project manager (installs its own CPython)
          uv
        ];
      };
  };
}
