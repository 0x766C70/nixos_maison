{ config
, pkgs
, lib
, inputs
, pkgsUnstable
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
    "cleanuparr"
    "jellyfin"
  ];
in
{

  services.prowlarr = {
    enable = true;
    openFirewall = false;
    # The 26.05 pin ships prowlarr 2.3.5, whose bundled .NET runtime gets
    # its HTTP/2 connections killed by Cloudflare (c411.org) with
    # COMPRESSION_ERROR - indexer tests fail with "Unable to connect".
    # Pull prowlarr 3.x from nixpkgs-unstable (newer .NET) like
    # vaultwarden/maintainerr/immich do; drop this override when 26.05
    # catches up. DB migrations run at service start; config is backed
    # up by backup_servarr.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.prowlarr;
    # Hosts the UI is reached with: tailnet IP and MagicDNS FQDN (loopback
    # and the machine name are always allowed by the app itself). A concrete
    # list is required: the AllowedHostsCheck health check treats "*" the
    # same as empty and still warns. Maps to PROWLARR__SERVER__ALLOWEDHOSTS.
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.radarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    # Pull radarr 7.x from nixpkgs-unstable (26.05 pin ships 6.1.1), same
    # override pattern as prowlarr. Major version: DB migrations run at
    # service start; config is backed up by backup_servarr. Drop the
    # override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.radarr;
    # Same as prowlarr: RADARR__SERVER__ALLOWEDHOSTS
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.sonarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    # Pull sonarr 5.x from nixpkgs-unstable (26.05 pin ships 4.0.17), same
    # override pattern as prowlarr. Major version: DB migrations run at
    # service start; config is backed up by backup_servarr. Drop the
    # override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.sonarr;
    # Same as prowlarr: SONARR__SERVER__ALLOWEDHOSTS
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
  };

  services.lidarr = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    # Pull lidarr 3.1.6 from nixpkgs-unstable (26.05 pin ships 3.1.0), same
    # override pattern as prowlarr. Patch release, no migration expected;
    # config is backed up by backup_servarr.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.lidarr;
    # Same as prowlarr: LIDARR__SERVER__ALLOWEDHOSTS
    settings.server.allowedHosts = "100.64.0.14,maison.vlpnet.hs.766c70.com";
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
    # UMask 0007 (instead of the default 0022) so the directories/files
    # SABnzbd creates under /mnt/media/downloads (incl. .orphaned/sabnzbd_*)
    # stay group-writable for the servarr group: cleanuparr (also in
    # servarr) must be able to remove orphaned files there, and 755 dirs
    # made its orphan cleanup fail with UnauthorizedAccessException.
    systemd.services.sabnzbd.serviceConfig.UMask = lib.mkForce "0007";
    # Pull sabnzbd 5.1.3 from nixpkgs-unstable (26.05 pin ships 5.0.3).
    # Via pkgsUnstable (see flake.nix): sabnzbd wraps unrar, which is
    # unfree, so the input's default legacyPackages refuses it. Patch/
    # minor release; the ini under /var/lib/sabnzbd is backed up by
    # backup_servarr. Drop the override when 26.05 catches up.
    package = pkgsUnstable.sabnzbd;
  };

  services.transmission = {
    enable = true;
    group = "servarr";
    openFirewall = false;
    # Pull transmission 4.1.4 from nixpkgs-unstable (26.05 pin ships
    # 4.1.1), same override pattern as the other servarr packages. Patch
    # release, no migration; state is backed up by backup_servarr. Drop
    # the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.transmission_4;
    # flood ships config.json.defaults but no config.json, so the daemon
    # logs "Couldn't read '<webHome>/config.json'" on every start. Wrap the
    # package and materialize config.json from the shipped defaults.
    webHome = pkgs.runCommand "flood-for-transmission-webhome" { } ''
      cp -r ${pkgs.flood-for-transmission} $out
      chmod -R u+w $out
      install -m 0644 $out/config.json.defaults $out/config.json
    '';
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
      # The daemon default is true: transmission looks for a UPnP IGD (the
      # ISP box) and asks it to forward the peer port. Useless here — peers
      # must arrive through the VPN, and the firewall drops 51413 on eno1 —
      # and it would leave a NAT mapping on the box.
      port-forwarding-enabled = false;
    };
  };

  # Kill-switch: OpenVPN installs two /1 routes that shadow the LAN default
  # route, so tracker announces and peer traffic leave through tun0. If the
  # VPN goes down, those routes vanish and the traffic would silently fall
  # back to eno1, exposing the ISP IP. Fail closed instead: drop every
  # packet the transmission user sends outside lo (systemd-resolved),
  # tailscale0 (RPC/web UI replies) and tun0 (trackers and peers).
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
    # Pull jellyseerr 3.5.2 from nixpkgs-unstable (26.05 pin ships
    # 3.2.0), same override pattern as the other servarr packages.
    # Config under /var/lib/seerr is backed up by backup_servarr. Drop
    # the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.seerr;
  };

  services.jellyfin = {
    enable = true;
    openFirewall = false;
    # Pull jellyfin 12.x from nixpkgs-unstable (26.05 pin ships
    # 10.11.10), same override pattern as the other servarr packages.
    # The unstable module uses the same --datadir/--configdir/--cachedir/
    # --logdir CLI flags, so the 26.05 module stays compatible.
    # MAJOR upgrade: 12.0 rewrites the DB schema on first boot (backup
    # covers dataDir via backup_local), forces a full library scan,
    # drops legacy /emby/ + /mediabrowser/ client paths, and third-party
    # plugins must be re-added once rebuilt for 12. Drop the override
    # when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.jellyfin;
  };

  # Jellyfin 12 keeps a "Playlists" virtual folder pointing at
  # <dataDir>/data/playlists, and Folder.cs logs "Library folder ... is
  # inaccessible or empty, skipping" on every scan when the directory has
  # no entries (IsAccessible = GetFileSystemEntryPaths(path).Any()).
  # Materialize the directory with a placeholder file; .keep matches no
  # media/playlist resolver so it is never indexed as an item.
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
    # The jellyfin system user has home /var/empty, so the unit gets no
    # usable HOME and ASP.NET DataProtection falls back to an ephemeral
    # in-memory key store ("Keys will not be persisted"): every restart
    # invalidates all sessions. Point HOME at the writable dataDir so keys
    # persist under <dataDir>/.aspnet/DataProtection-Keys.
    jellyfin.environment.HOME = config.services.jellyfin.dataDir;
  };

  environment.systemPackages = with pkgs; [
    jellyfin-web
    jellyfin-ffmpeg
  ];

}
