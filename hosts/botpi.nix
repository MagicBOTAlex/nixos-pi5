# The Raspberry Pi 5 itself.
{ config, nixos-raspberrypi, ... }:
{
  imports = with nixos-raspberrypi.nixosModules; [
    raspberry-pi-5.base
    raspberry-pi-5.wireless
    ../modules/sd-image.nix
    ../modules/common.nix
    ../modules/wifi.nix
    ../modules/wg-countr.nix
    ../modules/ups-hat-e.nix
    ../modules/fan.nix
  ];

  # Raspberry Pi OS's brcmfmac options for the onboard Wi-Fi
  hardware.raspberry-pi.wireless.brcmfmac-options.enable = true;

  system.nixos.tags = [
    "rpi5"
    config.boot.loader.raspberry-pi.bootloader
    config.boot.kernelPackages.kernel.version
  ];
}
