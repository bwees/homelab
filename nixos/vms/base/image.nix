{ dockerTools, diskImage }:

# CDI imports the VM disk from /disk in this image.
dockerTools.buildImage {
  name = "nixos-vm-base";
  extraCommands = ''
    mkdir disk
    cp ${diskImage}/*.qcow2 disk/disk.qcow2
  '';
}
