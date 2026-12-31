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
    agent-secrets = {
      url = "github:bwees/agent-secrets/b79f8da64dcff785963b1314da1da9185cbf9449";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    progress-mcp = {
      url = "github:bwees/progress-mcp/052ac96c395fa633651b8a3a158bbdcd533320cb";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The agent instructions, skills and Claude settings come from here.
    # Renovate can only update an input that has a commit in its URL.
    environment = {
      url = "github:bwees/environment/a8dc00761668fe3e399b17f17deb829c022e8043";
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
      lib = { inherit (utils) mkVm; };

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
