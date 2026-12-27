{
  description = "r3x — reusable den aspect framework for NixOS fleets";

  # Input revisions mirror the project pin set (see r3x-home/npins) so
  # standalone framework dev and consumed evals stay aligned; flake.lock
  # records the exact revs and narHashes. Inputs are declared (not followed)
  # so that consumers resolve them from their own pin set by name.
  inputs = {
    den.url = "github:denful/den/614dec5e4a8633adbc248d909e771a4c097b2380";

    nixpkgs.url = "github:nixos/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18";

    flake-parts = {
      url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    import-tree.url = "github:vic/import-tree/eb1b52eaecc57f7c136d07ae8a93e724dfecac46";

    home-manager = {
      url = "github:nix-community/home-manager/b6cc56a63aff4bbf35f9b147820d3ff55a4acdce";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    vaultix = {
      url = "github:milieuim/vaultix/d502151ecd94370efe70190d888b8c593a3c833b";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      # only used by vaultix's own dev tooling, never evaluated here.
      # (SHA archives 404 for git-hooks.nix, so the branch ref is used; it
      # currently points at the same rev as the project pin set.)
      inputs.crane.url = "github:ipetkov/crane/v0.24.0";
      inputs.pre-commit-hooks.url = "github:cachix/git-hooks.nix/master";
    };

    disko = {
      url = "github:nix-community/disko/v1.13.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    helium = {
      url = "github:vikingnope/helium-browser-nix-flake/4166bc4dcc5468aace6e279b5b90fe3765e204d0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.utils.follows = "flake-utils";
    };

    flake-utils = {
      url = "github:numtide/flake-utils/cd489559845d81f673a12885576016c65cbe9363";
      inputs.systems.follows = "systems";
    };

    systems.url = "github:nix-systems/default/d36eeed142f88b5a636f2e3856a53c61654cf29b";

    nix-index-database = {
      url = "github:nix-community/nix-index-database/4894db370ace3c3b695b176365a012301beff053";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-facter-modules.url = "github:numtide/nixos-facter-modules/139dcef4dfc97009629c445806f197883351ab4a";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix/a6b1779a5e91ce6f4533c1dba3317c5f2d71510a";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # NOTE: r3x.disks.impermanence references inputs.impermanence, but
    # oddlama/impermanence is not a flake, so it is intentionally not
    # declared here. Projects using that aspect must provide the input
    # themselves (it is unused by all current hosts).
  };

  outputs =
    { ... }@inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
