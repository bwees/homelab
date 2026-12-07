{ inputs, ... }:

# The same agent instructions, skills and Claude settings as the laptop, from the
# environment flake. They are linked from the Nix store, so a change needs a flake
# update here.
let
  inherit (inputs) environment;
  dotfiles = "${environment}/dotfiles";
in
{
  imports = [ inputs.agents.nixosModules.default ];

  programs.agents = {
    enable = true;
    user = "bwees";

    providers = {
      claude.enable = true;
      codex.enable = true;
      opencode.enable = true;
    };

    instructions = "${dotfiles}/agents/AGENTS.md";

    skills.inputs = {
      mine = {
        path = "${dotfiles}/skills";
        flatten = true;
      };
      matt = {
        path = environment.inputs.mattpocock-skills;
        subdir = "skills";
        flatten = true;
      };
      golang = {
        path = environment.inputs.samber-golang-skills;
        subdir = "skills";
        flatten = true;
      };
      vercel = {
        path = environment.inputs.vercel-skills;
        subdir = "skills";
        flatten = true;
      };
    };
  };

  # L+ replaces a real file that is already there.
  systemd.tmpfiles.rules = [
    "L+ /home/bwees/.claude/settings.json - - - - ${dotfiles}/claude/settings.json"
  ];
}
