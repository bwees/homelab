{ config, pkgs, ... }:

let
  # cloud-init writes the flake reference of the VM's real config here.
  flakeRefFile = "/var/lib/vm-flake";
in
{
  system.stateVersion = "26.11";

  # Install the real config, then boot into it. A switch would stop this service while
  # it runs, because the real config does not have it.
  systemd.services.vm-bootstrap = {
    description = "Install the VM's flake config and reboot into it";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "cloud-config.service"
    ];
    unitConfig.ConditionPathExists = flakeRefFile;
    path = [
      config.nix.package
      config.system.build.nixos-rebuild
      pkgs.git
    ];
    serviceConfig = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = 30;
    };
    script = ''
      nixos-rebuild boot --flake "$(cat ${flakeRefFile})"
      systemctl reboot
    '';
  };
}
