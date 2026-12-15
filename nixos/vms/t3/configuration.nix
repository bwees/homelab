{
  config,
  lib,
  pkgs,
  pkgs-unstable,
  ...
}:

let
  t3 = pkgs.callPackage ./t3-cli.nix { };
  simlock = pkgs.callPackage ./simlock { };

  # The Simlock gateway on bwees-fedora. The CLI also needs SIMLOCK_TOKEN.
  simlockUrl = "https://bwees-fedora.tail72746.ts.net:4700";

  # The provider CLIs come from unstable because stable is months behind their releases.
  tools =
    (with pkgs; [
      bash
      coreutils
      curl
      fd
      gh
      git
      gnumake
      go
      gzip
      jq
      mise
      nodejs_22
      openssh
      pnpm
      python3
      ripgrep
      unzip
      xz
    ])
    ++ [ simlock ]
    ++ (with pkgs-unstable; [
      claude-code
      codex
      opencode
    ]);

  # T3 downloads a Chromium build that cannot run on NixOS. It uses the file at this path
  # when one exists, so put Nix's Chromium there.
  browserDir = "/home/bwees/.t3/tools/chrome-headless-shell/linux64/${t3.chromeVersion}";
in
{
  imports = [
    ../../lib/tailscale.nix
    ./agents.nix
    ./ssh-keys.nix
  ];

  system.stateVersion = "26.11";
  networking.hostName = "t3";

  environment.systemPackages = [ t3 ] ++ tools;
  environment.variables.SIMLOCK_URL = simlockUrl;

  # Only prompts get mise. Scripts and non-interactive SSH commands do not.
  programs.zsh.interactiveShellInit = ''
    eval "$(${lib.getExe pkgs.mise} activate zsh)"
  '';

  fonts.enableDefaultPackages = true;

  # cloud-init writes this key on first boot.
  services.tailscale.authKeyFile = "/var/lib/tailscale-authkey";
  # `t3 serve --tailscale-serve` calls `tailscale serve` as bwees.
  services.tailscale.extraSetFlags = [ "--operator=bwees" ];
  systemd.services.tailscaled-autoconnect = {
    after = [ "cloud-config.service" ];
    wants = [ "cloud-config.service" ];
  };

  systemd.services.t3 = {
    description = "T3 Code";
    wantedBy = [ "multi-user.target" ];
    after = [ "tailscaled-set.service" ];
    path = [ config.services.tailscale.package ] ++ tools;
    environment.SIMLOCK_URL = simlockUrl;
    preStart = ''
      mkdir -p ${browserDir}
      ln -sfn ${pkgs.chromium}/bin/chromium ${browserDir}/chrome-headless-shell
    '';
    serviceConfig = {
      User = "bwees";
      WorkingDirectory = "~";
      ExecStart = "${t3}/bin/t3 serve --host 127.0.0.1 --port 3773 --tailscale-serve --no-browser";
      Restart = "always";
      RestartSec = 5;
    };
  };
}
