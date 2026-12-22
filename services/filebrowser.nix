{ lib
, inputs
, ...
}:
{
  services.filebrowser = {
    enable = true;
    # 2.63.23 from nixpkgs-unstable (26.05 pin ships 2.63.3); patch
    # releases. database.db under /var/lib/filebrowser is backed up by
    # backup_local. Drop the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.filebrowser;
    settings = {
      address = "127.0.0.1";
      port = 8097;
      # Read-only browsing and sharing of the media library; see the
      # BindReadOnlyPaths and tmpfiles overrides below, which together make
      # sure File Browser can never create or modify anything there.
      root = "/mnt/media/library";
      database = "/var/lib/filebrowser/database.db";
    };
  };

  # The NixOS module applies an unconditional tmpfiles rule that resets
  # settings.root to filebrowser:filebrowser 0700 on every boot, which
  # broke Jellyfin's access to the whole library (see the 2026-11-10
  # playback incident). Enforce the same ownership as the rest of
  # /mnt/media instead: only the servarr group needs to traverse it.
  systemd.tmpfiles.settings.filebrowser."/mnt/media/library".d = {
    user = lib.mkForce "vlp";
    group = lib.mkForce "servarr";
    mode = lib.mkForce "0771";
  };

  # NOTE on NFS access (2026-11-10 incident, kept for posterity): the NAS
  # (192.168.1.10) only honors the PRIMARY gid for sec=sys NFSv3 access
  # control; supplementary groups such as servarr are ignored server-side.
  # Services whose primary group is not servarr (filebrowser, jellyfin,
  # seerr) therefore cannot list the 0771 media directories via group
  # membership. Read access is granted instead with per-uid named ACLs
  # set on the NAS itself, e.g. from this machine:
  #   setfacl -m u:978:rX /mnt/media/library   # filebrowser
  #   setfacl -m u:990:rX /mnt/media           # jellyfin
  #   setfacl -m u:990:rX /mnt/media/library
  # These entries survive chmod/tmpfiles remodes (they only resize the
  # mask). rX grants read-only: no write bit anywhere.

  systemd.services.filebrowser.serviceConfig = {
    # File Browser is strictly a reader: bind the library read-only (this
    # also pulls in the NFS automount at unit start), and keep the whole
    # host read-only except the module-provided StateDirectory and
    # CacheDirectory used for the database and thumbnails.
    BindReadOnlyPaths = [ "/mnt/media/library" ];
    ProtectSystem = "strict";
    PrivateTmp = true;
    ProtectHome = true;
    ProtectClock = true;
    ProtectHostname = true;
    ProtectKernelLogs = true;
    ProtectProc = "invisible";
    RemoveIPC = true;
  };
}
