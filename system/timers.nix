{ config, pkgs, lib, ... }:

let
  servarrState = {
    radarr = config.services.radarr.dataDir;
    sonarr = config.services.sonarr.dataDir;
    lidarr = config.services.lidarr.dataDir;
    prowlarr = config.services.prowlarr.dataDir;
    seerr = "/var/lib/${config.systemd.services.seerr.serviceConfig.StateDirectory}";
    sabnzbd = "/var/lib/${config.systemd.services.sabnzbd.serviceConfig.StateDirectory}";
    cross-seed = "/var/lib/${config.systemd.services.cross-seed.serviceConfig.StateDirectory}";
    cleanuparr = "/var/lib/${config.systemd.services.cleanuparr.serviceConfig.StateDirectory}";
    recyclarr = "/var/lib/${config.systemd.services.recyclarr-sync.serviceConfig.StateDirectory}/state";
    maintainerr = "/var/lib/${config.systemd.services.maintainerr.serviceConfig.StateDirectory}";
  };

  miscState = {
    ntfy = "/var/lib/${config.systemd.services.ntfy-sh.serviceConfig.StateDirectory}";
    filebrowser = "/var/lib/${config.systemd.services.filebrowser.serviceConfig.StateDirectory}";
    etherpad-lite = "/var/lib/${config.systemd.services.etherpad-lite.serviceConfig.StateDirectory}";
    murmur = config.services.murmur.stateDir;
    jellyfin = config.services.jellyfin.dataDir;
  };

  extraExcludes = {
    jellyfin = [ "transcodes/" "cache/" ];
  };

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
        ${pkgs.findutils}/bin/find "${dir}" -maxdepth 3 -name '*.db' ! -name 'cache.db' | while read -r db; do
          rel="''${db#${dir}/}"
          mkdir -p "$DEST/${name}/$(dirname "$rel")"
          if [ "$(head -c 15 "$db")" = "SQLite format 3" ]; then
            stage_rel="$STAGE/${name}/$rel"
            mkdir -p "$(dirname "$stage_rel")"
            cp -a "$db" "$stage_rel"
            for side in wal shm; do
              if [ -f "$db-$side" ]; then
                cp -a "$db-$side" "$stage_rel-$side"
              fi
            done
            ${pkgs.sqlite}/bin/sqlite3 "$stage_rel" ".backup '$DEST/${name}/$rel'"
            chmod 0600 "$DEST/${name}/$rel"
          else
            cp -a "$db" "$DEST/${name}/$rel"
          fi
        done
      else
        echo "${dir} absent (service never ran) - skipping ${name}"
      fi
      '') state
    );

  mkSnapshotScript = dest: state: ''
    set -euo pipefail
    DEST=${dest}
    mkdir -p "$DEST"
    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
    ${mkSnapshotBlocks state}
    echo "Snapshot of ${dest} completed at $(date)"
  '';

  ipMonitorScript = pkgs.writeShellScript "ip-monitor" ''
    set -euo pipefail

    HOST="${config.networking.hostName}"
    TOPIC="ip_monitor"
    CRED_DIR="''${CREDENTIALS_DIRECTORY:-/run/credentials/ip_monitor.service}"
    CRED="$CRED_DIR/ntfy"
    NTFY_URL="$(sed -n 's/.*"url": *"\([^"]*\)".*/\1/p' "$CRED")"
    NTFY_USER="$(sed -n 's/.*"user": *"\([^"]*\)".*/\1/p' "$CRED")"
    NTFY_PASS="$(sed -n 's/.*"password": *"\([^"]*\)".*/\1/p' "$CRED")"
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

    NETRC="$(mktemp)"
    trap 'rm -f "$NETRC"' EXIT
    chmod 0600 "$NETRC"
    printf 'machine %s login %s password %s\n' "$NTFY_HOST" "$NTFY_USER" "$NTFY_PASS" > "$NETRC"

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

{
  # ---- Backup Failure Notification ----

  systemd.services."backup-failure-notification@" = {
    description = "Send email notification on backup failure for %i";
    script = ''
            MONITORING_EMAIL="vlp@fdn.fr"
      
            echo "Sending backup failure notification for $FAILED_SERVICE at $(date)"
      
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

  # ---- Backup Timers ----

  systemd.timers."backup_data" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 4:00:00";
      Persistent = true;
      Unit = "backup_data.service";
    };
  };

  systemd.services."backup_data" = {
    description = "Backup Syncthing HomeData to local directory";
    script = ''
      set -e
      
      echo "Starting data backup at $(date)"
      
      if ! ${pkgs.util-linux}/bin/mountpoint -q /home/vlp/backup; then
        echo "ERROR: /home/vlp/backup is not mounted! Backup aborted to prevent writing to local storage."
        echo "Check that the luks-sdb1-unlock service succeeded: systemctl status luks-sdb1-unlock.service"
        exit 1
      fi
      
      echo "/home/vlp/backup is properly mounted - proceeding with backup"
      
      ${pkgs.rsync}/bin/rsync -a --delete \
        /mnt/pictures/ \
        /home/vlp/backup/pictures_backup/
      ${pkgs.rsync}/bin/rsync -a --delete \
        /mnt/data/ \
        /home/vlp/backup/data/
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/lib/radicale/ \
        /home/vlp/backup/radicale/
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/lib/hass/ \
        /home/vlp/backup/hass/
      mkdir -p /home/vlp/backup/miniflux/
      ${pkgs.util-linux}/sbin/runuser -u postgres -- \
        ${config.services.postgresql.package}/bin/pg_dump miniflux \
        | ${pkgs.gzip}/bin/gzip \
        > /home/vlp/backup/miniflux/miniflux.sql.gz
      mkdir -p /home/vlp/backup/immich/
      ${pkgs.util-linux}/sbin/runuser -u postgres -- \
        ${config.services.postgresql.package}/bin/pg_dump immich \
        | ${pkgs.gzip}/bin/gzip \
        > /home/vlp/backup/immich/immich.sql.gz

      ${pkgs.rsync}/bin/rsync -a --delete /var/backups/vaultwarden/ /home/vlp/backup/vaultwarden/
      ${pkgs.rsync}/bin/rsync -a --delete \
        /var/backups/servarr/ \
        /home/vlp/backup/servarr/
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
      chown -R vlp:users /home/vlp/backup/vaultwarden/
      chown -R vlp:users /home/vlp/backup/servarr/
      chown -R vlp:users /home/vlp/backup/local/

      echo "Data backup completed successfully at $(date)"
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      ProtectSystem = "strict";
      ReadWritePaths = [ "/home/vlp/backup" ];
    };
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  systemd.timers."remote_backup_data" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 5:00:00";
      Persistent = true;
      Unit = "remote_backup_data.service";
    };
  };

  systemd.services."remote_backup_data" = {
    description = "Remote backup data to azul via tailscale";
    path = [ pkgs.openssh pkgs.rsync ];
    script = ''
      set -e

      REMOTE_HOST="100.64.0.13"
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
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC7" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST7"
      ${pkgs.rsync}/bin/rsync -a --delete \
        -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 1337 " \
        "$LOCAL_SRC8" \
        "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DEST8"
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
    onFailure = [ "backup-failure-notification@%n.service" ];
  };

  # ---- Local state snapshots (2 AM) ----

  systemd.timers."backup_servarr" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 2:00:00";
      Persistent = true;
      Unit = "backup_servarr.service";
    };
  };

  systemd.timers."backup_local" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 2:05:00";
      Persistent = true;
      Unit = "backup_local.service";
    };
  };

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

  # ---- IP Address Monitor ----

  users.groups.ip-monitor = { };
  users.users.ip-monitor = {
    isSystemUser = true;
    group = "ip-monitor";
    description = "ip-monitor systemd service user";
  };

  systemd.timers."ip_monitor" = {
    description = "Check the public IP every two hours";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "120min";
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
      StateDirectory = "ip-monitor";
      StateDirectoryMode = "0700";
      UMask = "0077";
      LoadCredential =
        "ntfy:${config.age.secrets.ntfy_maison.path}";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      CapabilityBoundingSet = "";
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
    };
  };
}
