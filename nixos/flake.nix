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
    agents = {
      url = "github:bwees/skills-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # The agent instructions, skills and Claude settings come from here.
    environment = {
      url = "github:bwees/environment";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.agent-skills.follows = "agents";
    };
    # Renovate changes this URL but not flake.lock. lib/comin.nix lets comin deploy it anyway.
    t3code = {
      url = "https://github.com/pingdotgg/t3code/releases/download/v0.1.15/t3-0.1.15-linux-x64.tar.gz";
      flake = false;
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
