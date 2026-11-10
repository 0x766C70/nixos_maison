{ config
, pkgs
, lib
, ...
}:

let
  # Services that read or write the media library on the NAS (NFS mount at
  # /mnt/media). Binding the mount into the unit adds a systemd mount
  # dependency, so these services wait for the NFS export and won't start
  # without it. Prowlarr and Seerr never touch media files, so they are
  # intentionally excluded and stay usable even when the NAS is down.
  mediaServices = [
    "sabnzbd"
    "transmission"
    "radarr"
    "sonarr"
    "lidarr"
    "cross-seed"
    "jellyfin"
  ];
in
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
    # Fully declarative configuration. With the legacy default
    # (stateVersion < 26.05), sabnzbd pointed at /var/lib/sabnzbd/sabnzbd.ini
    # and silently ignored `settings`. Here the values in `settings` are
    # merged on every start with the ini that SABnzbd maintains itself, so
    # existing servers and credentials survive, and the settings below win.
    configFile = null;
    allowConfigWrite = true;
    settings = {
      misc = {
        # Reachable by Radarr/Sonarr over localhost and by clients through
        # Tailscale; the firewall restricts the port to the tailscale0
        # interface.
        host = "0.0.0.0";
        # Keep the historical port: 8080 is taken by Miniflux on
        # 127.0.0.1 and SABnzbd exits with EADDRINUSE on startup.
        port = 8085;
        # api and web UI are reachable from remote IPs, but always require
        # the configured login.
        inet_exposure = "api+web (auth needed)";
      };
    };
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
      # "100.64.0.*" was not a valid bind address: transmission silently
      # ignored it and listened on all interfaces anyway. Make that
      # explicit — the RPC must be reachable both from localhost (cross-seed)
      # and through Tailscale (web UI) — and rely on the rpc whitelist plus
      # the firewall for access control.
      rpc-bind-address = "0.0.0.0";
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
      torrentClients = [ "transmission:http://localhost:9091/transmission/rpc" ];
    };
  };

  systemd.services = lib.genAttrs mediaServices (name: {
    serviceConfig.BindPaths = lib.mkAfter [ "/mnt/media" ];
  });

  environment.systemPackages = with pkgs; [
    jellyfin-web
    jellyfin-ffmpeg
  ];

}
