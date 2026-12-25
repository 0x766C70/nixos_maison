{ config
, pkgs
, lib
, inputs
, pkgsUnstable
, ...
}:

let
  mediaServices = [
    "sabnzbd"
    "transmission"
    "radarr"
    "sonarr"
    "lidarr"
    "cross-seed"
    "cleanuparr"
    "jellyfin"
  ];
in
{

  services.prowlarr = {
    enable = true;
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.prowlarr;
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.radarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.radarr;
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.sonarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.sonarr;
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.lidarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.lidarr;
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.sabnzbd = {
    enable = true;
    group = "servarr";
    configFile = null;
    allowConfigWrite = true;
    settings = {
      misc = {
        host = "0.0.0.0";
        port = 8085;
        inet_exposure = "api+web (auth needed)";
      };
    };
    openFirewall = false;
    package = pkgsUnstable.sabnzbd;
  };

  services.transmission = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.transmission_4;
    webHome = pkgs.runCommand "flood-for-transmission-webhome" { } ''
      cp -r ${pkgs.flood-for-transmission} $out
      chmod -R u+w $out
      install -m 0644 $out/config.json.defaults $out/config.json
    '';
    settings = {
      incomplete-dir = "/mnt/media/downloads/.incomplete/";
      download-dir = "/mnt/media/downloads/torrents";
      rpc-bind-address = "0.0.0.0";
      rpc-host-whitelist = "maison.vlpnet.hs.766c70.com";
      rpc-whitelist = "127.0.0.1,100.64.0.*";
      port-forwarding-enabled = false;
    };
  };

  networking.nftables.tables.transmission-lock = {
    family = "inet";
    content = ''
      chain output {
        type filter hook output priority filter; policy accept;
        meta skuid ${toString config.users.users.transmission.uid} oifname != { "lo", "tun0", "tailscale0" } counter drop comment "transmission kill-switch: VPN only"
      }
    '';
  };

  services.seerr = {
    enable = true;
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.seerr;
  };

  services.jellyfin = {
    enable = true;
    openFirewall = false;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.jellyfin;
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/jellyfin/data/playlists 0750 jellyfin jellyfin -"
    "f /var/lib/jellyfin/data/playlists/.keep 0640 jellyfin jellyfin - -"
  ];

  services.cross-seed = {
    enable = true;
    group = "servarr";
    useGenConfigDefaults = true;
    settingsFile = config.age.secrets.cross_seed.path;
    settings = {
      linkDirs = [ "/mnt/media/downloads/torrents" ];
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc" ];
    };
  };

  systemd.services = lib.genAttrs mediaServices (name: {
    serviceConfig.BindPaths = lib.mkAfter [ "/mnt/media" ];
  }) // {
    jellyfin.environment.HOME = config.services.jellyfin.dataDir;
    sabnzbd.serviceConfig.UMask = lib.mkForce "0007";
  };

  environment.systemPackages = with pkgs; [
    jellyfin-web
    jellyfin-ffmpeg
  ];

}
