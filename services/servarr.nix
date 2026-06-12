{ config
, pkgs
, lib
, ...
}:
{
  services.transmission = {
    enable = true;
    package = pkgs.transmission_4;
    webHome = pkgs.flood-for-transmission;
    settings = {
      incomplete-dir = "/mnt/media/downloads/.incomplete/";
      download-dir = "/mnt/media/downloads/torrents";
      rpc-bind-address = "100.64.0.*";
      rpc-host-whitelist = "maison.vlpnet.hs.766c70.com";
      rpc-whitelist = "127.0.0.1,100.64.0.4,100.64.0.7,100.64.0.1,100.64.0.10,100.64.0.3";
    };
  };

  services.sabnzbd = {
    enable = true;
    user = "sabnzbd";
    group = "users";
    settings.misc.host = "100.64.0.*";
    allowConfigWrite = true;
  };

  services.prowlarr = {
    enable = true;
  };

  services.radarr = {
    enable = true;
  };

  services.sonarr = {
    enable = true;
  };
  
  services.seerr = {
    enable = true;
  };

  services.jellyfin = {
    enable = true;
    openFirewall = false;
  };

  services.cross-seed = {
    enable = true;
    useGenConfigDefaults = true;
    settings = {
      linkDirs = [ "/mnt/media/downloads/torrents" ];
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc"];
      torznab = [
        "http://maison.vlpnet.hs.766c70.com:9696/3/api?apikey=574de5b24a63bffea617e6f32a30c59cf04d37623f34b1e032637cc025616b7f"
        "http://maison.vlpnet.hs.766c70.com:9696/5/api?apikey=94b7a2efcf01b7d90788bdea9caef7a1"
        "http://maison.vlpnet.hs.766c70.com:9696/7/api?apikey=tr4k_e50c2eedac21f9193ccc8a447c1d7c0dc72de5fe9eedaa7a76639fa274e9b719"
      ];
      radarr = [ "http://maison.vlpnet.hs.766c70.com:7878?apikey=a190080beecd41078b306dabd32f6e95" ];
      sonarr = [ "http://maison.vlpnet.hs.766c70.com:8989?apikey=ac2fa9c6aa3a444a852555c562c0243f" ];
    };
  };
  
  systemd.services.transmission = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };

  systemd.services.radarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.sonarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.jellyfin = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media" ];
    };
  };

  # jellyfin-web: web front-end (not bundled by the service module).
  # jellyfin-ffmpeg: hardware-accelerated transcoding via QSV/VA-API.
  environment.systemPackages = with pkgs; [
    jellyfin-web
    jellyfin-ffmpeg
  ];

  # Intel Iris Plus 655 (CoffeeLake, Gen 9.5) — use iHD driver (intel-media-driver).
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver # iHD — VA-API / QSV for CoffeeLake+
      libva-vdpau-driver # VDPAU-over-VA-API bridge (covers VDPAU consumers)
      libvdpau-va-gl     # VDPAU backend that delegates to VA-API
    ];
  };
  
}
