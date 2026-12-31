{
  description = "Homelab NixOS";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "nixpkgs/nixos-unstable";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    comin = {
      url = "github:nlewo/comin/v0.14.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      nixpkgs,
      nixpkgs-unstable,
      disko,
      comin,
      ...
    }:
    let
      utils = import ./lib/utils.nix {
        inherit
          inputs
          nixpkgs
          nixpkgs-unstable
          disko
          comin
          ;
      };
    in
    {
      nixosConfigurations = builtins.mapAttrs (_: utils.mkHost) {
        grace = ./bare-metal/hail-mary/grace/configuration.nix;
        rocky = ./bare-metal/hail-mary/rocky/configuration.nix;
        astrophage = ./bare-metal/hail-mary/astrophage/configuration.nix;
        xenonite = ./bare-metal/hail-mary/xenonite/configuration.nix;
        stepien = ./bare-metal/stepien/configuration.nix;
        eridani = ./bare-metal/eridani/configuration.nix;
      };
    };
}
