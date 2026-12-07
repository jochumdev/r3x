{ ... }:
{
  flake-file.inputs.helium.url = "github:vikingnope/helium-browser-nix-flake";

  r3x.browser = {
    provides.to-hosts.nixos =
      { pkgs, ... }:
      {
        environment.systemPackages = with pkgs; [
          (chromium.override { enableWideVine = true; })
        ];
      };

    homeManager =
      { inputs', ... }:
      {
        home.packages = [
          inputs'.helium.packages.default
        ];

        home.sessionVariables = {
          BROWSER = "helium";
          DEFAULT_BROWSER = "helium";
        };

        xdg.mimeApps = {
          enable = true;
          defaultApplications = {
            "text/html" = "helium.desktop";
            "x-scheme-handler/http" = "helium.desktop";
            "x-scheme-handler/https" = "helium.desktop";
            "x-scheme-handler/about" = "helium.desktop";
            "x-scheme-handler/unknown" = "helium.desktop";
          };
        };
      };
  };
}
