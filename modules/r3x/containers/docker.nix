{ ... }:
{
  r3x.containers.docker = {
    nixos =
      { pkgs, ... }:
      {
        virtualisation.docker.enable = true;

        environment.systemPackages = with pkgs; [
          docker-compose
          docker-buildx
        ];
      };
  };
}
