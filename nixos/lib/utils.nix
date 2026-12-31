{
  inputs,
  nixpkgs,
  nixpkgs-unstable,
  disko,
  comin,
}:
let
  # VMs have no disks to partition, so they skip common.nix.
  vmSystem =
    extraModules: configuration:
    let
      system = "x86_64-linux";
      # claude-code is unfree.
      pkgs-unstable = import nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };
    in
    nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit inputs pkgs-unstable; };
      modules = extraModules ++ [
        ./vm.nix
        configuration
      ];
    };
in
{
  mkHost =
    configuration:
    let
      system = "x86_64-linux";
      pkgs-unstable = import nixpkgs-unstable { inherit system; };
    in
    nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit inputs pkgs-unstable; };
      modules = [
        disko.nixosModules.disko
        comin.nixosModules.comin
        ./common.nix
        configuration
      ];
    };

  mkVm = vmSystem [
    comin.nixosModules.comin
    ./comin.nix
    ./tailscale.nix
  ];

  # The base image has no comin: its config is unknown until cloud-init runs.
  mkVmBase = vmSystem [ ];
}
