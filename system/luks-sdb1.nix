{ config, pkgs, lib, ... }:
let
  luksDevice = "/dev/disk/by-uuid/d00a2a82-1f57-4f4b-8819-97af0734638c";
in
{
  systemd.tmpfiles.rules = [
    "d /home/vlp/backup 0750 vlp vlp - -"
  ];

  systemd.services.luks-sdb1-unlock = {
    description = "Unlock LUKS encrypted disk on sdb1";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    before = [ "home-vlp-backup.mount" ];
    unitConfig = {
      ConditionPathExists = config.age.secrets.luks_sdb1.path;
    };
    onFailure = [ "backup-failure-notification@%n.service" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "root";
      Group = "root";
    };

    script = ''
      if [ ! -b ${luksDevice} ]; then
        echo "LUKS backup disk absent, boot will continue without it"
        exit 0
      fi

      if [ -b /dev/mapper/luks-sdb1 ]; then
        echo "LUKS device already unlocked"
        exit 0
      fi

      echo "Unlocking LUKS device on ${luksDevice}"
      ${pkgs.cryptsetup}/bin/cryptsetup luksOpen ${luksDevice} luks-sdb1 \
        --key-file ${config.age.secrets.luks_sdb1.path} || {
        echo "Failed to unlock LUKS device: key rejected, disk not flagged, mail sent"
        exit 1
      }

      echo "LUKS device unlocked successfully"
    '';
  };

  fileSystems."/home/vlp/backup" = {
    device = "/dev/mapper/luks-sdb1";
    fsType = "ext4";
    options = [ "nofail" ];
  };

  systemd.services.luks-sdb1-fixperms = {
    description = "Fix permissions on LUKS backup mount point";
    wantedBy = [ "multi-user.target" ];
    after = [ "home-vlp-backup.mount" ];
    wants = [ "home-vlp-backup.mount" ];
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
