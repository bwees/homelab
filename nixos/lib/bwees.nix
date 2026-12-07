{
  config,
  lib,
  pkgs,
  ...
}:

{
  users.users.bwees = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "docker"
    ];

    openssh.authorizedKeys.keys = [
     "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJr7fOsF74yPo/dhdorxFhgnCURWPVDkIjeRz2md0Jzq" # bwees SSH Key
     "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDn42VXrrAvqNscrPuZxKR1zRUldp8ZZKRVT7yFwPW97" # GH Actions Deployment SSH Key
    ];
  };

  programs.zsh.enable = true;

  # Without a ~/.zshrc, zsh asks new users to set one up on the first login.
  systemd.tmpfiles.rules = [ "f /home/bwees/.zshrc 0644 bwees users -" ];

  services.openssh.enable = true;
  services.openssh.settings.PasswordAuthentication = false;
  services.openssh.settings.KbdInteractiveAuthentication = false;
  services.openssh.hostKeys = [
    {
      type = "ed25519";
      path = "/etc/ssh/ssh_host_ed25519_key";
    }
  ];

  users.users.root.openssh.authorizedKeys.keys = lib.concatLists [
    config.users.users.bwees.openssh.authorizedKeys.keys
  ];

  security.sudo.extraRules = [
    {
      users = [ "bwees" ];
      commands = [
        {
          command = "ALL";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];
}
