{
  description = "olympus-lib: the builders, shared helpers and common modules every Waayway host gets";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware";

    # Server secrets from the 1Password vault Homelab, and the Lodestar agent signing
    # key on the Macs (modules/common/lodestar/, every host that opts into opnix).
    opnix = {
      url = "github:brizzbuzz/opnix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The Lodestar agent (modules/common/lodestar/agent.nix), on every host whose host
    # file sets `fleet.member = true`.
    lodestar = {
      url = "github:Waayway/lodestar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # LSPs for modules/common/shell/neovim.nix.
    nixvim.url = "github:Waayway/nvim-config/nixvim";
  };

  outputs =
    inputs:
    let
      inherit (inputs) nixpkgs;
      inherit (nixpkgs) lib;

      version = "26.05";

      # System builders (lib/) and helpers for modules (tools/), keyed by file name.
      builders = import ./lib { inherit lib; };
      tools = import ./tools { inherit lib; };

      nixosModules.common = ./modules/common.nix;

      builderArgs = {
        inherit nixpkgs version tools builders nixosModules;
      };

      # The two platforms real hosts run today (AGENTS.md's machine table).
      forAllSystems = lib.genAttrs [
        "x86_64-linux"
        "aarch64-darwin"
      ];
    in
    {
      lib = {
        mkSystem = builders.mkSystem builderArgs;
        inherit (builders) discoverHosts umport importCurDir mkUser;
        mkHome = builders.mkHome;
      };

      inherit tools;
      inherit nixosModules;

      # Small evaluation check of tools.fleetFrom (tests/fleet-from.nix): proves the
      # one helper the brief calls out by name ("tools.fleetFrom keeps working") still
      # behaves, without needing a full nixosSystem.
      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          fleet-from = import ./tests/fleet-from.nix { inherit pkgs lib tools; };
        }
      );
    };
}
