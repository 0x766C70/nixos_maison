# Rapport hebdomadaire ANALYSÉ des logs de maison, envoyé par mail (msmtp).
#
# Même principe que sur azul (system/log-report.nix) : checks de santé,
# résumé avec verdict ([OK]/[WARN]/[ALERTE]), détails bruts joints seulement
# si anomalie. Spécifique maison : pas de frigate local (on vérifie la
# réception des backups cctv d'azul dans /mnt/cctv), HA exposé via
# maison.766c70.com, stack servarr/immich/mqtt.
#
# Le mail part de monitoring@766c70.com (compte msmtp de maison, secret
# agenix mail_infomaniak, root-only) vers vlp@fdn.fr.
# Timer lundi 08:00, Persistent = rattrape un run manqué après arrêt.
{ pkgs, ... }:
let
  recipient = "vlp@fdn.fr";
  reportScript = pkgs.writeShellApplication {
    name = "log-report";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
      gawk
      jq
      curl
      findutils
      systemd
      msmtp
    ];
    text = ''
      set -uo pipefail
      HOST="$(cat /etc/hostname)"
      DATE="$(date -Is)"
      ALERTS=0
      WARNS=0
      LINES=()
      add() { LINES+=("$1"); }

      # ── 1. unités en failed ──────────────────────────────────────────────
      FAILED="$(systemctl --failed --no-legend --plain || true)"
      if [ -n "$FAILED" ]; then
        ALERTS=$((ALERTS+1))
        add "[ALERTE] Unités en failed : $(printf '%s' "$FAILED" | tr '\n' ';')"
      else
        add "[OK] Aucune unité en failed"
      fi

      # ── 2. erreurs 7j (bruit connu exclu), dédoublonnées ─────────────────
      ERR_RAW="$(journalctl --since "7 days ago" --no-pager -p err \
        | grep -vE "kex_exchange|preauth|pam_unix|sudo\[|dbus-broker" \
        | sed -E 's/^[^ ]+ [^ ]+ [^ ]+ [^ ]+: //; s/[0-9a-f]{8,}//g; s/[0-9]+//g' \
        | sort | uniq -c | sort -rn || true)"
      NERR="$(printf '%s\n' "$ERR_RAW" | grep -c . || true)"
      if [ "$NERR" -gt 0 ]; then
        ALERTS=$((ALERTS+1))
        add "[ALERTE] $NERR erreur(s) distincte(s) sur 7 jours (détails ci-dessous)"
      else
        add "[OK] 0 erreur sur 7 jours (hors bruit réseau connu)"
      fi

      # ── 3. warnings 7j ───────────────────────────────────────────────────
      WARN_RAW="$(journalctl --since "7 days ago" --no-pager -p warning \
        | grep -viE "KeyError|pysmartthings|custom integration" \
        | sed -E 's/^[^ ]+ [^ ]+ [^ ]+ [^ ]+: //; s/[0-9a-f]{8,}//g; s/[0-9]+//g' \
        | sort | uniq -c | sort -rn || true)"
      NWARN="$(printf '%s\n' "$WARN_RAW" | grep -c . || true)"
      if [ "$NWARN" -gt 0 ]; then
        WARNS=$((WARNS+1))
        add "[WARN] $NWARN warning(s) distinct(s) sur 7 jours (détails ci-dessous)"
      else
        add "[OK] 0 warning significatif sur 7 jours"
      fi

      # ── 4. services métier ───────────────────────────────────────────────
      SVC=""
      for s in home-assistant mosquitto vaultwarden radicale ntfy immich-server caddy jellyfin fail2ban tailscaled sshd; do
        ST="$(systemctl is-active "$s".service 2>/dev/null || true)"
        SVC="$SVC $s=$ST"
        if [ "$ST" != "active" ]; then WARNS=$((WARNS+1)); fi
      done
      add "[INFO] Services :$SVC"
      if printf '%s' "$SVC" | grep -qE '=(inactive|failed|unknown)'; then
        add "[WARN] Au moins un service métier n'est pas actif (voir liste ci-dessus)"
      else
        add "[OK] Tous les services métier sont actifs"
      fi

      # ── 5. HA local + externe (via proxy VPS) ────────────────────────────
      HA_LOCAL="$(curl -s -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:8123/ || true)"
      HA_EXT="$(curl -s -o /dev/null -w '%{http_code}' -m 8 https://maison.766c70.com/ || true)"
      if [ "$HA_LOCAL" = "200" ] && [ "$HA_EXT" = "200" ]; then
        add "[OK] HA 200 en local et via maison.766c70.com"
      else
        ALERTS=$((ALERTS+1))
        add "[ALERTE] HA : local=$HA_LOCAL, externe=$HA_EXT (attendu 200/200)"
      fi

      # ── 6. réception backups cctv d'azul (/mnt/cctv) ─────────────────────
      CCTV_N="$(find /mnt/cctv -type f -mtime -7 2>/dev/null | wc -l || true)"
      CCTV_LAST="$(find /mnt/cctv -type f -printf '%TY-%Tm-%Td\n' 2>/dev/null | sort -r | head -1 || true)"
      add "[INFO] cctv: $CCTV_N fichier(s) reçus d'azul sur 7j (dernier: ''${CCTV_LAST:-jamais})"
      if [ ! -d /mnt/cctv ]; then
        ALERTS=$((ALERTS+1))
        add "[ALERTE] /mnt/cctv absent — la réception des backups frigate d'azul est cassée"
      fi

      # ── 7. disque racine ─────────────────────────────────────────────────
      DISK="$(df / | awk 'NR==2{print $5}' | tr -d '%')"
      if [ "$DISK" -ge 85 ]; then
        ALERTS=$((ALERTS+1)); add "[ALERTE] Disque / à ''${DISK}% (>=85%)"
      elif [ "$DISK" -ge 70 ]; then
        WARNS=$((WARNS+1)); add "[WARN] Disque / à ''${DISK}% (>=70%)"
      else
        add "[OK] Disque / à ''${DISK}%"
      fi

      # ── 8. timers backup/sync/report : erreurs de run sur 7j ─────────────
      BKUP=""
      for t in $(systemctl list-timers --all --no-pager | awk '{print $NF}' | grep -E 'backup|sync|report' || true); do
        N="$(journalctl -u "$t" --since "7 days ago" --no-pager -p err 2>/dev/null | wc -l)"
        if [ "$N" -gt 0 ]; then BKUP="$BKUP $t=$N"; fi
      done
      if [ -n "$BKUP" ]; then
        ALERTS=$((ALERTS+1))
        add "[ALERTE] Erreurs de runs backup/sync sur 7j :$BKUP"
      else
        add "[OK] Aucun échec des timers backup/sync sur 7j"
      fi

      # ── 9. fail2ban : bans 7j (info) ─────────────────────────────────────
      NBAN="$(journalctl -u fail2ban --since "7 days ago" --no-pager 2>/dev/null | grep -c 'Ban ' || true)"
      add "[INFO] fail2ban : $NBAN ban(s) sur 7j"

      # ── 10. tailscale : peers up (info) ──────────────────────────────────
      NTS="$(tailscale status 2>/dev/null | grep -cE 'active|idle' || true)"
      add "[INFO] tailscale : $NTS nœud(s) up"

      # ── verdict ──────────────────────────────────────────────────────────
      if [ "$ALERTS" -gt 0 ]; then VERDICT="ALERTE ($ALERTS)"; \
      elif [ "$WARNS" -gt 0 ]; then VERDICT="ATTENTION ($WARNS)"; \
      else VERDICT="TOUT VA BIEN"; fi

      {
        echo "To: ${recipient}"
        echo "From: monitoring@766c70.com"
        echo "Subject: [maison] rapport hebdo — $VERDICT — $DATE"
        echo "Content-Type: text/plain; charset=utf-8"
        echo ""
        echo "===== RÉSUMÉ ANALYSÉ — $HOST — $DATE ====="
        echo "Verdict global : $VERDICT"
        echo ""
        printf '%s\n' "''${LINES[@]}"
        echo ""
        echo "===== DÉTAILS (uniquement si anomalie) ====="
        if [ "$ALERTS" -gt 0 ] || [ "$WARNS" -gt 0 ]; then
          if [ -n "$FAILED" ]; then echo "-- unités failed --"; printf '%s\n' "$FAILED"; fi
          if [ "$NERR" -gt 0 ]; then echo "-- erreurs 7j (top 20) --"; printf '%s\n' "$ERR_RAW" | head -20; fi
          if [ "$NWARN" -gt 0 ]; then echo "-- warnings 7j (top 10) --"; printf '%s\n' "$WARN_RAW" | head -10; fi
          echo "-- services --"; printf '%s\n' "$SVC" | tr ' ' '\n'
          echo "-- disques --"; df -h / /mnt/cctv /mnt/pictures 2>/dev/null || df -h /
          echo "-- store nix --"; du -sh /nix/store 2>/dev/null || true
          echo "-- timers --"; systemctl list-timers --all --no-pager || true
        else
          echo "RAS — aucune anomalie sur la période."
        fi
      } | msmtp -t

      echo "log-report: rapport '$VERDICT' envoyé à ${recipient}"
    '';
  };
in
{
  systemd.services.log-report = {
    description = "Rapport hebdomadaire analysé des logs de maison par mail";
    script = "${reportScript}/bin/log-report";
    serviceConfig = {
      Type = "oneshot";
    };
  };

  systemd.timers.log-report = {
    description = "Rapport logs hebdo analysé (lundi 08:00)";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Mon 08:00";
      Persistent = true;
    };
  };
}
