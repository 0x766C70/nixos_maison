{ config, inputs, ... }:
{
  services.vaultwarden = {
    enable = true;

    # Bitwarden clients 2026.x (mobile apps in particular) send API
    # requests whose responses vaultwarden only got right in 1.37.0
    # (see dani-garcia/vaultwarden#7361: against 1.36, saving an item
    # from the mobile app dies with a JsonDecodingException). The 26.05
    # pin ships 1.36.0, so pull the binary from nixpkgs-unstable
    # (flake input "nixpkgs-unstable") instead of building the whole
    # system on it. When 26.05 reaches 1.37+, drop this override and
    # the unstable input.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.vaultwarden;

    config = {
      # What the Bitwarden clients connect to: this drives websocket
      # origins, email links and attachment URLs.
      domain = "https://pass.766c70.com";

      # Caddy stays the only PUBLIC door (pass.766c70.com via tun0:443
      # -> 127.0.0.1:8222). The socket is now bound to 0.0.0.0 so the
      # tailnet can reach the default port directly (http://100.64.0.14:8222,
      # WireGuard-encrypted transport): the firewall is the enforcement
      # layer, like for immich - 8222 is open on tailscale0 only, never
      # on eno1 (LAN) or tun0 (public). Bitwarden official clients
      # refuse plain http:// for non-localhost servers, so the tailnet
      # port serves curl/health/internal use; clients keep using the
      # https domain.
      rocketAddress = "0.0.0.0";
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
