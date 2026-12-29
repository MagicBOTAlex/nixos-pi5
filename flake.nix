# Dendritic pattern (https://github.com/mightyiam/dendritic): this file is the
# only entry point. Every other Nix file is a flake-parts module, imported
# automatically from ./modules. A feature file registers itself, e.g.
# modules/fan.nix contains
#   flake.modules.nixos.fan = { ... }: { ...system settings... };
# and modules/hosts/*.nix assemble those into the actual systems.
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

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixos-raspberrypi/nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      # the systems are built from the desktop
      systems = [ "x86_64-linux" ];
      imports = [
        # declares flake.modules.<class> so features can register themselves
        inputs.flake-parts.flakeModules.modules
        (inputs.import-tree ./modules)
      ];
    };
}
