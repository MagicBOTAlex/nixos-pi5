# Assembly layer for the test VM: the shared features on a generic aarch64
# kernel in QEMU (TCG emulation on the x86_64 desktop).
#   nix build --out-link result-vm .#vm && ./result-vm/bin/run-botpi-vm-vm
#   ssh -p 2222 botpi@localhost
#
# Wi-Fi test (feature vm-test): mac80211_hwsim makes two virtual radios. wlan1
# is a test access point with the Pi's SSID and a dummy passphrase; wlan0 runs
# the Pi's real wifi feature. Put "psk_5g=test-passphrase-123" into
# /etc/botpi-secrets/wifi.env (root, 0600, as the flash script does), reboot,
# and `iw dev wlan0 link` shows it connected.
{
  self,
  inputs,
  ...
}:
let
  nixpkgs = inputs.nixos-raspberrypi.inputs.nixpkgs;
in
{
  flake.modules.nixos.vm-test =
    {
      hostPkgs,
      lib,
      pkgs,
      ...
    }:
    {
      networking.hostName = "botpi-vm";

      virtualisation = {
        # run the x86_64 qemu-system-aarch64, not an emulated aarch64 one
        host.pkgs = hostPkgs;
        cores = 4;
        memorySize = 2048;
        graphics = false;
        forwardPorts = [
          {
            from = "host";
            host.port = 2222;
            guest.port = 22;
          }
        ];
      };

      # qemu-vm.nix turns Wi-Fi off with mkVMOverride (priority 10); win over it
      networking.wireless.enable = lib.mkOverride 5 true;
      boot.kernelModules = [ "mac80211_hwsim" ];
      boot.extraModprobeConfig = "options mac80211_hwsim radios=2";
      networking.wireless.interfaces = [ "wlan0" ];

      environment.etc."hostapd-test.conf".text = ''
        interface=wlan1
        driver=nl80211
        ssid=boostiest booster_5G
        hw_mode=g
        channel=6
        wpa=2
        wpa_key_mgmt=WPA-PSK
        rsn_pairwise=CCMP
        wpa_passphrase=test-passphrase-123
      '';
      systemd.services.hostapd-test = {
        wantedBy = [ "multi-user.target" ];
        after = [ "sys-subsystem-net-devices-wlan1.device" ];
        bindsTo = [ "sys-subsystem-net-devices-wlan1.device" ];
        serviceConfig.ExecStart = "${pkgs.hostapd}/bin/hostapd /etc/hostapd-test.conf";
      };
      # keep networkd off the AP radio
      systemd.network.networks."10-hwsim-ap" = {
        matchConfig.Name = "wlan1";
        linkConfig.Unmanaged = true;
      };
    };

  flake.nixosConfigurations.botpi-vm = nixpkgs.lib.nixosSystem {
    system = "aarch64-linux";
    specialArgs.hostPkgs = nixpkgs.legacyPackages.x86_64-linux;
    modules = [
      (
        { modulesPath, ... }:
        {
          imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];
        }
      )
      self.modules.nixos.common
      self.modules.nixos.wifi
      self.modules.nixos.vm-test
    ];
  };

  flake.packages.x86_64-linux.vm = self.nixosConfigurations.botpi-vm.config.system.build.vm;
}
