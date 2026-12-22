{ inputs, ... }:
{
  services.immich = {
    enable = true;
    # The Android app auto-updated to 4.0.1 (upstream v4.0.1, released
    # 2026-12-21); its timeline API no longer matches a 3.4.2 server, so
    # photos don't render on mobile while the web UI works. Pull immich
    # 4.0.1 from the dedicated nixpkgs-immich input pinned in flake.nix
    # (nixos-unstable still ships 3.4.2). The module takes the matching
    # machine-learning package from package.passthru, and its postgres
    # setup SQL handles the pgvector -> vectorchord switch + reindex.
    # DB migrations run at service start; pre-migration pg_dump lives in
    # /home/vlp/backup/immich/ (daily auto dump + dedicated
    # immich-pre-migration-v4.sql.gz). Drop the override when 26.05 or
    # nixos-unstable catches up.
    package = inputs.nixpkgs-immich.legacyPackages.x86_64-linux.immich;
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
