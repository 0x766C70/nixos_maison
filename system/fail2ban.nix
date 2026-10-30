{ lib, ... }:

let
  # One jail per public vhost. pad and share are the two vhosts gated by
  # Caddy basic_auth, so they are the most exposed to brute force.
  caddyHosts = [
    { name = "azul"; host = "azul\\.766c70\\.com"; }
    { name = "maison"; host = "maison\\.766c70\\.com"; }
    { name = "dav"; host = "dav\\.766c70\\.com"; }
    { name = "pad"; host = "pad\\.766c70\\.com"; }
    { name = "pictures"; host = "pictures\\.766c70\\.com"; }
    { name = "share"; host = "share\\.766c70\\.com"; }
  ];

  mkCaddyJail = host: {
    settings = {
      enabled = true;
      backend = "systemd";
      journalmatch = "_SYSTEMD_UNIT=caddy.service";
      port = "http,https";
      findtime = "10m";
      maxretry = 5;
      failregex = ''^.*"request":{"remote_ip":"<HOST>".*"host":"${host}".*}.*"status":(401|403).*$'';
    };
  };
in
{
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
    } // builtins.listToAttrs (map
      (h: lib.nameValuePair "caddy-${h.name}" (mkCaddyJail h.host))
      caddyHosts);
  };
}
