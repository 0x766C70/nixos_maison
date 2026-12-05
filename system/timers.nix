{ config, pkgs, lib, ... }:

let
  # Real data directories of every *arr-stack member, read from the
  # evaluated config instead of hardcoded: the nixpkgs *arr modules
  # expose services.<name>.dataDir (e.g. sonarr lives in
  # /var/lib/sonarr/.config/NzbDrone, not /var/lib/sonarr), the
  # StateDirectory-based units expose their StateDirectory (seerr's is
  # "jellyseerr", not "seerr"). If nixpkgs ever moves a dataDir, the
  # backup follows automatically.
  servarrState = {
    radarr = config.services.radarr.dataDir;
    sonarr = config.services.sonarr.dataDir;
    lidarr = config.services.lidarr.dataDir;
    prowlarr = config.services.prowlarr.dataDir;
    seerr = "/var/lib/${config.systemd.services.seerr.serviceConfig.StateDirectory}";
    sabnzbd = "/var/lib/${config.systemd.services.sabnzbd.serviceConfig.StateDirectory}";
    cross-seed = "/var/lib/${config.systemd.services.cross-seed.serviceConfig.StateDirectory}";
    cleanuparr = "/var/lib/${config.systemd.services.cleanuparr.serviceConfig.StateDirectory}";
    # recyclarr sync state (applied-resources tracking) - the config
    # itself is declarative in services/recyclarr.nix, only the state
    # needs backing up.
    recyclarr = "/var/lib/${config.systemd.services.recyclarr-sync.serviceConfig.StateDirectory}/state";
    # maintainerr rules/collection state + app config: the Jellyfin and
    # *arr API keys are entered in its web UI and stored in this dir's
    # sqlite DB (same first-run-in-UI pattern as cleanuparr).
    maintainerr = "/var/lib/${config.systemd.services.maintainerr.serviceConfig.StateDirectory}";
  };

  # Other stateful services, backed up by their OWN unit (backup_local,
  # /var/backups/local): backup_servarr stays scoped to the *arr media
  # stack. Same sources of truth: StateDirectory for
  # ntfy-sh/filebrowser/etherpad-lite, the module's dataDir/stateDir for
  # jellyfin/murmur (jellyfin.db lives in <dataDir>/data/, murmur.sqlite
  # directly in <stateDir>).
  miscState = {
    # auth.db holds the ntfy access tokens; cache.db is only a message
    # cache, rebuilt on demand - excluded from the db scan below.
    ntfy = "/var/lib/${config.systemd.services.ntfy-sh.serviceConfig.StateDirectory}";
    filebrowser = "/var/lib/${config.systemd.services.filebrowser.serviceConfig.StateDirectory}";
    etherpad-lite = "/var/lib/${config.systemd.services.etherpad-lite.serviceConfig.StateDirectory}";
    murmur = config.services.murmur.stateDir;
    # jellyfin: config + data/jellyfin.db (users, watch state and the API
    # keys - including the dedicated "radarr" key used by the Radarr
    # MediaBrowser connector, which triggers a Jellyfin library update
    # on every movie import). The media itself stays on the NAS.
    jellyfin = config.services.jellyfin.dataDir;
  };

  # Per-service rsync excludes, on top of the global ones in
  # mkSnapshotBlocks. jellyfin: transcodes/ and cache/ are derived from
  # the media on the NAS and can be huge - a library re-scan rebuilds
  # them. Everything else (config, metadata, the sqlite dbs handled by
  # the .backup path below) is kept.
  extraExcludes = {
    jellyfin = [ "transcodes/" "cache/" ];
  };

  # One snapshot block per service of the given state set, shared by
  # backup_servarr and backup_local so the two stay in lockstep. Plain
  # config files go through rsync (logs and in-progress downloads
  # excluded); every sqlite *.db goes through `sqlite3 .backup`, which is
  # crash-consistent on a LIVE WAL database - a plain file copy of a db
  # being written is how you end up with a corrupt restore.
  # A data dir that does not exist yet (service never ran) is skipped,
  # not fatal: rsync/find would fail on a missing source under set -e.
  mkSnapshotBlocks = state:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: dir: ''
      if [ -d "${dir}" ]; then
        echo "snapshotting ${name} (${dir})"
        mkdir -p "$DEST/${name}"
        ${pkgs.rsync}/bin/rsync -a --delete \
          --exclude 'logs/' --exclude '*.log' --exclude 'Downloads/' \
          --exclude '*.db' --exclude '*.db-wal' --exclude '*.db-shm' \
          ${lib.concatMapStringsSep " " (e: "--exclude '${e}'") (extraExcludes.${name} or [ ])} \
          "${dir}/" "$DEST/${name}/"
        # cache.db excluded: ntfy's message cache is rebuildable and can
        # be large; only auth.db (tokens) matters for a restore.
        ${pkgs.findutils}/bin/find "${dir}" -maxdepth 3 -name '*.db' ! -name 'cache.db' | while read -r db; do
          rel="''${db#${dir}/}"
          mkdir -p "$DEST/${name}/$(dirname "$rel")"
          if [ "$(head -c 15 "$db")" = "SQLite format 3" ]; then
            # ProtectSystem=strict mounts /var/lib READ-ONLY for this
            # unit, and sqlite3 needs write access to open a live WAL
            # database (it recovers the -wal through the -shm) - hence
            # the live failure "unable to open database file"
            # (2026-12-03 21:27). Copy db+wal+shm into the writable
            # private-tmp staging first, then .backup from the copy:
            # the trio is crash-consistent, .backup applies the WAL,
            # and the live source is only read.
            stage_rel="$STAGE/${name}/$rel"
            mkdir -p "$(dirname "$stage_rel")"
            cp -a "$db" "$stage_rel"
            for side in wal shm; do
              if [ -f "$db-$side" ]; then
                cp -a "$db-$side" "$stage_rel-$side"
              fi
            done
            ${pkgs.sqlite}/bin/sqlite3 "$stage_rel" ".backup '$DEST/${name}/$rel'"
            # the db holds API keys/tokens: never leave the snapshot
            # world-readable.
            chmod 0600 "$DEST/${name}/$rel"
          else
            # Not a sqlite file (empty db being created, or a non-sqlite
            # db): sqlite3 dies with "file is not a database" (observed
            # live 2026-12-04 02:00) - plain copy instead.
            cp -a "$db" "$DEST/${name}/$rel"
          fi
        done
      else
        echo "${dir} absent (service never ran) - skipping ${name}"
      fi
      '') state
    );

  # Full oneshot script for one snapshot unit: fixed DEST, private-tmp
  # staging for the db copies (wiped on exit). No `path =` override on
  # the units on purpose: like backup_data, rely on the default system
  # PATH for coreutils (mkdir/head/chmod/dirname/date) and call the
  # heavier tools by absolute store path in the generated blocks.
  mkSnapshotScript = dest: state: ''
    set -euo pipefail
    DEST=${dest}
    mkdir -p "$DEST"
    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
    ${mkSnapshotBlocks state}
    echo "Snapshot of ${dest} completed at $(date)"
  '';

  # Port of azul's ip_monitor (nixos_azul, system/timers.nix): check
  # the public IP at boot then every two hours, and fire a ntfy
  # notification only when it changed since the last successful
  # check. It replaces the email-based my_ip monitor - the mail path
  # was the pre-ntfy era; the phone pings better than an inbox.
  #
  # The ntfy credentials come from the shared host identity secret
  # (ntfy_maison.age, JSON {url, topic, user, password}) handed over
  # by systemd as a credential: url/user/password from the JSON, but
  # the topic is per-alert (ip_monitor here, pentest_report in
  # pentest.nix) - the one-topic-per-alert doctrine.
  ipMonitorScript = pkgs.writeShellScript "ip-monitor" ''
    set -euo pipefail

    HOST="${config.networking.hostName}"
    TOPIC="ip_monitor"
    CRED_DIR="''${CREDENTIALS_DIRECTORY:-/run/credentials/ip_monitor.service}"
    CRED="$CRED_DIR/ntfy"
    NTFY_URL="$(sed -n 's/.*"url": *"\([^"]*\)".*/\1/p' "$CRED")"
    NTFY_USER="$(sed -n 's/.*"user": *"\([^"]*\)".*/\1/p' "$CRED")"
    NTFY_PASS="$(sed -n 's/.*"password": *"\([^"]*\)".*/\1/p' "$CRED")"
    # netrc matches on the host name, not the port: strip both
    NTFY_HOST="$(printf '%s' "$NTFY_URL" | sed -n 's#.*://\([^:/]*\).*#\1#p')"

    if ! CURRENT_IP="$(curl -sf --max-time 10 https://api.ipify.org)"; then
      echo "ip-monitor: failed to fetch public IP, skipping" >&2
      exit 1
    fi

    PREVIOUS_IP=""
    if [ -f /var/lib/ip-monitor/last_ip ]; then
      PREVIOUS_IP="$(cat /var/lib/ip-monitor/last_ip)"
    fi

    if [ "$CURRENT_IP" = "$PREVIOUS_IP" ]; then
      echo "IP unchanged ($CURRENT_IP)"
      exit 0
    fi

    # Keep the password out of the curl process argv (readable via
    # /proc/<pid>/cmdline while curl runs): pass it through a private
    # netrc file instead. PrivateTmp makes mktemp land in the
    # service's own tmpfs, wiped when the service stops.
    NETRC="$(mktemp)"
    trap 'rm -f "$NETRC"' EXIT
    chmod 0600 "$NETRC"
    printf 'machine %s login %s password %s\n' "$NTFY_HOST" "$NTFY_USER" "$NTFY_PASS" > "$NETRC"

    # Send the notification first; only persist the new IP on success
    # so that a failed notification is retried on the next run.
    if ! curl -sf --max-time 10 --netrc-file "$NETRC" \
        -H "Title: $HOST - IP changed" \
        -H "Tags: warning,globe_with_meridians" \
        -d "Public IP changed from ''${PREVIOUS_IP:-unknown} to $CURRENT_IP" \
        "''${NTFY_URL%/}/$TOPIC"
    then
      echo "ip-monitor: ntfy notification failed for IP $CURRENT_IP" >&2
      exit 1
    fi

    mkdir -p /var/lib/ip-monitor
    echo "$CURRENT_IP" > /var/lib/ip-monitor/last_ip
    echo "ip-monitor: notified, state saved ($CURRENT_IP)"
  '';
in

# The old /var/lib/my_ip state directory (email-based my_ip monitor)
# is gone from the configuration; remove it once by hand if it exists.
{
  # ===========================
  # Backup Failure Notification
  # ===========================

  # Service that sends email notification when backup fails
  systemd.services."backup-failure-notification@" = {
    description = "Send email notification on backup failure for %i";
    script = ''
            MONITORING_EMAIL="contact@766c70.com"
      
            echo "Sending backup failure notification for $FAILED_SERVICE at $(date)"
      
            # Send email notification - don't use set -e to ensure we always attempt to send
            if echo "Subject: Backup Failed on Maison - $FAILED_SERVICE
      From: monitoring@766c70.com
      To: $MONITORING_EMAIL

      Backup Failure Alert
      ====================

      Service: $FAILED_SERVICE
      Host: $(hostname)
      Failed at: $(date)

      A backup job has failed. Check system logs for details:
        journalctl -u $FAILED_SERVICE -n 50

      -- 
      Automated notification from NixOS Maison
      " | ${pkgs.msmtp}/bin/msmtp "$MONITORING_EMAIL" 2>&1; then
              echo "Failure notification sent successfully to $MONITORING_EMAIL"
            else
              echo "ERROR: Failed to send email notification to $MONITORING_EMAIL"
              exit 1
            fi
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Environment = "FAILED_SERVICE=%i";
    };
  };

  # ===========================
  # Backup Timers
  # ===========================

  # Daily hard drive data backup at 4 AM
  systemd.timers."backup_data" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 4:00:00";
      Persistent = true; # Run on boot if missed
      Unit = "backup_data.service";
    };
  };

  systemd.services."backup_data" = {
    description = "Backup Syncthing HomeData to local directory";
    script = ''
      set -e  # Exit immediately on error
      
      echo "Starting data backup at $(date)"
      
      # Verify that /home/vlp/backup is mounted before proceeding
      if ! ${pkgs.util-linux}/bin/mountpoint -q /home/vlp/backup; then
        echo "ERROR: /home/vlp/backup is not mounted! Backup aborted to prevent writing to local storage."
        echo "Check that the luks-sdb1-unlock service succeeded: systemctl status luks-sdb1-unlock.service"
        exit 1
      fi
      
      echo "/home/vlp/backup is properly mounted - proceeding with backup"
      
      # Run rsync backup
      ${pkgs.rsync}/bin/rsync -a --delete \
        /mnt/pictures/ \
        /home/vlp/backup/pictures_backup/
      ${pkgs.rsync}/bin/rsync -a --delete \
        /mnt/data/ \
        /home/vlp/backup/data/
      # Radicale collections (calendars/contacts) live on the local disk,
      # unlike the NAS-backed data above; snapshot them too.
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/lib/radicale/ \
        /home/vlp/backup/radicale/
      # Home Assistant state (automations live in .storage; the sqlite
      # recorder db is copied while HA runs so it can be slightly fuzzy,
      # .storage is plain JSON and restores reliably).
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/lib/hass/ \
        /home/vlp/backup/hass/
      # Miniflux state lives in PostgreSQL; rsyncing a live cluster is not
      # a usable backup. Dump the database instead, as the postgres
      # superuser over the local socket. Restore on a fresh install:
      #   runuser -u postgres -- psql miniflux < miniflux.sql
      mkdir -p /home/vlp/backup/miniflux/
      ${pkgs.util-linux}/sbin/runuser -u postgres -- \
        ${config.services.postgresql.package}/bin/pg_dump miniflux \
        | ${pkgs.gzip}/bin/gzip \
        > /home/vlp/backup/miniflux/miniflux.sql.gz
      # Same treatment for the immich database (the second cluster user
      # database). Photos themselves are already backed up as
      # pictures_backup; this dump preserves albums, users and metadata.
      # The vectors extension must be available on the restore host.
      mkdir -p /home/vlp/backup/immich/
      ${pkgs.util-linux}/sbin/runuser -u postgres -- \
        ${config.services.postgresql.package}/bin/pg_dump immich \
        | ${pkgs.gzip}/bin/gzip \
        > /home/vlp/backup/immich/immich.sql.gz

      # Vaultwarden (password vault): the module's backup-vaultwarden
      # service (23:00) already produces the crash-consistent snapshot
      # at /var/backups/vaultwarden - sqlite3 .backup plus
      # attachments/sends/keys. Pull it into the set that reaches the
      # LUKS disk here, and azul via remote_backup_data below.
      ${pkgs.rsync}/bin/rsync -a --delete /var/backups/vaultwarden/ /home/vlp/backup/vaultwarden/
      # *arr configs (indexers + API keys, quality profiles, custom
      # formats, library, download clients): crash-consistent snapshots
      # produced by backup_servarr (2 AM) in /var/backups/servarr, carried
      # to the LUKS disk here - same pattern as the vaultwarden snapshot.
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/backups/servarr/ \
        /home/vlp/backup/servarr/
      # Misc local state (ntfy auth.db, filebrowser, etherpad-lite,
      # murmur): snapshot by backup_local (2:05 AM) into /var/backups/local,
      # carried to the LUKS disk here like the servarr snapshot above.
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/backups/local/ \
        /home/vlp/backup/local/

      echo "Fixing ownership of /home/vlp/backup/data/ to vlp:vlp"
      chown -R vlp:syncthing /home/vlp/backup/data/
      chown -R vlp:immich /home/vlp/backup/pictures_backup/
      chown -R vlp:radicale /home/vlp/backup/radicale/
      chown -R vlp:users /home/vlp/backup/hass/
      chown -R vlp:miniflux /home/vlp/backup/miniflux/
      chown -R vlp:immich /home/vlp/backup/immich/
      # The vaultwarden snapshot lands with its source ownership
      # (vaultwarden:vaultwarden, mode 770): remote_backup_data runs
      # as vlp and cannot even change_dir into it. Hand it to vlp
      # like every other backup set.
      chown -R vlp:users /home/vlp/backup/vaultwarden/
      # Same for the servarr snapshot (mixed owners, mode 0600 dbs):
      # remote_backup_data runs as vlp and must be able to read it.
      chown -R vlp:users /home/vlp/backup/servarr/
      chown -R vlp:users /home/vlp/backup/local/

      echo "Data backup completed successfully at $(date)"
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      # Restrict write access: only the backup destination is writable
      ProtectSystem = "strict";
      ReadWritePaths = [ "/home/vlp/backup" ];
    };
    # Send email notification on failure
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  # Remote backup at 5 AM
  systemd.timers."remote_backup_data" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 5:00:00";
      Persistent = true; # Run on boot if missed
      Unit = "remote_backup_data.service";
    };
  };

  systemd.services."remote_backup_data" = {
    description = "Remote backup data to azul via tailscale";
    path = [ pkgs.openssh pkgs.rsync ];
    script = ''
      set -e  # Exit immediately on error

      REMOTE_HOST="100.64.0.13"  # azul's tailscale IP
      REMOTE_USER="vlp"
      REMOTE_DEST1="/home/vlp/backup_maison/data/"
      LOCAL_SRC1="/home/vlp/backup/data/"
      REMOTE_DEST2="/home/vlp/backup_maison/pictures"
      LOCAL_SRC2="/home/vlp/backup/pictures_backup/"
      REMOTE_DEST3="/home/vlp/backup_maison/radicale"
      LOCAL_SRC3="/home/vlp/backup/radicale/"
      REMOTE_DEST4="/home/vlp/backup_maison/hass"
      LOCAL_SRC4="/home/vlp/backup/hass/"
      REMOTE_DEST5="/home/vlp/backup_maison/miniflux"
      LOCAL_SRC5="/home/vlp/backup/miniflux/"
      REMOTE_DEST6="/home/vlp/backup_maison/immich-db"
      LOCAL_SRC6="/home/vlp/backup/immich/"
      REMOTE_DEST7="/home/vlp/backup_maison/vaultwarden"
      LOCAL_SRC7="/home/vlp/backup/vaultwarden/"
      REMOTE_DEST8="/home/vlp/backup_maison/servarr"
      LOCAL_SRC8="/home/vlp/backup/servarr/"
      REMOTE_DEST9="/home/vlp/backup_maison/local"
      LOCAL_SRC9="/home/vlp/backup/local/"

      echo "Starting remote data backup to azul ($REMOTE_HOST) at $(date)"

      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC1" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST1"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC2" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST2"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC3" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST3"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC4" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST4"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC5" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST5"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC6" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST6"
      # Vaultwarden snapshot off-machine: a password vault must
      # survive the loss of this entire machine, not just a disk.
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC7" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST7"
      # *arr configs off-machine: which indexers/clients, quality
      # profiles, and the whole tracked library live only in the
      # per-service sqlite DBs.
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC8" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST8"
      # Misc local state off-machine (ntfy tokens, filebrowser links,
      # etherpad content, murmur users/channels).
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC9" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST9"

      echo "Remote data backup completed successfully at $(date)"
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "vlp";
    };
    # Send email notification on failure
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  # ===========================
  # Local state snapshots (2 AM)
  # ===========================

  # Crash-consistent snapshots of the services' local state, which
  # backup_data (4 AM) then carries to the LUKS disk and
  # remote_backup_data to azul. Split in two units because the scopes
  # differ: backup_servarr covers the *arr media stack ONLY,
  # backup_local the other stateful services (ntfy auth.db, filebrowser,
  # etherpad-lite, murmur). Both run at 2 AM on purpose: 23:30 was
  # rejected because the media stack is still busy then (grabs, imports,
  # cleanup jobs); at 2 AM nothing moves, and the snapshots still land
  # well before the 4 AM carry.
  #
  # Restore on a fresh host, per service:
  #   systemctl stop <svc>
  #   rsync -a /home/vlp/backup/<servarr|local>/<svc>/ <dataDir>/
  #   chown -R <svc-user>:<svc-group> <dataDir>
  #   systemctl start <svc>
  systemd.timers."backup_servarr" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 2:00:00";
      Persistent = true; # Run on boot if missed
      Unit = "backup_servarr.service";
    };
  };

  systemd.timers."backup_local" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      # 5 minutes after backup_servarr: same quiet window, no overlap.
      OnCalendar = "*-*-* 2:05:00";
      Persistent = true;
      Unit = "backup_local.service";
    };
  };

  # /var/backups/* must exist BEFORE the units start, not inside their
  # scripts: with ProtectSystem=strict + ReadWritePaths, systemd sets up
  # the mount namespace before ExecStart, and a missing ReadWritePaths
  # entry fails the unit at NAMESPACE (status 226) — observed live on
  # 2026-12-03, the in-script mkdir -p runs far too late. tmpfiles creates
  # the directories at boot instead (same reason /home/vlp/backup is a
  # tmpfiles rule in system/luks-sdb1.nix).
  systemd.tmpfiles.rules = [
    "d /var/backups/servarr 0750 root root - -"
    "d /var/backups/local 0750 root root - -"
  ];

  systemd.services."backup_servarr" = {
    description = "Crash-consistent snapshot of the *arr stack state to /var/backups/servarr";
    script = mkSnapshotScript "/var/backups/servarr" servarrState;
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      # Only the snapshot destination is writable; the source data dirs
      # stay read-only (the sqlite copies go through the private /tmp
      # staging, see mkSnapshotScript).
      ProtectSystem = "strict";
      PrivateTmp = true;
      ReadWritePaths = [ "/var/backups/servarr" ];
    };
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  systemd.services."backup_local" = {
    description = "Crash-consistent snapshot of misc local state (ntfy, filebrowser, etherpad, murmur, jellyfin) to /var/backups/local";
    script = mkSnapshotScript "/var/backups/local" miscState;
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      ProtectSystem = "strict";
      PrivateTmp = true;
      ReadWritePaths = [ "/var/backups/local" ];
    };
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  # ===========================
  # IP Address Monitor
  # ===========================

  # Dedicated unprivileged user: the service needs no root - systemd
  # hands over the credential and the state directory is its own.
  users.groups.ip-monitor = { };
  users.users.ip-monitor = {
    isSystemUser = true;
    group = "ip-monitor";
    description = "ip-monitor systemd service user";
  };

  # Run at boot, then every 120 minutes (same schedule as azul).
  systemd.timers."ip_monitor" = {
    description = "Check the public IP every two hours";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "120min";
      # Spread the load instead of firing exactly on the minute
      AccuracySec = "1min";
      RandomizedDelaySec = "5min";
    };
  };

  systemd.services."ip_monitor" = {
    description = "Check public IP and send ntfy notification on change";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.curl pkgs.gnused ];
    script = "${ipMonitorScript}";
    serviceConfig = {
      Type = "oneshot";
      User = "ip-monitor";
      Group = "ip-monitor";
      # StateDirectory is automatically added to ReadWritePaths when
      # ProtectSystem = "strict".
      StateDirectory = "ip-monitor";
      StateDirectoryMode = "0700";
      UMask = "0077";
      # Same credential mechanism as pentest-analyze: PID1 reads the
      # root-only agenix secret and hands its copy to this service.
      LoadCredential =
        "ntfy:${config.age.secrets.ntfy_maison.path}";
      # Hardening: the service only needs the network and its state dir
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      CapabilityBoundingSet = "";
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
    };
  };
}
