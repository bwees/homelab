{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../common.nix
    ../../../lib/iot-vlan.nix
    ../../../lib/amd-gpu.nix
    ../../../lib/lan-bridge.nix
  ];

  system.stateVersion = "25.05";

  networking.hostName = "xenonite";

  homelab.disk = {
    device = "/dev/nvme0n1";
    layout = "lvm";
  };

  homelab.iotVlan.parent = "enp6s0";
  homelab.lanBridge = {
    parent = "enp6s0";
    macAddress = "F0:B2:B9:23:F9:DB";
  };

  # Keep simpledrm from holding the display before amdgpu loads
  boot.kernelParams = [ "initcall_blacklist=simpledrm_platform_driver_init" ];
}
