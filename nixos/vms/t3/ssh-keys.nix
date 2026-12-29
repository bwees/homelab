{ inputs, ... }:

# Gives T3 the SSH key and the git signing key from 1Password. The agent-secrets daemon
# keeps the keys in memory and answers only processes of the t3 service. A service
# account token comes in on a KubeVirt disk made from the t3-op secret.
let
  # The Git Commit Signing public key. GitHub has it as a signing key and as an
  # authentication key.
  signingKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAuYih7LaCHvoa+3P6GjKtGpSWci/qX1OMjKRFk+TbIq";

  tokenDir = "/run/op-token";
in
{
  imports = [ inputs.agent-secrets.nixosModules.default ];

  # The files on the disk are readable by all users, so the mount changes their modes.
  fileSystems.${tokenDir} = {
    device = "/dev/disk/by-id/virtio-op-token";
    fsType = "iso9660";
    options = [
      "ro"
      "nofail"
      "overriderockperm"
      "uid=0"
      "gid=0"
      "mode=0400"
      "dmode=0500"
    ];
  };

  services.agent-secrets = {
    enable = true;
    # The Developer vault. Item IDs stay the same when an item is renamed.
    sshKeys = [
      "op://Developer/hvpovu3yb2vmetuhwckjecnmma/private key" # bwees SSH Key
      "op://Developer/d2tnt2lu7nhq37qiyroczoyx2y/private key" # Git Commit Signing
      "op://Developer/zoknyuux5vk25v7s2qjdgfbkhy/private key" # FUTO SSH Key
    ];
    allowedServices = [ "t3" ];
    user = "bwees";
    tokenFile = "${tokenDir}/token";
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
      url."https://github.com/".insteadOf = [
        "git@github.com:"
        "ssh://git@github.com/"
      ];
      url."https://gitlab.futo.org/".insteadOf = [
        "git@gitlab.futo.org:"
        "ssh://git@gitlab.futo.org/"
      ];
    };
  };
}
