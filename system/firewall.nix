{ ... }:
let
  # Ports exposed on all interfaces
  publicTCPPorts = [
    1337 # SSH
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
    445 # samba
    8096 # jellyfin pour acces mipad et Switch
    5055 # seerr pour le mipad
  ];

  # Ports accessible only via Tailscale (tailscale0)
  tailscaleTCPPorts = [
    445 # samba
    2283 # immich
    2586 # ntfy
    5055 # seerr
    5232 # radicale
    7878 # radarr
    8085 # SABnzbd
    8096 # jellyfin
    8686 # lidarr
    8989 # sonarr
    9091 # transmission
    9696 # prowlarr
    8384 # syncthing
  ];

in
{
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    # Required for correct routing of VPN (OpenVPN/Tailscale) traffic with nftables
    checkReversePath = "loose";
    allowedTCPPorts = publicTCPPorts;
    interfaces."tun0" = {
      allowedTCPPorts = vpnTCPPorts;
      allowedUDPPorts = vpnUDPPorts;
    };
    interfaces."tailscale0" = {
      allowedTCPPorts = tailscaleTCPPorts;
      # Murmur voice (clients fall back to TCP without it)
      allowedUDPPorts = [ 64738 ];
    };
    interfaces."eno1".allowedTCPPorts = localPorts;
  };
}
