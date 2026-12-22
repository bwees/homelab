{ inputs, ... }:

{
  imports = [ inputs.environment.nixosModules.agents ];

  apps.agents.enable = true;
  programs.agents.user = "bwees";
}
