{
  inputs,
  pkgs,
  ...
}:

{
  services.comin = {
    enable = true;
    # Upstream comin stops when main is force-pushed or when flake.lock is out of date.
    # This patch makes it deploy the latest main in both cases.
    package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./comin-follow-main.patch ];
      # The upstream tests expect comin to refuse a force-pushed main.
      doCheck = false;
    });
    repositorySubdir = "nixos";
    remotes = [
      {
        name = "origin";
        url = "https://github.com/bwees/homelab.git";
        branches.main.name = "main";
      }
    ];
  };
}
