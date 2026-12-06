{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/virtualisation/kubevirt.nix")
    ./base-packages.nix
    ./bwees.nix
    ./garbage-collect.nix
  ];
}
