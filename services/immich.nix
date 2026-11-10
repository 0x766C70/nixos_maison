{ ... }:
{
  services.immich = {
    enable = true;
    port = 2283;
    # Listens on all interfaces so both Caddy (localhost) and Tailscale
    # clients can reach it; the firewall restricts 2283 to the tailscale0
    # interface.
    host = "0.0.0.0";
    # Restrict device access to the DRM nodes used for VA-API/QSV
    # transcoding. The previous value (null) meant unrestricted access to
    # every device on the host, raw disks included. "char-drm" matches all
    # nodes of the drm device group (/dev/dri/card*, /dev/dri/renderD*),
    # current and future ones.
    accelerationDevices = [ "char-drm" ];
    mediaLocation = "/mnt/pictures";
  };

  # Immich stores media on the NAS (NFS automount at /mnt/pictures). Bind
  # the mount into the unit so immich-server waits for the NFS export and
  # cannot silently write to the local mountpoint directory while the NAS
  # is unreachable. The machine-learning service only touches its cache
  # and does not need the mount.
  systemd.services.immich-server.serviceConfig.BindPaths = [ "/mnt/pictures" ];
}
