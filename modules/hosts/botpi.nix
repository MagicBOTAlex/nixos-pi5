# Assembly layer for the Raspberry Pi 5 itself: which features botpi is made
# of. Rebuild with ./deploy.sh; fresh SD image with `nix build .#sdImage`.
{
  self,
  inputs,
  ...
}:
{
  flake.nixosConfigurations.botpi = inputs.nixos-raspberrypi.lib.nixosSystem {
    specialArgs = inputs;
    modules = [
      (
        { config, ... }:
        {
          imports = [
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.base
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.wireless

            self.modules.nixos.sd-image
            self.modules.nixos.common
            self.modules.nixos.wifi
            self.modules.nixos.wg-countr
            self.modules.nixos.ups-hat-e
            self.modules.nixos.fan
            self.modules.nixos.camera
          ];

          # Raspberry Pi OS's brcmfmac options for the onboard Wi-Fi
          hardware.raspberry-pi.wireless.brcmfmac-options.enable = true;

          system.nixos.tags = [
            "rpi5"
            config.boot.loader.raspberry-pi.bootloader
            config.boot.kernelPackages.kernel.version
          ];
        }
      )
    ];
  };

  flake.packages.x86_64-linux.sdImage = self.nixosConfigurations.botpi.config.system.build.sdImage;
}
