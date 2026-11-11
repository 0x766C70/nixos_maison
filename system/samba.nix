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
  };

  services.samba-wsdd = {
    enable = true;
    # Discovery only matters on the LAN: the module's openFirewall=true
    # would expose 5357/tcp and 3702/udp on ALL interfaces (including
    # the Incus container bridge and the FDN VPN public IP). The ports
    # are scoped to eno1 in system/firewall.nix instead.
    openFirewall = false;
  };

}
