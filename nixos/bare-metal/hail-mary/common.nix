{ config, lib, ... }:

let
  # grace runs clusterInit; the other nodes join through it
  initServerAddr = "https://192.168.50.110:6443";
in
{
  imports = [
    ../../lib/k3s.nix
    ../../lib/k3s-multinode.nix
    ../../lib/miroir.nix
    ../../lib/miroir-drbd.nix
    ../../lib/tailscale-pod-nat.nix
  ];

  networking.networkmanager.enable = true;
  # Grace and Rocky needed 105 seconds for DHCP after a power outage.
  systemd.services.NetworkManager-wait-online.environment.NM_ONLINE_TIMEOUT = "150";
  time.timeZone = "America/Chicago";

  services.k3s.tokenFile = "/etc/rancher/k3s/cluster-token";
  services.k3s.serverAddr = lib.mkIf (!config.services.k3s.clusterInit) initServerAddr;

  # comin switches all nodes within minutes of each other. Restarting k3s on more than
  # one etcd member at a time loses quorum, so k3s restarts are done by hand, one node
  # at a time, with `mise run nixos:restart-k3s`.
  systemd.services.k3s.restartIfChanged = false;
}
