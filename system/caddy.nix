{ config, edp, ... }:
let
  local_ip = "127.0.0.1";
  azul_ip = "192.168.2.17";

  # One JSON access line per request on stdout: fail2ban's caddy jails
  # match these lines in the journal (see system/fail2ban.nix).
  accessLog = ''
    log {
      output stdout
      format json
    }
  '';

  # The header set applied to every vhost. Only the framing policy
  # differs: interactive apps that may embed each other keep
  # SAMEORIGIN (start page, pad, edp), everything else is DENY.
  securityHeaders = frame: ''
    header {
      Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
      X-Content-Type-Options "nosniff"
      X-Frame-Options "${frame}"
      Referrer-Policy "strict-origin-when-cross-origin"
    }
  '';

  # Shared "ami" account: bcrypt hash pulled from the age secret.
  amiAuth = ''
    basic_auth {
      ami {file.${config.age.secrets.webguest.path}}
    }
  '';

  # A plain proxy vhost: json log, upstream, security headers.
  proxyVhost = frame: target: accessLog + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;

  # Same with the "ami" basic auth in front.
  authProxyVhost = frame: target: accessLog + amiAuth + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;
in
{
  services.caddy = {
    enable = true;
    # ACME account contact: certificate problem and expiry notices.
    email = "contact@766c70.com";

    virtualHosts."start.766c70.com".extraConfig = accessLog + ''
      root * /var/www/Minimal-Startpage
      file_server
    '' + securityHeaders "SAMEORIGIN";

    virtualHosts."azul.766c70.com".extraConfig = proxyVhost "DENY" "http://${azul_ip}:8123";
    virtualHosts."maison.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8123";
    virtualHosts."ntfy.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:2586";
    virtualHosts."rss.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8080";
    virtualHosts."pictures.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:2283";
    virtualHosts."dav.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:5232";
    virtualHosts."share.766c70.com".extraConfig = authProxyVhost "DENY" "http://${local_ip}:8097";

    # Etherpad behind the shared basic auth. Note: the old explicit
    # "header { header_up ... }" block here was dead code - header_up
    # is only valid inside reverse_proxy, and caddy adapt turned it
    # into a response-header named "header_up" that never reached the
    # app. Removed; reverse_proxy already forwards X-Forwarded-For and
    # X-Forwarded-Proto from the client, which is what etherpad actually
    # runs on (and trusts, from 127.0.0.1).
    virtualHosts."pad.766c70.com".extraConfig = authProxyVhost "SAMEORIGIN" "http://${local_ip}:3000";

    virtualHosts."edp.766c70.com".extraConfig = accessLog + amiAuth + ''
      @edpimg path_regexp edpimg ^/edp-proxy/img/([a-z0-9.-]+\.ecoledirecte\.com)(/.*)$
      handle @edpimg {
        rewrite * /{re.edpimg.2}
        reverse_proxy {re.edpimg.1}:443 {
          transport http {
            tls
            tls_server_name {re.edpimg.1}
          }
          header_up Origin "https://www.ecoledirecte.com"
          header_up Referer "https://www.ecoledirecte.com/"
        }
      }

      handle_path /edp-proxy/* {
        reverse_proxy https://api.ecoledirecte.com {
          header_up Origin "https://www.ecoledirecte.com"
          header_up Referer "https://www.ecoledirecte.com/"
          header_up -X-Forwarded-For
          header_up -X-Forwarded-Proto
          header_up -X-Forwarded-Host
          # The search pattern uses a [.] character class instead of a
          # backslash-escaped dot: at least twice in this file's history
          # a stray escaping level (Nix string -> Caddyfile -> regexp)
          # turned "\." into a never-matching "\\." and silently killed
          # the rewrite, which the browser then reports as cookies
          # "rejected for invalid domain". A character class has no
          # escaping at any layer and cannot regress this way.
          header_down Set-Cookie "domain=ecoledirecte[.]com" "domain=edp.766c70.com"
        }
      }

      handle {
        root * ${edp}
        header Cache-Control "no-cache"
        try_files {path} /index.html
        file_server
      }
    '' + securityHeaders "SAMEORIGIN";
  };
}
