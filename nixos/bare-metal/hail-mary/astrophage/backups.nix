{
  ...
}:

let
  # The homelab backup in kubernetes skips folders that hold a CACHEDIR.TAG file.
  cacheDirSignature = "Signature: 8a477f597d28d172789f06886806bc55";
  unbackedFolders = [
    "/mnt/main/homelab/media/movies"
    "/mnt/main/homelab/media/tv"
    "/mnt/main/homelab/media/downloads"
  ];
in
{
  systemd.tmpfiles.rules = map (
    folder: "f ${folder}/CACHEDIR.TAG 0644 homelab homelab - ${cacheDirSignature}"
  ) unbackedFolders;

  # Sanoid for ZFS snapshot management
  services.sanoid = {
    enable = true;
    datasets = {
      "main/personal/bwees" = {
        autosnap = true;
        autoprune = true;

        daily = 7;
        monthly = 4;
      };
    };
  };
}
