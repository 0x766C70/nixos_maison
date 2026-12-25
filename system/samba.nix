{ config
, pkgs
, ...
}:
{

  services.samba = {
    enable = true;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "smbnix";
        "netbios name" = "smbnix";
        "security" = "user";
        "hosts allow" = "192.168.1. 192.168.2. 100.64.0. 127.0.0.1 localhost";
        "hosts deny" = "0.0.0.0/0";
        "guest account" = "nobody";
        "map to guest" = "bad user";
        "smb ports" = "445";
      };
      "Music" = {
        "path" = "/mnt/media/library/audio/";
        "browseable" = "yes";
        "read only" = "yes";
        "guest ok" = "yes";
      };
      "Share" = {
        "path" = "/mnt/share";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "yes";
      };
    };
    nmbd.enable = false;
  };

  services.samba-wsdd = {
    enable = true;
    openFirewall = false;
  };

}
