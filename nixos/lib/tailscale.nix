{
  config,
  lib,
  pkgs,
  pkgs-unstable,
  ...
}:

let
  applyGro = "${pkgs.systemd}/bin/systemctl --no-block start enable-udp-gro-forwarding.service";
in
{
  config = {
    services.tailscale.enable = true;
    services.tailscale.package = pkgs-unstable.tailscale;
    services.tailscale.useRoutingFeatures = "server";

    networking.networkmanager.dispatcherScripts = lib.mkIf config.networking.networkmanager.enable [
      {
        source = pkgs.writeShellScript "tailscale-gro" ''
          case "$2" in
            up|dhcp4-change) ${applyGro} ;;
          esac
        '';
      }
    ];

    networking.dhcpcd.runHook = lib.mkIf config.networking.dhcpcd.enable ''
      case "$reason" in
        BOUND|RENEW|REBIND|REBOOT) ${applyGro} ;;
      esac
    '';

    systemd.services.enable-udp-gro-forwarding = {
      description = "Enable UDP GRO forwarding for Tailscale";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      serviceConfig.Type = "oneshot";

      script = ''
        iface=$(${pkgs.iproute2}/bin/ip -4 -json route show default |
          ${pkgs.jq}/bin/jq -r '.[0].dev // empty')
        [ -n "$iface" ] || exit 0

        ${pkgs.ethtool}/bin/ethtool -K "$iface" rx-udp-gro-forwarding on rx-gro-list off
      '';
    };
  };
}
