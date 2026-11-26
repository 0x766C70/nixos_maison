{ config, ... }:
{
  services.vaultwarden = {
    enable = true;

    config = {
      # What the Bitwarden clients connect to: this drives websocket
      # origins, email links and attachment URLs.
      domain = "https://pass.766c70.com";

      # Doctrine: bind loopback, Caddy is the only door. There is
      # deliberately NOTHING to open in system/firewall.nix - the
      # public path is Caddy 443 (already open on tun0) and the app
      # never listens on anything but 127.0.0.1.
      rocketAddress = "127.0.0.1";
      rocketPort = 8222;

      # Closed: the family accounts exist, and a password vault must
      # not let strangers self-register on a public URL. To let a new
      # family member in, either flip this back to true temporarily
      # and rebuild, or (better, once SMTP is configured) invite
      # them from the /admin panel.
      signupsAllowed = false;
    };

    # ============================================================
    # Crash recovery - the whole point of a password vault.
    #
    # This option makes the nixpkgs module provide a daily
    # backup-vaultwarden.service + timer (23:00) that snapshots
    # db.sqlite3 with `sqlite3 .backup` - crash-consistent even
    # while vaultwarden is running, unlike a raw file copy - and
    # copies the attachments/sends/key material alongside.
    #
    # The snapshot is then picked up by the existing backup chain
    # (see system/timers.nix): backup_data copies it to the
    # LUKS-encrypted /home/vlp/backup every morning at 04:00, and
    # remote_backup_data pushes it off-machine to azul. Maximum
    # staleness: the 23:00 snapshot lands on both machines by ~05:00.
    #
    # Restore on a rebuilt machine:
    #   sudo systemctl stop vaultwarden
    #   sudo rsync -a /home/vlp/backup/vaultwarden/ /var/lib/vaultwarden/
    #   sudo chown -R vaultwarden:vaultwarden /var/lib/vaultwarden
    #   sudo systemctl start vaultwarden
    # (the ADMIN_TOKEN secret is restored like any other agenix
    # secret, from secrets/)
    # ============================================================
    backupDir = "/var/backups/vaultwarden";

    # ADMIN_TOKEN lives in the agenix secret (env file, readable only
    # by the vaultwarden user). Vaultwarden >= 1.30 requires the
    # argon2 PHC form for the admin panel; generate the value with:
    #   argon2 "$(openssl rand -base64 32)" -e -id -k 19456 -t 2 -p 1
    environmentFile = config.age.secrets.vaultwarden.path;
  };
}
