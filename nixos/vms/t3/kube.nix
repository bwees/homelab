{ inputs, pkgs, ... }:

{
  imports = [ inputs.environment.nixosModules.kube ];

  apps.kube.enable = true;

  environment.systemPackages = [ pkgs.kubectl ];
  systemd.services.t3 = {
    path = [ pkgs.kubectl ];
    environment.KUBECONFIG = "/home/bwees/.kube/config:/etc/kube/clusters.yaml";
  };
}
