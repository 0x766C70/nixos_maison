{ config
, pkgs
, ...
}:
let
  # Mountpoints are local directories owned per the service-group
  # doctrine; the exports come from the NAS at 192.168.1.10.
  nfsOptions = [
    # NFSv3 pinned: the whole uid/gid and ACL strategy is built on
    # v3 sec=sys semantics (the NAS only honors the primary GID).
    # Version auto-negotiation would silently change the mapping if
    # the NAS ever offered v4 - failing loudly is preferable.
    "nfsvers=3"
    # Mount on first access, release after 10 minutes idle. Services
    # that need the export use BindPaths, which orders them after the
    # automount unit instead of pulling the mount in permanently.
    "x-systemd.automount"
    "noauto"
    "x-systemd.idle-timeout=600"
    # When the NAS is down, bound the blocked mount attempt: access
    # fails after 15s instead of hanging through mount.nfs retries,
    # consistent with the fail-fast NAS-down behavior elsewhere.
    "x-systemd.mount-timeout=15"
  ];
in
{
  systemd.tmpfiles.rules = [
    "d /mnt/media 0771 vlp servarr - -"
    "d /mnt/data 0775 vlp syncthing - -"
    "d /mnt/pictures 0775 vlp immich - -"
    "d /mnt/share 0775 vlp users - -"
    # /mnt/cctv has no tmpfiles rule here: its mountpoint dir ownership is
    # owned by system/frigate-backup-receive.nix (0750 vlp vlp + subdirs).
  ];

  fileSystems."/mnt/media" = {
    device = "192.168.1.10:/data/media";
    fsType = "nfs";
    options = nfsOptions;
  };
  fileSystems."/mnt/data" = {
    device = "192.168.1.10:/data/data";
    fsType = "nfs";
    options = nfsOptions;
  };
  fileSystems."/mnt/pictures" = {
    device = "192.168.1.10:/data/pictures";
    fsType = "nfs";
    options = nfsOptions;
  };
  fileSystems."/mnt/cctv" = {
    device = "192.168.1.10:/data/cctv";
    fsType = "nfs";
    options = nfsOptions;
  };
}
