{
  inputs,
  lib,
  pkgs,
  ...
}:

{
  services.comin = {
    enable = true;
    # Upstream comin stops when main is force-pushed. This patch makes it deploy the new main.
    package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./comin-allow-force-push.patch ];
      # The upstream tests expect comin to refuse a force-pushed main.
      doCheck = false;
    });
    repositorySubdir = lib.mkDefault "nixos";
    remotes = lib.mkDefault [
      {
        name = "origin";
        url = "https://github.com/bwees/homelab.git";
        branches.main.name = "main";
      }
    ];
  };
}
