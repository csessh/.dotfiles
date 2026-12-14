{ workstationUser, ... }:

# Apps that need system integration. Everything else goes in home/desktop.nix.
{
  ###################################
  # 1Password
  ###################################
  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [ workstationUser ];
  };

  ###################################
  # localsend
  ###################################
  programs.localsend.enable = true;

  ###################################
  # AppImage (GoPanda2)
  # FHS env with Electron's libraries, which nix-ld lacks
  ###################################
  programs.appimage = {
    enable = true;
    binfmt = true;
  };
}
