{ ... }:
let
  # Ports exposed on all interfaces
  publicTCPPorts = [
    1337 # SSH
  ];
  # Ports exposed on all interfaces
  publicUDPPorts = [
    64738 # Murmur
  ];

  # Ports accessible only via OpenVPN tunnel (tun0)
  vpnTCPPorts = [
    80 # Caddy HTTP
    443 # Caddy HTTPS
    1883 # Mosquitto
    51413 # Transmission
    64738 # Murmur
  ];
  vpnUDPPorts = [
    64738 # Murmur
  ];

  # Ports accessible only via Local (eno1)
  localPorts = [
    445 # Samba
    8096 # Jellyfin 4 switch
  ];
  
  # Ports accessible only via Tailscale (tailscale0)
  tailscaleTCPPorts = [
    445  # Samba
    2283 # immich
    2586 # ntfy
    5055 # Seerr
    5232 # radicale
    64738 # Murmur
    7878 # Radarr
    8085 # SABnzbd
    8096 # Jellyfin
    8686 # Lidarr
    8989 # Sonarr
    9091 # Transmission
    9696 # Prowlarr
    8384 # Syncthing
  ];

  tailscaleUDPPorts = [
    64738 # Murmur
  ];
in
{
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    # Required for correct routing of VPN (OpenVPN/Tailscale) traffic with nftables
    checkReversePath = "loose";
    allowedTCPPorts = publicTCPPorts;
    allowedUDPPorts = publicUDPPorts;
    interfaces."tun0" = {
      allowedTCPPorts = vpnTCPPorts;
      allowedUDPPorts = vpnUDPPorts;
    };
    interfaces."tailscale0" = {
      allowedTCPPorts = tailscaleTCPPorts;
      allowedUDPPorts = tailscaleUDPPorts;
    };
    interfaces."eno1".allowedTCPPorts = localPorts;
  };
}
