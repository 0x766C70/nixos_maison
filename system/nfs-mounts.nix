{ config
, pkgs
, ...
}:
{
  systemd.tmpfiles.rules = [
    "d /mnt/media 0775 vlp servarr - -"
    "d /mnt/data 0775 vlp vlp - -"
    "d /mnt/pictures 0775 vlp vlp - -"
  ];

  fileSystems."/mnt/media" = {
    device = "192.168.1.10:/data/media";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
  fileSystems."/mnt/data" = {
    device = "192.168.1.10:/data/data";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
  fileSystems."/mnt/pictures" = {
    device = "192.168.1.10:/data/pictures";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
  fileSystems."/var/lib/nextcloud/data" = {
    device = "192.168.1.10:/data/nextcloud";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
}
