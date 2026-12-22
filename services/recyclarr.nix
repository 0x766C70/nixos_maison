{ config
, pkgs
, lib
, inputs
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
  #
  # Radarr gets the TRaSH "[French MULTi.VF] HD Bluray + WEB" quality
  # profile + the "[Unwanted] Unwanted Formats French" CF group.
  # VF2 (trash_id 29b5f7b1...) is pinned to -10000 in that profile so it
  # is never preferred, whatever the score set says. The profile is
  # created alongside the existing one; movies must be reassigned to it
  # in the Radarr UI. Scores only affect grabs/searches, existing files
  # are not re-downloaded by themselves.
  recyclarrYml = pkgs.writeTextDir "recyclarr.yml" ''
    # yaml-language-server: $schema=https://schemas.recyclarr.dev/latest/config-schema.json
    # Instance names must be unique ACROSS services (a duplicate name is
    # rejected at load), hence the maison_radarr / maison_sonarr suffixes.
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
              - 29b5f7b1a5f20f64228786c3ab1bdc7d  # VF2 - explicitly unwanted
            assign_scores_to:
              - name: "[French MULTi.VF] HD Bluray + WEB"
                score: -10000
        # recyclarr v8 media_management only supports propers_and_repacks
        # (recycle_bin etc. were removed from the config schema in v8 and
        # are set directly on the *arr via their API). do_not_prefer keeps
        # propers/repacks from being auto-grabbed; repacks are already
        # handled through the unwanted-French CF group.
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
      # Pull recyclarr from nixpkgs-unstable (26.05 pin ships 8.6.0): 8.8.x
      # fixes sync against Radarr 7 and Sonarr v5, which the pin's 8.6.0
      # cannot talk to. Drop this when 26.05 catches up.
      ExecStart = "${inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.recyclarr}/bin/recyclarr sync --log info";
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
