# nixos-pi5 — botpi

Minimal NixOS for a Raspberry Pi 5, always built on the desktop (x86_64,
aarch64 via binfmt, Pi kernel/firmware from the
[nixos-raspberrypi](https://github.com/nvmd/nixos-raspberrypi) binary cache),
never on the Pi.

- hostname `botpi`, mDNS `botpi.local` (the desktop's NSS has no mDNS:
  `avahi-resolve -4 -n botpi.local`; deploy.sh does this itself)
- Wi-Fi interface on the Pi is `wld0` (`iw dev wld0 link`), ethernet `end0`
- user `botpi`: SSH keys of the desktop and botsnap, passwordless sudo,
  console password `botpi` (SSH is key-only; change it with `passwd`)
- Wi-Fi `boostiest booster_5G` (preferred) / `boostiest booster`, DHCP on
  ethernet and Wi-Fi (systemd-networkd)
- flakes on, wheel is a trusted nix user, weekly GC of generations > 14 days
- generational Pi bootloader (`kernel`), rootfs grows to fill the card on first boot

Dendritic layout ([mightyiam/dendritic](https://github.com/mightyiam/dendritic)):
`flake.nix` only wires inputs and imports every file in `modules/` (import-tree).
Each feature file registers `flake.modules.nixos.<name>`; the files in
`modules/hosts/` assemble features into systems.

```
flake.nix                    inputs, flake-parts + import-tree
modules/common.nix           common: user, SSH, avahi, networking, nix settings
modules/wifi.nix             wifi: wpa_supplicant, secrets from /etc/botpi-secrets/wifi.env
modules/wg-countr.nix        wg-countr: WireGuard to botserver, botpi = 198.222.0.2
modules/ups-hat-e.nix        ups-hat-e: Waveshare UPS HAT (E) monitor + low-battery shutdown
modules/fan.nix              fan: quiet Active Cooler curve
modules/camera.nix           camera: C920 on http://botpi.local:8080 (µStreamer, MJPEG 1080p30)
modules/sd-image.nix         sd-image: SD image layout
modules/hosts/botpi.nix      the Pi (+ packages.sdImage)
modules/hosts/botpi-vm.nix   aarch64 QEMU test VM, vm-test feature (+ packages.vm)
deploy.sh                    rebuild here, activate on the Pi
flash-on-botsnap.sh          write the image to the card in botsnap's reader
```

Adding a feature: new `modules/<name>.nix` with `flake.modules.nixos.<name> = ...;`
(and `git add` it: flakes only see tracked files), then list it in
`modules/hosts/botpi.nix`.

## Wi-Fi secrets

The passphrases are not in git or the nix store. They live on the Pi in
`/etc/botpi-secrets/wifi.env`:

```
psk_5g=<passphrase of "boostiest booster_5G">
psk_24=<passphrase of "boostiest booster">
```

`flash-on-botsnap.sh` writes it onto a fresh card from botsnap's NetworkManager
profiles. A tmpfiles rule makes it `root:wpa_supplicant 0640` at boot (the
hardened wpa_supplicant runs as its own user). Adding a network: add it to
`modules/wifi.nix` with `pskRaw = "ext:<var>"` and append `<var>=...` to the
file on the Pi.

## Build a fresh SD image and flash it

```sh
nix build --accept-flake-config --out-link result-sd .#sdImage
./flash-on-botsnap.sh      # ERASES the card in botsnap's USB SD reader
```

## Rebuild the running Pi

```sh
./deploy.sh                # build here, switch on botpi.local
./deploy.sh boot           # or: activate on next boot
BOTPI_HOST=botpi@192.168.50.x ./deploy.sh   # if mDNS is not resolving
```

Update inputs with `nix flake update`, then deploy.

## Test in a VM first

```sh
nix build --out-link result-vm .#vm
./result-vm/bin/run-botpi-vm-vm      # serial console in this terminal, Ctrl-A X quits
ssh -p 2222 botpi@localhost          # from another terminal
```

Generic aarch64 kernel under TCG emulation, so no Pi hardware; it checks the
userland, SSH, users and the Wi-Fi config. Wi-Fi test: as root put
`psk_5g=test-passphrase-123` into `/etc/botpi-secrets/wifi.env` (0600), reboot,
then `iw dev wlan0 link` shows it connected to the VM's own virtual access
point (`journalctl -u wpa_supplicant-wlan0` has `CTRL-EVENT-CONNECTED`). The VM disk is `botpi-vm.qcow2` in the current directory;
delete it to start clean.
