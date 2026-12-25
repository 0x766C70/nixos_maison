{ ... }:
let

  publicTCPPorts = [
    1337 # SSH
  ];

  vpnTCPPorts = [
    1883 # Mosquitto
    51413 # Transmission
  ];
  vpnUDPPorts = [
    51413 # Transmission
  ];

  localTCPPorts = [
    445 # samba
    8096 # jellyfin
    5055 # seerr
    5357 # wsdd
    22000 # syncthing
  ];
  localUDPPorts = [
    3702 # wsdd
    21027 # syncthing
    22000 # syncthing
  ];

  tailscaleTCPPorts = [
    80 # Caddy HTTP
    443 # Caddy HTTPS
    445 # samba
    2283 # immich
    1883 # Mosquitto
    2586 # ntfy
    5055 # seerr
    5232 # radicale
    6246 # maintainerr
    7878 # radarr
    8085 # SABnzbd
    8096 # jellyfin
    8097 # fileshare
    8123 # home-assistant
    8222 # vaultwarden
    8384 # syncthing
    8686 # lidarr
    8989 # sonarr
    9091 # transmission
    9696 # prowlarr
    11011 # cleanuparr
    1883 # mosquitto
    22000 # syncthing
    64738 # Murmur
  ];
  tailscaleUDPPorts = [
    22000 # syncthing
    64738 # Murmur
  ];

in
{
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    checkReversePath = "loose";
    allowedTCPPorts = publicTCPPorts;
    interfaces.tun0 = {
      allowedTCPPorts = vpnTCPPorts;
      allowedUDPPorts = vpnUDPPorts;
    };
    interfaces.tailscale0 = {
      allowedTCPPorts = tailscaleTCPPorts;
      allowedUDPPorts = tailscaleUDPPorts;
    };
    interfaces.eno1 = {
      allowedTCPPorts = localTCPPorts;
      allowedUDPPorts = localUDPPorts;
    };
  };
}
