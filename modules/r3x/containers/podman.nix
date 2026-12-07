{ ... }:
{
  r3x.containers.podman = {
    nixos =
      { pkgs, ... }:
      {
        virtualisation.podman = {
          enable = true;
          defaultNetwork.settings.dns_enabled = true;
        };

        environment.systemPackages = with pkgs; [
          docker-compose
        ];
      };
  };
}
