{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

# The Simlock CLI, pointed at the gateway on bwees-fedora. OpNix copies its agent token
# from 1Password to a file that only bwees can read, and the wrapper reads that file on
# each call, so the token is not in the environment of every process.
let
  simlock = pkgs.callPackage ./simlock { };

  gatewayUrl = "https://bwees-fedora.tail72746.ts.net:4700";
  tokenFile = config.services.onepassword-secrets.secretPaths.simlockToken;

  # The service account token that ssh-keys.nix also uses.
  opTokenDir = "/run/op-token";
  opnixRuntimeDir = "opnix-token";

  simlockCli = pkgs.writeShellScriptBin "simlock" ''
    if [ -z "''${SIMLOCK_TOKEN:-}" ] && [ -r ${tokenFile} ]; then
      SIMLOCK_TOKEN="$(< ${tokenFile})"
      export SIMLOCK_TOKEN
    fi
    export SIMLOCK_URL="''${SIMLOCK_URL:-${gatewayUrl}}"
    exec ${lib.getExe simlock} "$@"
  '';
in
{
  imports = [ inputs.opnix.nixosModules.default ];

  services.onepassword-secrets = {
    enable = true;
    tokenFile = "/run/${opnixRuntimeDir}/token";
    users = [ "bwees" ];
    secrets.simlockToken = {
      reference = "op://Developer/Simlock Agent Token/credential";
      owner = "bwees";
      mode = "0400";
    };
  };

  # OpNix changes the owner and mode of its token file, and the token disk is read-only.
  systemd.services.opnix-secrets = {
    unitConfig.RequiresMountsFor = opTokenDir;
    serviceConfig = {
      RuntimeDirectory = opnixRuntimeDir;
      RuntimeDirectoryMode = "0750";
    };
    preStart = ''
      install -m 0600 ${opTokenDir}/token ${config.services.onepassword-secrets.tokenFile}
    '';
  };

  environment.systemPackages = [ simlockCli ];
  systemd.services.t3.path = [ simlockCli ];
}
