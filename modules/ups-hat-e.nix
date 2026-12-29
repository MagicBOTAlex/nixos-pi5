# Waveshare UPS HAT (E): battery monitoring and clean low-battery shutdown.
#
# The board's MCU sits on I2C bus 1 at 0x2D (ID register 0x00 reads 0x0a).
# Registers (Waveshare register manual, docs.waveshare.com/UPS-HAT-E-Tutorials-Register):
#   0x02  status: bit7 charging, bit6 fast charge, bit5 VBUS (charger) present,
#         bits2..0 0 standby 1 trickle 2 CC 3 CV 4 pending 5 full 6 timeout
#   0x10  VBUS mV        0x12 VBUS mA      0x20 battery mV
#   0x22  battery mA (signed, + charging)  0x24 battery %
#   0x01  write 0x55: cut the Pi's power ~30 s later, power it back on when the
#         charger returns (one-shot)
# There is no charge-limit register: the board always charges to full.
#
# ups-monitor polls every 30 s, writes /run/ups/status, logs changes, and when
# the charger is absent and the battery is at or below the threshold for two
# polls in a row it arms 0x01 = 0x55 and powers off cleanly. It never acts if
# the board does not identify itself.
{ ... }:
{
  flake.modules.nixos.ups-hat-e =
    { lib, pkgs, ... }:
    let
      bus = "1";
      addr = "0x2d";
      shutdownPercent = 10;

      monitor = pkgs.writeShellApplication {
        name = "ups-monitor";
        runtimeInputs = [ pkgs.i2c-tools pkgs.coreutils pkgs.systemd ];
        text = ''
          rd8()  { i2cget -y ${bus} ${addr} "$1" b; }
          # word reads are little-endian: low byte at reg, high byte at reg+1
          rd16() { printf '%d' "$(i2cget -y ${bus} ${addr} "$1" w)"; }
          s16()  { local v; v=$(rd16 "$1"); [ "$v" -ge 32768 ] && v=$((v - 65536)); echo "$v"; }

          id=$(rd8 0x00 2>/dev/null || true)
          if [ "$id" != "0x0a" ]; then
            echo "UPS HAT (E) not found on i2c-${bus} ${addr} (id '$id'); not monitoring"
            exit 0
          fi
          mkdir -p /run/ups
          low=0
          last=""
          ticks=0
          while true; do
            if st=$(rd8 0x02) && bmv=$(rd16 0x20) && bma=$(s16 0x22) && pct=$(rd16 0x24) \
               && vmv=$(rd16 0x10) && vma=$(s16 0x12); then
              st=$((st))
              charger=$(( (st >> 5) & 1 ))
              charging=$(( (st >> 7) & 1 ))
              case $((st & 7)) in
                0) phase=standby ;; 1) phase=trickle ;; 2) phase=cc ;; 3) phase=cv ;;
                4) phase=pending ;; 5) phase=full ;; 6) phase=timeout ;; *) phase=unknown ;;
              esac
              line="battery=''${pct}% ''${bmv}mV ''${bma}mA charger=$charger charging=$charging phase=$phase vbus=''${vmv}mV ''${vma}mA"
              printf '%s\ntime=%s\n' "$line" "$(date -Is)" > /run/ups/status.tmp
              mv /run/ups/status.tmp /run/ups/status

              state="charger=$charger phase=$phase"
              # log on charger/phase changes and every 10 minutes
              if [ "$state" != "$last" ] || [ $((ticks % 20)) -eq 0 ]; then echo "$line"; fi
              last=$state

              if [ "$charger" = 0 ] && [ "$pct" -le ${toString shutdownPercent} ]; then
                low=$((low + 1))
              else
                low=0
              fi
              if [ "$low" -ge 2 ]; then
                echo "battery ''${pct}% and no charger: arming power-on-when-charged and powering off"
                i2cset -y ${bus} ${addr} 0x01 0x55
                systemctl poweroff
                exit 0
              fi
            else
              echo "i2c read failed; skipping this poll"
            fi
            ticks=$((ticks + 1))
            sleep 30
          done
        '';
      };
    in
    {
      # i2c-1 on the GPIO header (where the HAT's MCU is) and /dev/i2c-*
      hardware.raspberry-pi.config.all.base-dt-params.i2c_arm = {
        enable = true;
        value = "on";
      };
      hardware.i2c.enable = true;

      environment.systemPackages = [
        pkgs.i2c-tools
        (pkgs.writeShellScriptBin "ups-status" "cat /run/ups/status")
      ];

      systemd.services.ups-monitor = {
        description = "Waveshare UPS HAT (E) battery monitor and low-battery shutdown";
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-modules-load.service" ];
        serviceConfig = {
          ExecStart = lib.getExe monitor;
          Restart = "on-failure";
          RestartSec = 30;
        };
      };
    };
}
