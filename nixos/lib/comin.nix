{
  ...
}:

{
  services.comin = {
    enable = true;
    repositorySubdir = "nixos";
    remotes = [
      {
        name = "origin";
        url = "https://github.com/bwees/homelab.git";
        branches.main.name = "main";
      }
    ];
  };
}
