{
  description = "botpi — minimal NixOS for a Raspberry Pi 5, built on the desktop";

  # Prebuilt Pi kernel/firmware. Only used when building with
  # --accept-flake-config (deploy.sh and the README commands pass it).
  nixConfig = {
    extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  inputs = {
    # Pi 5 kernel, firmware, bootloader and SD image support. Its nixpkgs is
    # used as-is, so the binary cache above matches what we build.
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";
  };

  outputs =
    { self, nixos-raspberrypi, ... }@inputs:
    let
      nixpkgs = nixos-raspberrypi.inputs.nixpkgs;
    in
    {
      # The real Pi. Rebuild with ./deploy.sh
      nixosConfigurations.botpi = nixos-raspberrypi.lib.nixosSystem {
        specialArgs = inputs;
        modules = [ ./hosts/botpi.nix ];
      };

      # Same userland as the Pi in a generic aarch64 QEMU VM (no Pi hardware,
      # no Wi-Fi), for testing changes before deploying.
      nixosConfigurations.botpi-vm = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = { hostPkgs = nixpkgs.legacyPackages.x86_64-linux; };
        modules = [ ./hosts/botpi-vm.nix ];
      };

      packages.x86_64-linux = {
        sdImage = self.nixosConfigurations.botpi.config.system.build.sdImage;
        vm = self.nixosConfigurations.botpi-vm.config.system.build.vm;
      };
    };
}
