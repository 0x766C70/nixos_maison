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

  services.cross-seed = {
    enable = true;
    useGenConfigDefaults = true;
    settings = {
      linkDirs = [ "/mnt/media/downloads/torrents" ];
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc"];
    };
    # API keys for torznab indexers, radarr, and sonarr are stored in the
    # agenix-managed secret to keep them off the Nix store.
    settingsFile = config.age.secrets.cross_seed.path;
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
  
}
