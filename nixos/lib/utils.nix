{
  nixpkgs,
  nixpkgs-unstable,
  disko,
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
        ./common.nix
        configuration
      ];
    };
}
