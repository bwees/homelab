{ ... }:

# HP EliteDesk/ProDesk G3 mini PCs: grace, rocky and stepien.
{
  # Load the BIOS settings driver before bios-settings.service starts.
  boot.kernelModules = [ "hp-bioscfg" ];

  homelab.bios.settings = {
    "Virtualization Technology (VTx)" = "Enable";
    "After Power Loss" = "Power On";
  };
}
