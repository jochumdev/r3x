{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      system = pkgs.stdenvNoCC.targetPlatform.system;
    in
    {
      devShells.default = pkgs.mkShell {
        packages = [
          inputs.self.formatter.${system}
          pkgs.npins
          pkgs.git
          pkgs.jujutsu
        ];
      };
    };
}
