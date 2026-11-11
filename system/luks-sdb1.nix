{ config, pkgs, lib, ... }:
let
  # By-uuid reference: /dev/sdb1 shifts to another letter if disks or
  # SATA ports change; the partition UUID does not. Skips gracefully
  # (exit 0) when the disk is absent, like before.
  luksDevice = "/dev/disk/by-uuid/d00a2a82-1f57-4f4b-8819-97af0734638c";
in
{
  # Create mount point for the LUKS encrypted disk
  systemd.tmpfiles.rules = [
    "d /home/vlp/backup 0750 vlp vlp - -"
  ];

  # Systemd service to unlock LUKS disk at boot
  # This runs after agenix secrets are available on the root filesystem
  # (agenix decrypts during activation, hence the ConditionPathExists
  # guard rather than an After= ordering).
  systemd.services.luks-sdb1-unlock = {
    description = "Unlock LUKS encrypted disk on sdb1";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    # Order explicitly before the mount that consumes the mapper device
    # (the old value referenced a stale mnt-encrypted.mount that
    # stopped existing when the mount moved to /home/vlp/backup).
    before = [ "home-vlp-backup.mount" ];
    # Require that the secret file exists before running
    unitConfig = {
      ConditionPathExists = config.age.secrets.luks_sdb1.path;
    };
    # A present-but-unopenable disk is an alert, not a silent skip:
    # route the failure to the tested mail chain (system/timers.nix).
    onFailure = [ "backup-failure-notification@%n.service" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "root";
      Group = "root";
    };

    script = ''
      # Check if device exists
      if [ ! -b ${luksDevice} ]; then
        echo "LUKS backup disk absent, boot will continue without it"
        exit 0
      fi

      # Check if already unlocked
      if [ -b /dev/mapper/luks-sdb1 ]; then
        echo "LUKS device already unlocked"
        exit 0
      fi

      # Unlock the LUKS device using the password from agenix
      echo "Unlocking LUKS device on ${luksDevice}"
      ${pkgs.cryptsetup}/bin/cryptsetup luksOpen ${luksDevice} luks-sdb1 \
        --key-file ${config.age.secrets.luks_sdb1.path} || {
        echo "Failed to unlock LUKS device: key rejected, disk not flagged, mail sent"
        exit 1
      }

      echo "LUKS device unlocked successfully"
    '';
  };

  # Mount the unlocked LUKS device
  fileSystems."/home/vlp/backup" = {
    device = "/dev/mapper/luks-sdb1";
    fsType = "ext4";
    # nofail allows boot to continue if disk is not available; the
    # backup jobs double-check with mountpoint(8) and abort loudly.
    options = [ "nofail" ];
  };

  # Fix ownership on the backup MOUNT ROOT after mounting: the ext4
  # root is owned by root, and vlp needs to traverse it. Deliberately
  # NOT recursive anymore: the backup jobs chown their own subtrees
  # with meaningful owners (syncthing, immich, radicale...), and a
  # chown/chmod -R walked 1.7 GB of the backup disk at every boot,
  # flattening those owners and the file modes in the process.
  systemd.services.luks-sdb1-fixperms = {
    description = "Fix permissions on LUKS backup mount point";
    wantedBy = [ "multi-user.target" ];
    after = [ "home-vlp-backup.mount" ];
    wants = [ "home-vlp-backup.mount" ];
    # Only run when the disk is actually mounted; skip gracefully otherwise
    unitConfig.ConditionPathIsMountPoint = "/home/vlp/backup";

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "root";
      Group = "root";
    };

    script = ''
      chown vlp:users /home/vlp/backup
      chmod 0750 /home/vlp/backup
    '';
  };
}
