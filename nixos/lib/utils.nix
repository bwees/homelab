{
  inputs,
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
      specialArgs = { inherit inputs pkgs-unstable; };
      modules = [
        disko.nixosModules.disko
        comin.nixosModules.comin
        ./common.nix
        configuration
      ];
    };
}
