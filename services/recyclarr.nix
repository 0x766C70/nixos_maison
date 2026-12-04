{ config
, pkgs
, lib
, ...
}:

let
  stateDir = "/var/lib/recyclarr";
  # recyclarr's IAppPaths CREATES the config dir at startup (observed:
  # read-only config dir -> Autofac activation crash of
  # DeleteRepoDirMigrationStep -> IAppPaths), so the config dir cannot
  # be the read-only store path: it lives under the StateDirectory and
  # ExecStartPre installs the store yml there on every run.
  configDir = "${stateDir}/config";

  # The recyclarr config itself contains NO secret: api keys are pulled
  # from the environment with !env_var tags and provided by the agenix
  # secret recyclarr-env (EnvironmentFile below). That keeps this file
  # safe to commit - the *arr tuning lives in git and survives a
  # from-scratch rebuild (see docs/disaster-recovery.md).
  #
  # Scope: recyclarr v8 only supports Radarr and Sonarr (the CLI rejects
  # any other service section). Prowlarr keeps syncing indexers to the
  # *arrs natively (its DB is backed up), and Lidarr is left manual.
  # TRaSH custom formats / quality profiles are deliberately NOT enabled
  # yet: they change scores on existing files and can trigger re-grabs -
  # add them in a follow-up once reviewed.
  recyclarrYml = pkgs.writeTextDir "recyclarr.yml" ''
    # yaml-language-server: $schema=https://schemas.recyclarr.dev/latest/config-schema.json
    # Instance names must be unique ACROSS services (a duplicate name is
    # rejected at load), hence the maison_radarr / maison_sonarr suffixes.
    radarr:
      maison_radarr:
        base_url: http://localhost:7878
        api_key: !env_var RADARR_API_KEY
    sonarr:
      maison_sonarr:
        base_url: http://localhost:8989
        api_key: !env_var SONARR_API_KEY
  '';
in
{
  # Recyclarr is CLI-only (no web UI, no open port): a oneshot service
  # running `recyclarr sync` on a timer. It talks to the *arrs over
  # localhost HTTP only and never touches /mnt/media, so it is NOT in
  # mediaServices (no NFS bind needed) and stays up regardless of the
  # NAS state.
  #
  # RECYCLARR_STATE_DIR must persist (sync state, "already applied"
  # tracking): it lives under the StateDirectory and is backed up by
  # backup_servarr in system/timers.nix. The config file itself is
  # reproducible from the store (no secrets), so only state is backed up.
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
      # systemd strips TERM and there is no TTY: without it, the
      # Spectre.Console live renderer of recyclarr 8.6.0 crashes with
      # "Offset and length were out of bounds" even in --log mode
      # (observed live 2026-12-04). A dummy TERM is enough.
      TERM = "xterm";
    };

    serviceConfig = {
      Type = "oneshot";
      User = "recyclarr";
      Group = "recyclarr";
      EnvironmentFile = config.age.secrets.recyclarr-env.path;
      # Runs as the service user; the StateDirectory is already created
      # and owned by it at this point.
      ExecStartPre = "${pkgs.coreutils}/bin/install -D -m 0640 ${recyclarrYml}/recyclarr.yml ${configDir}/recyclarr.yml";
      ExecStart = "${pkgs.recyclarr}/bin/recyclarr sync --log info";
      StateDirectory = "recyclarr";
      StateDirectoryMode = "0750";
      UMask = "0027";
      # Same hardening level as the other hand-rolled units. strict is
      # fine here (unlike cleanuparr): no NFS bind, and the StateDirectory
      # stays writable under strict.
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
      # 04/10/16/22h, deliberately away from the 2 AM backup window.
      OnCalendar = "*-*-* 04,10,16,22:00:00";
      Persistent = true;
      RandomizedDelaySec = "10m";
    };
  };
}
