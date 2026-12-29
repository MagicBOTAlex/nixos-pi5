# Active Cooler fan curve: quiet first, full speed before the CPU throttles.
#
# The Pi 5 firmware drives the fan from four trip points (dtparam fan_tempN,
# fan_tempN_hyst in millidegrees C, fan_tempN_speed as PWM 0-255). The stock
# curve starts at 50 C (75 -> 125 -> 175 -> 250 at 75 C), so the fan runs at
# idle. Here it stays off through idle and light load, runs slowly in the
# 60s, and reaches full speed at 77 C, below the 80 C soft-throttle point, so
# long compute jobs keep their clock speed. Changes need a reboot (config.txt).
{ ... }:
{
  flake.modules.nixos.fan =
    { lib, ... }:
    let
      # [ temperature C, hysteresis C, PWM 0-255 ]
      curve = [
        [ 60 5 70 ] # quiet: just spinning
        [ 67 4 110 ]
        [ 72 3 170 ]
        [ 77 3 255 ] # full before 80 C throttling
      ];
      param = value: {
        enable = true;
        inherit value;
      };
    in
    {
      hardware.raspberry-pi.config.all.base-dt-params = lib.listToAttrs (
        lib.concatLists (
          lib.imap0 (i: p: [
            (lib.nameValuePair "fan_temp${toString i}" (param ((builtins.elemAt p 0) * 1000)))
            (lib.nameValuePair "fan_temp${toString i}_hyst" (param ((builtins.elemAt p 1) * 1000)))
            (lib.nameValuePair "fan_temp${toString i}_speed" (param (builtins.elemAt p 2)))
          ]) curve
        )
      );
    };
}
