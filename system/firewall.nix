{ ... }:
let
  # ---------------------------------------------------------------------------
  # DOCTRINE D'ACCES (validee nov. 2026 - voir audit/firewall)
  #
  # - Un service sans usage direct exterieur ecoute explicitement sur
  #   127.0.0.1 ou l'IP Tailscale (double barriere bind + firewall) :
  #   etherpad, filebrowser, ntfy, miniflux sur 127.0.0.1; radicale et
  #   l'interface syncthing sur 100.64.0.14.
  # - Les services multi-acces (arr, jellyfin, immich, transmission,
  #   sabnzbd, home-assistant, murmur, mosquitto) ne peuvent specifier
  #   qu'une seule adresse de bind: 0.0.0.0 + ouverture PAR INTERFACE.
  # - NE JAMAIS ouvrir un port globalement (allowedTCPPorts/UDPPorts au
  #   niveau racine, ou un module avec openFirewall=true) sauf acces
  #   public deliberement voulu: les ouvertures globales fuitent aussi
  #   sur incusbr1 (le bridge des conteneurs Incus) et sur l'IP publique
  #   l'adresse publique du VPN FDN.
  # - Inutile de binder un service sur l'IP Tailscale fixe : le bind
  #   echoue au demarrage si tailscaled n'a pas encore attribue l'IP
  #   (voir l'incident "100.64.0.*"); preferer 0.0.0.0 + firewall.
  # - Une interface non listee ci-dessous est bloquee par defaut: c'est
  #   la barriere principale pour tout nouveau bridge/conteneur.
  # ---------------------------------------------------------------------------

  # Ports exposed on ALL interfaces (also incusbr1 and the FDN VPN
  # public IP) - keep strictly minimal.
  publicTCPPorts = [
    1337 # SSH - public par design (cles uniquement, fail2ban actif)
  ];

  # Ports accessible only via OpenVPN tunnel (tun0). No 80/443 anymore:
  # every web vhost is served through proxy-766c70, which forwards over
  # the tailnet (see tailscaleTCPPorts) - no DNS name points at the public
  # IP anymore, and ACME is DNS-01, so HTTP-01 needs no inbound 80.
  vpnTCPPorts = [
    1883 # Mosquitto (pour HA azul)
    51413 # Transmission (pairs)
    64738 # Murmur
  ];
  vpnUDPPorts = [
    51413 # Transmission (uTP/pairs)
    64738 # Murmur
  ];

  # Ports accessible only via Local (eno1)
  localTCPPorts = [
    445 # samba
    8096 # jellyfin pour acces mipad et Switch
    5055 # seerr pour le mipad
    5357 # wsdd - decouverte Windows des partages samba
    22000 # syncthing - sync directe LAN
  ];
  localUDPPorts = [
    3702 # wsdd - decouverte Windows (WS-Discovery multicast)
    21027 # syncthing - annonce locale
    22000 # syncthing - sync directe LAN (quic/uTP)
  ];

  # Ports accessible only via Tailscale (tailscale0)
  tailscaleTCPPorts = [
    80 # Caddy HTTP (forwarded by proxy-766c70)
    443 # Caddy HTTPS (forwarded by proxy-766c70)
    8123 # home-assistant — proxy-766c70 forwards maison.766c70.com to 100.64.0.14:8123
    445 # samba
    2283 # immich
    2586 # ntfy
    5055 # seerr
    5232 # radicale
    6246 # maintainerr
    7878 # radarr
    8085 # SABnzbd
    8096 # jellyfin
    8097 # fileshare
    8123 # home-assistant (internal_url LAN)
    8222 # vaultwarden (http, clients still use the https domain)
    8384 # syncthing (GUI)
    8686 # lidarr
    8989 # sonarr
    9091 # transmission
    9696 # prowlarr
    11011 # cleanuparr
    1883 # mosquitto — pour frigate sur azul (user frigate, ACL frigate/#)
    22000 # syncthing - sync directe Tailscale
  ];
  tailscaleUDPPorts = [
    22000 # syncthing - sync directe Tailscale (quic/uTP)
  ];

in
{
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    # Required for correct routing of VPN (OpenVPN/Tailscale) traffic
    # with nftables: strict breaks the VPN asymmetry, false disables
    # anti-spoofing entirely.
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
