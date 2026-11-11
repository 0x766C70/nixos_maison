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
        # Application-layer barrier on top of the interface firewall: a
        # connection that does not come from the LAN or the tailnet is
        # refused by smbd itself, whatever interface it arrived on (the
        # FDN VPN public IP, the Incus bridge...). Binding to the tailscale
        # IP instead would break smbd at boot when tailscaled has not
        # assigned the address yet - same pitfall documented in
        # system/firewall.nix.
        "hosts allow" = "192.168.1. 192.168.2. 100.64.0. 127.0.0.1 localhost";
        "hosts deny" = "0.0.0.0/0";
        # A guest (unknown username, "map to guest = bad user") maps to
        # nobody: Music is readable (intended), Share is readable but
        # NOT writable (nobody has no write permission on /mnt/share).
        # Authenticated users keep full write access to Share.
        "guest account" = "nobody";
        "map to guest" = "bad user";
        # Only the modern SMB port. The legacy 139/NetBIOS listener is
        # never reachable anyway (the firewall only opens 445 on eno1
        # and tailscale0), so drop it at the source.
        "smb ports" = "445";
      };
      "Music" = {
        # Sonos speakers on the LAN stream the music library from here,
        # connecting anonymously over port 445 (SMB2). That is why the
        # share is guest-readable and read-only: "guest ok" maps the
        # speaker to nobody, and nobody never has write access anywhere.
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
    # nmbd answers NetBIOS name requests, but its ports (137-138) are
    # not open in system/firewall.nix, so the service has been running
    # uselessly since the firewall audit. Discovery is handled by wsdd.
    nmbd.enable = false;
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
