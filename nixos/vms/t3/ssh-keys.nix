{ pkgs, pkgs-unstable, ... }:

# Loads the SSH key and the git signing key from 1Password into an ssh-agent on every
# boot. The private keys stay in the agent's memory and are never written to disk. A
# service account token comes in on a KubeVirt disk made from the t3-op secret.
let
  # The Developer vault. Item IDs stay the same when an item is renamed.
  keys = [
    "op://Developer/hvpovu3yb2vmetuhwckjecnmma" # bwees SSH Key
    "op://Developer/d2tnt2lu7nhq37qiyroczoyx2y" # Git Commit Signing
  ];
  # The Git Commit Signing public key. GitHub has it as a signing key and as an
  # authentication key.
  signingKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAuYih7LaCHvoa+3P6GjKtGpSWci/qX1OMjKRFk+TbIq";

  tokenDir = "/run/op-token";
  agentSocket = "/run/ssh-agent/agent.sock";
in
{
  fileSystems.${tokenDir} = {
    device = "/dev/disk/by-id/virtio-op-token";
    fsType = "iso9660";
    options = [
      "ro"
      "nofail"
    ];
  };

  systemd.services.ssh-agent = {
    description = "SSH agent for bwees";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      User = "bwees";
      RuntimeDirectory = "ssh-agent";
      RuntimeDirectoryMode = "0700";
      ExecStart = "${pkgs.openssh}/bin/ssh-agent -D -a ${agentSocket}";
      Restart = "always";
    };
  };

  # Starts with the agent every time, so a restarted agent gets the keys back.
  systemd.services.ssh-keys = {
    description = "Load SSH keys from 1Password into the agent";
    wantedBy = [ "ssh-agent.service" ];
    bindsTo = [ "ssh-agent.service" ];
    wants = [ "network-online.target" ];
    after = [
      "ssh-agent.service"
      "network-online.target"
    ];
    unitConfig.RequiresMountsFor = tokenDir;
    path = [
      pkgs-unstable._1password-cli
      pkgs.openssh
    ];
    environment.SSH_AUTH_SOCK = agentSocket;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "bwees";
      # 1Password can be briefly unreachable while the network comes up.
      Restart = "on-failure";
      RestartSec = 10;
    };
    script = ''
      export OP_SERVICE_ACCOUNT_TOKEN="$(cat ${tokenDir}/token)"
      for key in ${toString (map (k: ''"${k}"'') keys)}; do
        op read "$key/private key?ssh-format=openssh" | ssh-add -
      done
    '';
  };

  # Keep an agent that an SSH login forwards in, and use this one otherwise.
  environment.extraInit = ''
    export SSH_AUTH_SOCK="''${SSH_AUTH_SOCK:-${agentSocket}}"
  '';

  systemd.services.t3 = {
    wants = [ "ssh-keys.service" ];
    after = [ "ssh-keys.service" ];
    environment.SSH_AUTH_SOCK = agentSocket;
  };

  # ssh-keygen signs through the agent when the key is given as a public key.
  programs.git = {
    enable = true;
    config = {
      user.name = "Brandon Wees";
      user.email = "brandonwees@gmail.com";
      gpg.format = "ssh";
      user.signingKey = "key::${signingKey}";
      commit.gpgSign = true;
      tag.gpgSign = true;
    };
  };

  environment.systemPackages = [ pkgs.openssh ];
}
