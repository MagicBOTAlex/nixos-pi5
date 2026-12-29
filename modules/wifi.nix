# Wi-Fi via wpa_supplicant. The passphrases are not in this repo or the nix
# store: they live in a file on the Pi (root:wpa_supplicant 0640, see below),
#   /etc/botpi-secrets/wifi.env
#     psk_5g=<passphrase of "boostiest booster_5G">
#     psk_24=<passphrase of "boostiest booster">
# written onto the SD card after flashing (see README). It survives rebuilds.
{ ... }:
{
  flake.modules.nixos.wifi =
    { ... }:
    {
      networking.wireless = {
        enable = true;
        secretsFile = "/etc/botpi-secrets/wifi.env";
        extraConfig = "country=DK";
        networks = {
          "boostiest booster_5G" = {
            pskRaw = "ext:psk_5g";
            priority = 10;
          };
          "boostiest booster".pskRaw = "ext:psk_24";
        };
      };

      # The hardened service runs as the wpa_supplicant user and reads the secrets
      # file itself, so give that group read access. Fixed at every boot because the
      # flash script (on botsnap) cannot know the group's id on the Pi.
      systemd.tmpfiles.rules = [
        "z /etc/botpi-secrets 0750 root wpa_supplicant -"
        "z /etc/botpi-secrets/wifi.env 0640 root wpa_supplicant -"
      ];
    };
}
