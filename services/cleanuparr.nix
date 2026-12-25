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
  systemd.services.cleanuparr = {
    description = "Cleanuparr - automated cleanup of the *arr download queues";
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
      CLEANUPARR_CONFIG_PATH = cfgDir;
      CLEANUPARR_LOGS_PATH = "${cfgDir}/logs";
      BIND_ADDRESS = "0.0.0.0";
      PORT = "11011";
      TZ = "Europe/Paris";
    };

    serviceConfig = {
      Type = "exec";
      User = "cleanuparr";
      Group = "servarr";
      ExecStart = "${cleanuparr}/bin/cleanuparr";
      StateDirectory = "cleanuparr";
      StateDirectoryMode = "0750";
      Restart = "on-failure";
      RestartSec = "10s";
      UMask = "0027";
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "full";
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
