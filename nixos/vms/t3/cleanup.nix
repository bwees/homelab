{ config, pkgs, ... }:

let
  home = config.users.users.bwees.home;

  agedPaths = pkgs.writeText "nightly-cleanup-aged-paths.conf" ''
    e ${home}/.cache/go-build - - - 6h
    e ${home}/.cache/magpie-go-build - - - 6h
    e /tmp/go-build* - - - 1d
    e /tmp/mise - - - 1d
    e /tmp/node-compile-cache - - - 1d
    e /var/tmp/buildah* - - - 1d
    e /var/lib/systemd/coredump - - - 1d
  '';

  pruneScratchpads = pkgs.writeShellApplication {
    name = "prune-scratchpads";
    runtimeInputs = with pkgs; [
      findutils
      git
      gnugrep
      lsof
    ];
    text = ''
      changed_recently() {
        [ -n "$(find "$1" -name .git -prune -o -newermt '3 days ago' -print -quit)" ]
      }

      has_unsaved_work() {
        local git_path unsaved
        while IFS= read -r -d "" git_path; do
          unsaved=$(
            cd "''${git_path%/.git}" &&
              git status --porcelain &&
              git stash list &&
              git log --oneline --branches HEAD --not --remotes
          ) || return 0
          [ -z "$unsaved" ] || return 0
        done < <(find "$1" -name .git -prune -print0)
        return 1
      }

      open_files=$(lsof -w -u "$UID" -F n)

      shopt -s nullglob
      for session in "/tmp/claude-$UID"/*/*/; do
        session=''${session%/}
        if changed_recently "$session" || grep -qF "$session" <<<"$open_files"; then
          continue
        fi
        if has_unsaved_work "$session"; then
          echo "kept unsaved work: $session"
          continue
        fi
        chmod -R u+w "$session"
        rm -rf "$session"
      done
    '';
  };

  # Podman finds the images only with the flags from ~/autoplate-data/podman-raw.sh.
  pruneImages = pkgs.writeShellApplication {
    name = "prune-images";
    runtimeInputs = [ pkgs.podman ];
    text = ''
      export XDG_RUNTIME_DIR="$HOME/.cache/podman-run"
      podman \
        --root "$HOME/.local/share/autoplate-podman" \
        --imagestore "$HOME/.local/share/containers/storage" \
        --runroot "$XDG_RUNTIME_DIR/root" \
        --tmpdir "$XDG_RUNTIME_DIR/tmp" \
        --cgroup-manager cgroupfs \
        --events-backend none \
        image prune --all --force --filter until=48h
    '';
  };
in
{
  systemd.services.nightly-cleanup = {
    description = "Delete old caches, images, scratchpads and core dumps";
    startAt = "*-*-* 03:00:00 America/Chicago";
    path = [ "/run/wrappers" ];
    serviceConfig = {
      Type = "oneshot";
      User = "bwees";
      ExecStart = [
        "+${config.systemd.package}/bin/systemd-tmpfiles --clean ${agedPaths}"
        "${pruneScratchpads}/bin/prune-scratchpads"
        "${pruneImages}/bin/prune-images"
        "${pkgs.mise}/bin/mise prune --yes"
      ];
    };
  };
}
