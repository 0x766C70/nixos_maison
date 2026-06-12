{ config
, pkgs
, ...
}:
{
  systemd.tmpfiles.rules = [
    "d /mnt/media 0775 vlp transmission - -"
  ];

  fileSystems."/mnt/media" = {
    device = "192.168.1.10:/data/media";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
  fileSystems."/var/lib/nextcloud/data" = {
    device = "192.168.1.10:/data/nextcloud";
    fsType = "nfs";
    options = [ "x-systemd.automount" "noauto" "x-systemd.idle-timeout=600" ];
  };
}
