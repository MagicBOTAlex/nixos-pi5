# Test VM: the shared config on a generic aarch64 kernel in QEMU (TCG
# emulation on the x86_64 desktop). Run: nix build .#vm && ./result/bin/run-botpi-vm-vm
# then: ssh -p 2222 botpi@localhost
#
# Wi-Fi test: mac80211_hwsim makes two virtual radios. wlan1 is a test access
# point with the Pi's SSID and a dummy passphrase; wlan0 runs the Pi's real
# wifi.nix. Put "psk_5g=test-passphrase-123" into /etc/botpi-secrets/wifi.env
# (root, 0600, as the flash script does), reboot, and `wpa_cli -i wlan0 status`
# should say wpa_state=COMPLETED.
{ hostPkgs, lib, modulesPath, pkgs, ... }:
{
  imports = [
    (modulesPath + "/virtualisation/qemu-vm.nix")
    ../modules/common.nix
    ../modules/wifi.nix
  ];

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
}
