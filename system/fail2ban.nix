{ lib, ... }:
let
  # One jail per Caddy vhost that can answer 401/403. The access log is
  # one JSON object per request: remote_ip sits at the head of the
  # "request" object and the status is a top-level field, so a single
  # failregex per host is enough. Validated against real journal lines,
  # IPv4 and IPv6 (the v6 requests from the local hairpin included).
  # fail2ban requires a filter.d/<jail>.conf for every jail, even when the
  # failregex lives in the jail settings: no filter file means the whole
  # jail is skipped at startup with "Unable to read the filter". The NixOS
  # module's jails.<name>.filter option generates that file for us.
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

    # Maximum number of login attempts before ban (global default)
    maxretry = 5;

    # How long an IP stays banned (global default: 1 hour)
    bantime = "1h";

    # nftables-multiport works with networking.nftables.enable = true
    banaction = "nftables-multiport";

    # Repeat offenders get exponentially longer bans instead of cycling
    # through the same hour forever.
    bantime-increment.enable = true;

    # Never ban our own networks: a typo on a password from a home or
    # Tailscale client must not lock the household out. Local services
    # also reach Caddy through the FDN tunnel v6 prefix (hairpin), so
    # ignore it too. Not jailed on purpose: ntfy (transient 401s from
    # the phone app on a public IP would ban its owner), start and rss
    # (no authentication at all).
    ignoreIP = [
      "127.0.0.0/8"
      "::1"
      "192.168.1.0/24"
      "100.64.0.0/10"
      # own public IPv6 /64 of the FDN tunnel goes here - redacted in the
      # public repo (<PUBLIC_IPV6_PREFIX>); re-add it on the real host.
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

      # vhosts protected by Caddy basic auth (the "ami" account) - see caddy.nix
      caddy-pad = caddyJail "pad.766c70.com";
      caddy-share = caddyJail "share.766c70.com";
      caddy-edp = caddyJail "edp.766c70.com";

      # vhosts whose upstream application authenticates by itself
      # (Home Assistant, Immich, Radicale)
      caddy-azul = caddyJail "azul.766c70.com";
      caddy-maison = caddyJail "maison.766c70.com";
      caddy-pictures = caddyJail "pictures.766c70.com";
      caddy-dav = caddyJail "dav.766c70.com";

      # MQTT credential brute force: port 1883 is reachable through the
      # VPN and gets continuously probed by internet scanners (five
      # distinct source IPs in one week of journal). Mosquitto logs
      # the client IP on the rejection line, which fail2ban matches
      # directly - validated 112/112 against the live journal.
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
