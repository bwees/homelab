{ config, lib, ... }:

let
  cfg = config.homelab.lanBridge;
in
{
  options.homelab.lanBridge = {
    parent = lib.mkOption {
      type = lib.types.str;
      description = "NIC that joins the br0 bridge.";
    };
    macAddress = lib.mkOption {
      type = lib.types.str;
      description = "MAC of the parent NIC. br0 uses it, so the DHCP reservation for the node stays.";
    };
  };

  # KubeVirt VMs attach to br0 to get their own address on the LAN.
  config.networking.networkmanager.ensureProfiles.profiles = {
    br0 = {
      connection = {
        id = "br0";
        type = "bridge";
        interface-name = "br0";
      };
      bridge.stp = false;
      ethernet.cloned-mac-address = cfg.macAddress;
      ipv4.method = "auto";
      ipv6.method = "auto";
    };
    br0-port = {
      connection = {
        id = "br0-port";
        type = "ethernet";
        interface-name = cfg.parent;
        controller = "br0";
        port-type = "bridge";
      };
    };
  };
}
