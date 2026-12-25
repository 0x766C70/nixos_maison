{ lib, ... }:
let
  caddyJail = fqdn: {
    filter = {
      Definition = {
        failregex = ''^.*"request":\{"remote_ip":"<HOST>".*"host":"${lib.escapeRegex fqdn}".*\}.*"status":(401|403).*$'';
      };
    };
    settings = {
      backend = "systemd";
      journalmatch = "_SYSTEMD_UNIT=caddy.service";
      port = "http,https";
      findtime = "10m";
    };
  };
in
{
  services.fail2ban = {
    enable = true;

    maxretry = 5;

    bantime = "1h";

    banaction = "nftables-multiport";

    bantime-increment.enable = true;

    ignoreIP = [
      "127.0.0.0/8"
      "::1"
      "192.168.1.0/24"
      "100.64.0.0/10"
    ];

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

      caddy-pad = caddyJail "pad.766c70.com";
      caddy-share = caddyJail "share.766c70.com";
      caddy-edp = caddyJail "edp.766c70.com";

      caddy-maison = caddyJail "maison.766c70.com";
      caddy-pictures = caddyJail "pictures.766c70.com";
      caddy-dav = caddyJail "dav.766c70.com";

      mosquitto = {
        filter = {
          Definition = {
            failregex = ''^.* Client \S+ \[<HOST>:\d+\] disconnected: not authorised\.$'';
          };
        };
        settings = {
          backend = "systemd";
          journalmatch = "_SYSTEMD_UNIT=mosquitto.service";
          port = "1883";
          findtime = "10m";
        };
      };
    };
  };
}
