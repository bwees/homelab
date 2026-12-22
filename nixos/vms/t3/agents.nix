{ inputs, ... }:

{
  imports = [ inputs.environment.nixosModules.agents ];

  programs.agents.user = "bwees";
}
