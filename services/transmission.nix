{ config
, pkgs
, lib
, ...
}:
{
  services.transmission = {
    enable = true;
    openRPCPort = true;
    package = pkgs.transmission_4;
    webHome = pkgs.flood-for-transmission;
    settings = {
      incomplete-dir = "/mnt/media/downloads/.incomplete/";
      download-dir = "/mnt/media/downloads/torrents";
      rpc-bind-address = "0.0.0.0";
      rpc-host-whitelist = "maison.vlpnet.hs.766c70.com";
      rpc-whitelist = "127.0.0.1,100.64.0.4,100.64.0.7,100.64.0.1,100.64.0.10,100.64.0.3";
    };
  };

  services.prowlarr = {
    enable = true;
    openFirewall = true;
  };

  services.radarr = {
    enable = true;
    openFirewall = true;
  };

  services.sonarr = {
    enable = true;
    openFirewall = true;
  };
  
  services.seerr = {
    enable = true;
    openFirewall = true;
  };

  services.cross-seed = {
    enable = true;
    useGenConfigDefaults = true;
    settings = {
      linkDirs = [ "/mnt/media/downloads/torrents" ];
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc "];
      torznab = [ "http://maison.vlpnet.hs.766c70.com:9696/3/api?apikey=342c7ffe75714d80abbd6d1132931631" "http://maison.vlpnet.hs.766c70.com:9696/5/api?apikey=342c7ffe75714d80abbd6d1132931631"];
      radarr = [ "http://maison.vlpnet.hs.766c70.com:7878?apikey=a190080beecd41078b306dabd32f6e95" ];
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
  
}
