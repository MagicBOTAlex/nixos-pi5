# Everything shared by the Pi and the test VM: user, SSH, nix, networking.
{ ... }:
{
  flake.modules.nixos.common =
    { lib, pkgs, ... }:
    let
      keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKhcUZbIMX0W27l/FMF5WijpdsJAK329/P008OEAfcyz botmain@nixos" # desktop
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDVsKFBmDo8Z/WFKHPiusZvVXa2g/3VAChZ4JZv1tMDI botmain@botsnap" # botsnap
      ];
    in
    {
      networking.hostName = lib.mkDefault "botpi";
      time.timeZone = "Europe/Copenhagen";
      i18n.defaultLocale = "en_US.UTF-8";

      users.users.botpi = {
        isNormalUser = true;
        extraGroups = [ "wheel" ];
        openssh.authorizedKeys.keys = keys;
        # Local console only (SSH is key-only). Change it with `passwd`.
        initialPassword = "botpi";
      };
      # Remote rebuilds (deploy.sh) use sudo without a password.
      security.sudo.wheelNeedsPassword = false;

      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
        };
      };

      # botpi.local on the LAN
      services.avahi = {
        enable = true;
        nssmdns4 = true;
        publish = {
          enable = true;
          addresses = true;
        };
      };

      # DHCP on every ethernet and wlan interface
      networking.useNetworkd = true;
      networking.useDHCP = true;
      systemd.network.wait-online.enable = false;

      nix.settings = {
        experimental-features = [ "nix-command" "flakes" ];
        # lets the desktop `nix copy` closures in during deploys
        trusted-users = [ "@wheel" ];
      };
      nix.gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 14d";
      };

      environment.systemPackages = with pkgs; [
        git
        vim
        htop
        iw # Wi-Fi debugging: iw dev wld0 link
      ];

      documentation.enable = false;

      # release of the nixpkgs pinned by nixos-raspberrypi at install time; never bump
      system.stateVersion = "26.05";
    };
}
