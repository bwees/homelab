{
  ...
}:

{
  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.extraPools = [ "main" ];
  boot.zfs.forceImportRoot = false;

  services.zfs.autoScrub.enable = true;
  services.zfs.trim.enable = true;
}
