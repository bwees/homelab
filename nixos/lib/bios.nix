{
  config,
  lib,
  ...
}:

let
  cfg = config.homelab.bios;
  attributesGlob = "/sys/class/firmware-attributes/*/attributes";

  applySetting = name: value: ''
    apply ${lib.escapeShellArg name} ${lib.escapeShellArg value}
  '';
in
{
  options.homelab.bios.settings = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    example = {
      "After Power Loss" = "Power On";
    };
    description = ''
      BIOS settings, by the names the kernel firmware-attributes driver shows.
      The firmware applies a changed value at the next reboot.
    '';
  };

  config = lib.mkIf (cfg.settings != { }) {
    systemd.services.bios-settings = {
      description = "Write declared BIOS settings";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-modules-load.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        apply() {
          local name=$1 want=$2
          local dirs=(${attributesGlob}/"$name")
          local dir=''${dirs[0]}
          if [ ! -f "$dir/current_value" ]; then
            echo "unknown BIOS setting: $name" >&2
            return 1
          fi
          local current
          current=$(cat "$dir/current_value")
          if [ "$current" != "$want" ]; then
            printf '%s' "$want" > "$dir/current_value"
            echo "$name: $current -> $want"
          fi
        }

        ${lib.concatStrings (lib.mapAttrsToList applySetting cfg.settings)}

        for pending in ${attributesGlob}/pending_reboot; do
          if [ "$(cat "$pending")" = 1 ]; then
            echo "BIOS changes are pending. Reboot to apply them."
          fi
        done
      '';
    };
  };
}
