{ config
, pkgs
, ...
}:
{
  systemd.tmpfiles.rules = [
    "d /mnt/media 0771 vlp servarr - -"
    "d /mnt/data 0775 vlp syncthing - -"
    "d /mnt/pictures 0775 vlp immich - -"
    "d /mnt/share 0775 vlp users - -"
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
}
