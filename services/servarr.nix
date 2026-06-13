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
      rpc-whitelist = "127.0.0.1,100.64.0.*";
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

}
