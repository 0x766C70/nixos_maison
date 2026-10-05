{ config, pkgs, ... }:

{
  # fail2ban configuration for SSH, Caddy basic auth, and Nextcloud brute force prevention
  services.fail2ban = {
    enable = true;

    # Maximum number of login attempts before ban (global default)
    maxretry = 5;

    # How long an IP stays banned (global default: 1 hour)
    bantime = "1h";

    # Ban action to use (nftables-multiport works with networking.nftables.enable = true)
    banaction = "nftables-multiport";

    # Configure jails
    jails = {
      sshd = {
        settings = {
          enabled = true;
          backend = "systemd";
          port = "1337";
          filter = "sshd";
          findtime = "10m";
        };
      };
      caddy-azul = {
        settings = {
          enabled = true;
          backend = "systemd";
          journalmatch = "_SYSTEMD_UNIT=caddy.service";
          port = "http,https";
          findtime = "10m";
          maxretry = 5;
          failregex = ''^.*"request":{"remote_ip":"<HOST>".*"host":"azul\.766c70\.com".*}.*"status":(401|403).*$'';
        };
      };
      caddy-maison = {
        settings = {
          enabled = true;
          backend = "systemd";
          journalmatch = "_SYSTEMD_UNIT=caddy.service";
          port = "http,https";
          findtime = "10m";
          maxretry = 5;
          failregex = ''^.*"request":{"remote_ip":"<HOST>".*"host":"maison\.766c70\.com".*}.*"status":(401|403).*$'';
        };
      };
      caddy-dav = {
        settings = {
          enabled = true;
          backend = "systemd";
          journalmatch = "_SYSTEMD_UNIT=caddy.service";
          port = "http,https";
          findtime = "10m";
          maxretry = 5;
          failregex = ''^.*"request":{"remote_ip":"<HOST>".*"host":"dav\.766c70\.com".*}.*"status":(401|403).*$'';
        };
      };
      caddy-pictures = {
        settings = {
          enabled = true;
          backend = "systemd";
          journalmatch = "_SYSTEMD_UNIT=caddy.service";
          port = "http,https";
          findtime = "10m";
          maxretry = 5;
          failregex = ''^.*"request":{"remote_ip":"<HOST>".*"host":"pictures\.766c70\.com".*}.*"status":(401|403).*$'';
        };
      };
    };
  };
}
