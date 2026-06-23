{ config
, pkgs
, lib
, ...
}:
{

  services.prowlarr = {
    enable = true;
    openFirewall = false;
  };

  services.radarr = {
    enable = true;
    group = "servarr"; 
    openFirewall = false;
  };

  services.sonarr = {
    enable = true;
    group = "servarr"; 
    openFirewall = false;
  };
  
  services.lidarr = {
    enable = true;
    group = "servarr"; 
    openFirewall = false;
  };

  services.sabnzbd = {
    enable = true;
    group = "servarr"; 
    settings.misc.host = "100.64.0.*";
    allowConfigWrite = true;
    openFirewall = false;
  };
  
  services.transmission = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    package = pkgs.transmission_4;
    webHome = pkgs.flood-for-transmission;
    settings = {
      incomplete-dir = "/mnt/media/downloads/.incomplete/";
      download-dir = "/mnt/media/downloads/torrents";
      rpc-bind-address = "100.64.0.*";
      rpc-host-whitelist = "maison.vlpnet.hs.766c70.com";
      rpc-whitelist = "127.0.0.1,100.64.0.*";
    };
  };
  
  services.seerr = {
    enable = true;
    openFirewall = false;
  };

  services.jellyfin = {
    enable = true;
    openFirewall = false;
  };

  services.cross-seed = {
    enable = true;
    group = "servarr";
    useGenConfigDefaults = true;
    settingsFile = config.age.secrets.cross_seed.path;
    settings = {
      linkDirs = [ "/mnt/media/downloads/torrents" ];
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc"];
    };
  };
  
  systemd.services.transmission = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };

  systemd.services.sabnzbd = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.prowlarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.cross-seed = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.radarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.lidarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };

  systemd.services.sonarr = {
    serviceConfig = {
      BindPaths = lib.mkAfter [ "/mnt/media/" ];
    };
  };
  
  systemd.services.seerr = {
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

}
