{ config, inputs, ... }:

let
  cfg = config.services.progress-mcp;
  viewPort = "8446";
in
{
  imports = [ inputs.progress-mcp.nixosModules.default ];

  services.progress-mcp = {
    enable = true;
    user = "bwees";
    viewUrl = "https://t3.tail72746.ts.net:${viewPort}";
  };

  systemd.services.progress-mcp = {
    after = [ "tailscaled-set.service" ];
    path = [ config.services.tailscale.package ];
    postStart = "tailscale serve --bg --https=${viewPort} http://127.0.0.1:${toString cfg.viewPort}";
  };
}
