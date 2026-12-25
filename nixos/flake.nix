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
    opnix = {
      url = "github:brizzbuzz/opnix/v0.12.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The agent instructions, skills and Claude settings come from here.
    # Renovate can only update an input that has a commit in its URL.
    environment = {
      url = "github:bwees/environment/38d0627f85f08467c1c944817221abf76d949c66";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  outputs =
    inputs@{
      self,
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
      }
      // builtins.mapAttrs (_: utils.mkVm) {
        t3 = ./vms/t3/configuration.nix;
      }
      // {
        vm-base = utils.mkVmBase ./vms/base/configuration.nix;
      };

      packages.x86_64-linux.vm-base-image = nixpkgs.legacyPackages.x86_64-linux.callPackage ./vms/base/image.nix {
        diskImage = self.nixosConfigurations.vm-base.config.system.build.image;
      };
    };
}
