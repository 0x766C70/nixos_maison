{ config
, pkgs
, ...
}:
{
  # Firewall configuration
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 80 443 1337 1883 ];
    # 80/443 caddy
    # 1337 ssh
    # 1883 mosquitto
    # 51413 torrent
    interfaces."tun0".allowedTCPPorts = [ 51413 ];
    interfaces."tun0".allowedUDPPorts = [ 51413 ];
    interfaces."tailscale0".allowedTCPPorts = [ 8096 9091 9696 7878 8989 5055 8085];
    # 9091 Transmission
    # 8085 SABnzDB
    # 8989 Sonarr
    # 7878 Radarr
    # 9696 Prowlarr
    # 5055 Seerr
    # 8096 Jellyfin
    };
}
