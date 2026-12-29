# SD card image: nixos-raspberrypi's sd-image module without profiles/base.nix
# (which adds a rescue toolkit we don't need). The root partition grows to
# fill the card on first boot.
{ ... }:
{
  flake.modules.nixos.sd-image =
    { config, lib, modulesPath, ... }:
    {
      imports = [ (modulesPath + "/installer/sd-card/sd-image.nix") ];
      # pulled in by sd-image.nix; known to cause trouble with linux-rpi
      disabledModules = [ (modulesPath + "/profiles/all-hardware.nix") ];

      fileSystems."/boot/firmware".options = lib.mkForce [
        "noatime"
        "noauto"
        "x-systemd.automount"
        "x-systemd.idle-timeout=1min"
      ];
      fileSystems."/".options = [ "noatime" ];

      # generational bootloader (several NixOS generations on the firmware partition)
      boot.loader.raspberry-pi.bootloader = "kernel";

      image.baseName = "botpi-rpi5";

      sdImage = {
        # room for the kernels and initrds of older generations
        firmwareSize = 1024;
        firmwarePartitionID = "0x2175794e";
        compressImage = false;
        populateFirmwareCommands = ''
          ${config.boot.loader.raspberry-pi.firmwarePopulateCmd} -c ${config.system.build.toplevel} -f ./firmware
        '';
        populateRootCommands = ''
          mkdir -p ./files/boot/firmware
          ${config.boot.loader.raspberry-pi.bootPopulateCmd} -c ${config.system.build.toplevel} -b ./files/boot
        '';
      };
    };
}
