# wg-countr: the home WireGuard network (hub: botserver, 198.222.0.1, UDP 51100;
# hub config in nixos-server modules/countr-wg.nix). botpi is 198.222.0.2.
#
# The Pi stays on the home LAN, so it talks to botserver's LAN address (like the
# desktop) and only the tunnel net goes through the tunnel; no LAN route
# switching as on botsnap.
#
# The private key is not in the repo: it was generated on the Pi in
# /wireguard/wg-countr-privatekey (root, 0600), like on the other peers.
# Public key: aFy2SNqy8mqBAqgheJ7hduvHJW+ejppijukBob+xNlc=
#
# Backend: systemd-networkd (the default with networking.useNetworkd), which
# loads the key as a credential.
{ ... }:
{
  flake.modules.nixos.wg-countr =
    { pkgs, ... }:
    {
      networking.wireguard.interfaces.wg-countr = {
        ips = [ "198.222.0.2/24" ];
        privateKeyFile = "/wireguard/wg-countr-privatekey";
        peers = [
          {
            # botserver
            publicKey = "smhjztUH9NA+Nal+YHrmDQVgOtN01EPhASvgPlkQmRc=";
            endpoint = "192.168.50.82:51100";
            allowedIPs = [ "198.222.0.0/24" ];
            persistentKeepalive = 25;
          }
        ];
      };

      # If there has been no handshake with botserver for 3 minutes, recreate the
      # interface (new socket, new source port); same idea as botsnap's watchdog.
      # The keepalive is 25 s, so a working tunnel handshakes at least every ~2 min.
      systemd.services.wg-countr-watchdog = {
        description = "Recreate wg-countr when its handshake goes stale";
        serviceConfig.Type = "oneshot";
        path = [ pkgs.wireguard-tools pkgs.iproute2 pkgs.systemd pkgs.coreutils pkgs.gawk ];
        script = ''
          ip link show wg-countr >/dev/null 2>&1 || { networkctl reload; exit 0; }
          last=$(wg show wg-countr latest-handshakes | awk '{print $2}' | sort -n | tail -1)
          now=$(date +%s)
          if [ -z "$last" ] || [ "$last" = 0 ] || [ $((now - last)) -gt 180 ]; then
            echo "no handshake for $((now - ''${last:-0}))s, recreating wg-countr"
            ip link delete wg-countr
            networkctl reload
          fi
        '';
      };
      systemd.timers.wg-countr-watchdog = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "3min";
          OnUnitActiveSec = "1min";
        };
      };

      environment.systemPackages = [ pkgs.wireguard-tools ];
    };
}
