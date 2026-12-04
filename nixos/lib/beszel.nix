{
  pkgs-unstable,
  ...
}:

{
  services.beszel.agent.enable = true;
  services.beszel.agent.package = pkgs-unstable.beszel;
  services.beszel.agent.environment = {
    "KEY" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAQFIPQN80tgtbGsaoRkKH04ECRuByklBi6ta8i9PRcn";
  };
}
