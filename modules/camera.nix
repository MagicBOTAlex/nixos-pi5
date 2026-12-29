# USB camera (Logitech C920) on the LAN with µStreamer, on demand: the camera
# is only on while someone is watching (socket activation, see below).
#
# The C920 encodes MJPEG itself, so µStreamer passes its frames through
# (--encoder=HW) instead of re-encoding: 1920x1080 at 30 fps with almost no
# CPU on the Pi.
#   http://botpi.local:8080/           index page
#   http://botpi.local:8080/stream     MJPEG stream (browser, VLC, OBS, ffmpeg)
#   http://botpi.local:8080/snapshot   one JPEG
#   http://botpi.local:8080/state      JSON: resolution, fps, clients
# No authentication: anyone on the LAN or wg-countr can watch.
{ ... }:
{
  flake.modules.nixos.camera = { lib, pkgs, ... }: {
    # v4l2-ctl: camera controls (exposure, focus, white balance)
    environment.systemPackages = [ pkgs.v4l-utils ];

    services.ustreamer = {
      enable = true;
      # Socket activation: µStreamer (and the camera, and its light) only runs
      # while someone is watching. The first request starts it (~1-2 s); it
      # exits 30 s after the last client/request (the module's default is 300).
      autoStart = false;
      device = "/dev/video0";
      listenAddress = "0.0.0.0:8080";
      extraArgs = lib.mkMerge [
        [
          "--format=MJPEG"
          "--encoder=HW"
          "--resolution=1920x1080"
          "--desired-fps=30"
          # keep serving (a "no signal" frame) while the camera is unplugged
          "--persistent"
        ]
        # after the module's --exit-on-no-clients=300, so this one wins
        (lib.mkAfter [ "--exit-on-no-clients=30" ])
      ];
    };
    networking.firewall.allowedTCPPorts = [ 8080 ];

    # The C920 ships with exposure_dynamic_framerate on, which halves the frame
    # rate (15-24 fps) in indoor light for longer exposures. Off, it holds
    # 30 fps; measured brightness only dropped 31% -> 28%. Applied whenever
    # the camera appears (boot or replug).
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="video4linux", ATTRS{idVendor}=="046d", ATTRS{idProduct}=="082d", ATTR{index}=="0", RUN+="${pkgs.v4l-utils}/bin/v4l2-ctl -d $devnode -c exposure_dynamic_framerate=0"
    '';

    # v4l2-ctl etc. without sudo
    users.users.botpi.extraGroups = [ "video" ];
  };
}
