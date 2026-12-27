{ den, inputs, ... }:
{
  # Single definition site for the flake's `lib` output (flake-parts treats
  # undeclared top-level outputs as unique, so all lib functions live here).
  flake.lib = {
    hostsBySystem = system: builtins.attrNames den.hosts.${system};

    # Vaultix ops tooling (manifest + edit/renc wrappers) as a parameterized
    # library function, so each project builds the tools against its own
    # nixosConfigurations and region layout.
    #
    # The tools assume the project's region directory layout (relative to the
    # flake root): <regionDir>/identities/*.txt, <regionDir>/hosts/<host>/,
    # <regionDir>/users/<user>/secrets/, and the re-encrypted cache at
    # <regionDir>/secrets/cache/<host>/.
    #
    # Usage in a project's perSystem module:
    #   vaultixTools = inputs.r3x.lib.mkVaultixTools {
    #     inherit pkgs;
    #     nixosConfigurations = inputs.self.nixosConfigurations or { };
    #     regionDir = "region";
    #   };
    mkVaultixTools =
      {
        pkgs,
        nixosConfigurations ? { },
        regionDir,
        vaultixPkg ? inputs.vaultix.packages.${pkgs.stdenvNoCC.targetPlatform.system}.default,
      }:
      pkgs.callPackage ../packages/vaultix {
        inherit nixosConfigurations regionDir vaultixPkg;
      };
  };
}
