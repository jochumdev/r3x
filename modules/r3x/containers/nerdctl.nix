{ ... }:
{
  r3x.containers.nerdctl = {
    nixos =
      { pkgs, ... }:
      let
        # Upstream rootless launcher, pinned to the same nerdctl release as
        # pkgs.nerdctl. Declarative equivalent of
        # `containerd-rootless-setuptool.sh install`.
        containerd-rootless = pkgs.writeShellScriptBin "containerd-rootless.sh" ''
          exec ${pkgs.bash}/bin/bash ${
            pkgs.fetchurl {
              url = "https://raw.githubusercontent.com/containerd/nerdctl/v2.4.2/extras/rootless/containerd-rootless.sh";
              hash = "sha256-fsD+dl4T06DZP6PGzyoAqC6d5BxjT0+4x7Lo7b+MT3o=";
            }
          } "$@"
        '';
      in
      {
        virtualisation.containerd.enable = true;

        environment.systemPackages = with pkgs; [
          nerdctl
          cni-plugins
        ];

        # Rootless containerd user service for nerdctl, installed system-wide
        # (same mechanism as podman.socket). Creates /run/user/<uid>/containerd-rootless.
        systemd.user.services.containerd = {
          wantedBy = [ "default.target" ];
          description = "containerd (rootless)";
          path = [
            pkgs.containerd
            pkgs.runc
            pkgs.rootlesskit
            pkgs.slirp4netns
            containerd-rootless
          ];
          unitConfig = {
            ConditionUser = "!root";
            StartLimitBurst = 3;
            StartLimitInterval = "60s";
          };
          serviceConfig = {
            Type = "simple";
            ExecStart = "${containerd-rootless}/bin/containerd-rootless.sh";
            ExecReload = "${pkgs.procps}/bin/kill -s HUP $MAINPID";
            TimeoutSec = 0;
            RestartSec = 2;
            Restart = "always";
            LimitNOFILE = "infinity";
            LimitNPROC = "infinity";
            LimitCORE = "infinity";
            TasksMax = "infinity";
            Delegate = true;
            KillMode = "mixed";
          };
        };
      };
  };
}
