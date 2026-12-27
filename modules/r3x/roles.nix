{ ... }:
{
  # Role marker aspects. The hasRole/withoutRole policy helpers live in
  # flake.lib (modules/lib.nix) instead of this namespace: den's namespace
  # import strips __functor from imported values, which would break
  # functor-valued helpers for consuming projects.
  r3x.roles.desktop = { };
  r3x.roles.shell = { };
  r3x.roles.devshell = { };
}
