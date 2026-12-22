{ inputs, ... }:
{
  services.immich = {
    enable = true;
    # The Android app moved to 4.0.0, whose upload DTO the 26.05 pin
    # (immich 2.7.5) rejects with HTTP 400 (app 3.4.2 still got 201 - see
    # the caddy access log for pictures.766c70.com). Pull immich from
    # nixpkgs-unstable (3.4.3) like vaultwarden/maintainerr do; drop this
    # override when 26.05 catches up. DB migrations run at service start;
    # pre-migration pg_dump lives in /home/vlp/backup/immich/ (daily auto
    # dump + dedicated immich-pre-migration-v4.sql.gz).
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.immich;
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
