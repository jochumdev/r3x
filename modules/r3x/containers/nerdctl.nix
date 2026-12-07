{ ... }:
{
  r3x.containers.nerdctl = {
    nixos =
      { pkgs, ... }:
      {
        virtualisation.containerd.enable = true;

        environment.systemPackages = with pkgs; [
          nerdctl
          cni-plugins
        ];
      };
  };
}
