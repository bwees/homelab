{
  nixpkgs,
  nixpkgs-unstable,
  disko,
  comin,
}:
{
  mkHost =
    configuration:
    let
      system = "x86_64-linux";
      pkgs-unstable = import nixpkgs-unstable { inherit system; };
    in
    nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit pkgs-unstable; };
      modules = [
        disko.nixosModules.disko
        comin.nixosModules.comin
        ./common.nix
        configuration
      ];
    };

  # VMs have no disks to partition, so they skip common.nix.
  mkVm =
    configuration:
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
      specialArgs = { inherit pkgs-unstable; };
      modules = [
        comin.nixosModules.comin
        ./comin.nix
        configuration
      ];
    };
}
