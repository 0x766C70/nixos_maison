{ config
, pkgs
, lib
, inputs
, ...
}:

let
  stateDir = "/var/lib/recyclarr";
  configDir = "${stateDir}/config";

  recyclarrYml = pkgs.writeTextDir "recyclarr.yml" ''
    radarr:
      maison_radarr:
        base_url: http://localhost:7878
        api_key: !env_var RADARR_API_KEY
        quality_definition:
          type: movie
        quality_profiles:
          - trash_id: 500ecc23572575511fd81893777d1e06  # [French MULTi.VF] HD Bluray + WEB
            reset_unmatched_scores:
              enabled: true
        custom_format_groups:
          add:
            - trash_id: 59f7ab9ff64d0026b011b985b1cc8670  # [Unwanted] Unwanted Formats French
        custom_formats:
          - trash_ids:
              - 29b5f7b1a5f20f64228786c3ab1bdc7d  # VF2
            assign_scores_to:
              - name: "[French MULTi.VF] HD Bluray + WEB"
                score: -10000
        media_management:
          propers_and_repacks: do_not_prefer
    sonarr:
      maison_sonarr:
        base_url: http://localhost:8989
        api_key: !env_var SONARR_API_KEY
        media_management:
          propers_and_repacks: do_not_prefer
  '';
in
{
  systemd.services.recyclarr-sync = {
    description = "Recyclarr - sync indexers/settings to the *arr instances";
    after = [
      "network-online.target"
      "prowlarr.service"
      "radarr.service"
      "sonarr.service"
      "lidarr.service"
    ];
    wants = [ "network-online.target" ];

    environment = {
      RECYCLARR_CONFIG_DIR = configDir;
      RECYCLARR_DATA_DIR = "${stateDir}/data";
      RECYCLARR_STATE_DIR = "${stateDir}/state";
      TERM = "xterm";
    };

    serviceConfig = {
      Type = "oneshot";
      User = "recyclarr";
      Group = "recyclarr";
      EnvironmentFile = config.age.secrets.recyclarr-env.path;
      ExecStartPre = "${pkgs.coreutils}/bin/install -D -m 0640 ${recyclarrYml}/recyclarr.yml ${configDir}/recyclarr.yml";
      ExecStart = "${inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.recyclarr}/bin/recyclarr sync --log info";
      StateDirectory = "recyclarr";
      StateDirectoryMode = "0750";
      UMask = "0027";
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

  systemd.timers.recyclarr-sync = {
    description = "Run recyclarr sync every 6 hours";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 04,10,16,22:00:00";
      Persistent = true;
      RandomizedDelaySec = "10m";
    };
  };
}
