{ config, pkgs, ... }:
{
  # State directory for storing the last known IP
  systemd.tmpfiles.rules = [
    "d /var/lib/my_ip 0755 root root - -"
  ];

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

      echo "Fixing ownership of /home/vlp/backup/data/ to vlp:vlp"
      chown -R vlp:syncthing /home/vlp/backup/data/
      chown -R vlp:immich /home/vlp/backup/pictures_backup/
      chown -R vlp:radicale /home/vlp/backup/radicale/
      chown -R vlp:users /home/vlp/backup/hass/
      chown -R vlp:miniflux /home/vlp/backup/miniflux/
      chown -R vlp:immich /home/vlp/backup/immich/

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
  # IP Address Monitor
  # ===========================

  # Check IP every 2 hours instead of once a day for more responsiveness
  systemd.timers."my_ip" = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      # "*-*-* */2:00:00" is not a valid systemd calendar spec: the timer
      # silently failed to load ("bad unit file setting") and never fired.
      # "00/2" steps through the hours 0,2,4,...,22.
      OnCalendar = "*-*-* 00/2:00:00"; # Every 2 hours
      Persistent = true;
      Unit = "my_ip.service";
    };
  };

  systemd.services."my_ip" = {
    description = "Monitor public IP and send email on change";
    script = ''
            set -e  # Exit immediately on error
      
            STATE_FILE="/var/lib/my_ip/last_ip"
      
            echo "Checking public IP at $(date)"
      
            # Fetch current public IP
            CURRENT_IP=$(${pkgs.curl}/bin/curl -s https://api.ipify.org?format=json | ${pkgs.jq}/bin/jq -r '.ip')
      
            if [ -z "$CURRENT_IP" ]; then
              echo "ERROR: Failed to fetch public IP"
              exit 1
            fi
      
            echo "Current IP: $CURRENT_IP"
      
            # Check if we have a previous IP
            if [ -f "$STATE_FILE" ]; then
              LAST_IP=$(cat "$STATE_FILE")
              echo "Last known IP: $LAST_IP"
        
              # Only send email if IP has changed
              if [ "$CURRENT_IP" != "$LAST_IP" ]; then
                echo "IP has changed from $LAST_IP to $CURRENT_IP - sending notification"
          
                # Send email notification
                echo "Subject: Maison IP Changed
      From: monitoring@766c70.com
      To: contact@766c70.com

      Maison IP Address Changed
      ==========================

      Previous IP: $LAST_IP
      New IP: $CURRENT_IP
      Changed at: $(date)
      " | ${pkgs.msmtp}/bin/msmtp contact@766c70.com
          
                # Update state file
                echo "$CURRENT_IP" > "$STATE_FILE"
                echo "Email sent and state file updated"
              else
                echo "IP unchanged - no notification sent"
              fi
            else
              # First run - save IP and send initial notification
              echo "First run - saving initial IP and sending notification"
              echo "$CURRENT_IP" > "$STATE_FILE"
        
              echo "Subject: Maison IP Initial Check
      From: monitoring@766c70.com
      To: contact@766c70.com

      Maison IP Address Monitoring Started
      =====================================

      Initial IP: $CURRENT_IP
      Started at: $(date)
      " | ${pkgs.msmtp}/bin/msmtp contact@766c70.com
        
              echo "Initial IP saved and notification sent"
            fi
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };
  };
}
