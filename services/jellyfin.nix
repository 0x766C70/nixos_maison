{ config
, pkgs
, lib
, ...
}:
{
  services.jellyfin = {
    enable = true;
    # Firewall rules are managed in firewall.nix (tailscale0 port 8096)
    openFirewall = false;
  };

  # Add the dedicated jellyfin system user to video/render groups so that
  # the iHD VA-API driver can open /dev/dri/renderD* for hardware transcoding.
  users.users.jellyfin = {
    extraGroups = [ "video" "render" ];
  };

  # Bind-mount the media library into the jellyfin service sandbox,
  # mirroring the pattern used in servarr.nix.
  systemd.services.jellyfin = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media" ];
    };
  };

  # jellyfin-web: web front-end (not bundled by the service module).
  # jellyfin-ffmpeg: hardware-accelerated transcoding via QSV/VA-API.
  environment.systemPackages = with pkgs; [
    jellyfin-web
    jellyfin-ffmpeg
  ];

  # Intel Iris Plus 655 (CoffeeLake, Gen 9.5) — use iHD driver (intel-media-driver).
  # The older i965 driver (vaapiIntel) does NOT support CoffeeLake properly.
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver # iHD — VA-API / QSV for CoffeeLake+
      vaapiVdpau         # VDPAU-over-VA-API bridge (covers VDPAU consumers)
      libvdpau-va-gl     # VDPAU backend that delegates to VA-API
    ];
  };
}
