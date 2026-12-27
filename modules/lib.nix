{
  den,
  inputs,
  r3x,
  ...
}:
let
  resolveRole = role: if builtins.isString role then r3x.roles.${role} else role;
in
{
  # Single definition site for the flake's `lib` output (flake-parts treats
  # undeclared top-level outputs as unique, so all lib functions live here).
  # Plain functions survive consumption intact; namespace entries do not
  # (den's namespace import re-normalizes attrset values into aspects).
  flake.lib = {
    hostsBySystem = system: builtins.attrNames den.hosts.${system};

    # Policy helpers: include payload only when the host has the given role
    # aspect. Usage in den aspect files (which have `inputs` bound):
    #   (inputs.r3x.lib.hasRole r3x.roles.desktop users.alice.desktop)
    # Object role refs are preferred; string roles resolve against this
    # flake's own namespace.
    hasRole =
      role: payload: den.lib.policy.when ({ host, ... }: host.hasAspect (resolveRole role)) payload;

    withoutRole =
      role: payload: den.lib.policy.when ({ host, ... }: !host.hasAspect (resolveRole role)) payload;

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
