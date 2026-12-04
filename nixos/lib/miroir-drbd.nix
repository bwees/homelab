{ config, ... }:

{
  boot.extraModulePackages = [ config.boot.kernelPackages.drbd ];
  boot.kernelModules = [
    "drbd"
    "drbd_transport_tcp"
  ];
  boot.extraModprobeConfig = ''
    options drbd usermode_helper=disabled
  '';

  networking.firewall.allowedTCPPortRanges = [
    {
      from = 7000;
      to = 7999;
    }
  ];
}
