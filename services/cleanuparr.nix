{ config
, pkgs
, lib
, cleanuparr
, ...
}:

let
  cfgDir = "/var/lib/cleanuparr";
in
{
  # Cleanuparr automates the download-client side of the *arr stack:
  # removes stalled/blocked/malware downloads from the queue, blocks them
  # in the *arrs, re-searches removed content, manages seeding time, and
  # deletes orphaned files under the download directories (with cross-seed
  # support). It talks to Sonarr/Radarr/Lidarr/SABnzbd/Transmission over
  # localhost, and reads/deletes files under /mnt/media/downloads, so it
  # is listed in mediaServices in services/servarr.nix: the NFS mount is
  # bound into its unit and the unit waits for the export.
  #
  # First-run setup (API keys of the *arrs and download clients, download
  # paths, feature toggles) happens in the web UI and is stored in the
  # SQLite DBs under /var/lib/cleanuparr - that state is backed up by
  # backup_data/remote_backup_data in system/timers.nix.
  systemd.services.cleanuparr = {
    description = "Cleanuparr - automated cleanup of the *arr download queues";
    # Soft ordering only: Cleanuparr must stay up even when an *arr or a
    # download client is down; it just has nothing to do until it is back.
    after = [
      "network-online.target"
      "sonarr.service"
      "radarr.service"
      "lidarr.service"
      "sabnzbd.service"
      "transmission.service"
    ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      # Non-Docker installs take the config dir (SQLite DBs, jwt key,
      # logs) from here; without it the app would write next to the
      # binary, i.e. into the read-only nix store.
      CLEANUPARR_CONFIG_PATH = cfgDir;
      CLEANUPARR_LOGS_PATH = "${cfgDir}/logs";
      # 0.0.0.0 + firewall, per the doctrine in system/firewall.nix: the
      # web UI is reachable on tailscale0 only (port 11011).
      BIND_ADDRESS = "0.0.0.0";
      PORT = "11011";
      TZ = "Europe/Paris";
    };

    serviceConfig = {
      Type = "exec";
      User = "cleanuparr";
      # Primary group servarr (gid 102) like the other *arr members: the
      # delete/rename rights on the media tree come from the group.
      Group = "servarr";
      ExecStart = "${cleanuparr}/bin/cleanuparr";
      StateDirectory = "cleanuparr";
      StateDirectoryMode = "0750";
      Restart = "on-failure";
      RestartSec = "10s";
      UMask = "0027";
      # Hardening at the level of the other hand-rolled units (ip_monitor
      # in system/timers.nix). StateDirectory is automatically added to
      # ReadWritePaths under ProtectSystem=strict; /mnt/media arrives via
      # BindPaths (read-write: orphan cleanup deletes files there).
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      CapabilityBoundingSet = "";
    };
  };
}
