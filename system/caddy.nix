{ config, edp, pkgs, ... }:
let
  local_ip = "127.0.0.1";
  # azul.766c70.com is no longer served from here: proxy-766c70 forwards
  # it straight to azul over the tailnet, maison's caddy is not in the
  # path anymore.

  # One JSON access line per request on stdout: fail2ban's caddy jails
  # match these lines in the journal (see system/fail2ban.nix).
  accessLog = ''
    log {
      output stdout
      format json
    }
  '';

  # ===== Pentest remediation (recon report of 2026-11-21) =====
  #
  # The recon of maison.766c70.com found duplicated and contradictory
  # security headers (X-Frame-Options DENY *and* SAMEORIGIN, doubled
  # X-Content-Type-Options and Referrer-Policy). Root cause: Caddy's
  # "header" directive APPENDS to what the upstream already sent
  # instead of replacing it - Home Assistant sets its own
  # X-Frame-Options: SAMEORIGIN, and our DENY got stacked on top.
  # The ">" prefix switches each field to REPLACE semantics: whatever
  # the upstream claims, Caddy's policy is the only value that
  # leaves. One value per header, deterministic. Verified live with
  # caddy 2.11.3 against an upstream that mimics Home Assistant.
  securityHeaders = frame: ''
    header {
      >Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
      >X-Content-Type-Options "nosniff"
      >X-Frame-Options "${frame}"
      >Referrer-Policy "strict-origin-when-cross-origin"
    }
  '';

  # Shared "ami" account: bcrypt hash pulled from the age secret.
  amiAuth = ''
    basic_auth {
      ami {file.${config.age.secrets.webguest.path}}
    }
  '';

  # A fixed "disallow everything" robots.txt, answered by Caddy
  # itself on every public vhost. The recon probed /robots.txt as an
  # information source: whatever the upstream serves there (its own
  # robots, a 404, or something with hints in it) is now irrelevant.
  # The directive order does the work: "respond" sorts before
  # basic_auth, reverse_proxy and file_server, so this exact 200 hits
  # first without the request ever reaching the upstream - and bots
  # (which never authenticate) get it even on the ami-protected
  # vhosts. The heredoc syntax is used because a quoted "\n" stays
  # literal in a Caddyfile: tested, the body would render with
  # backslash-n characters.
  robotsTxt = ''
    @robots path /robots.txt
    respond @robots 200 {
      close
      body <<EOT
      User-agent: *
      Disallow: /
      EOT
    }
  '';

  # RFC 9116 security.txt, missing on both recon rounds of 2026-11-21
  # ("absent" each time). It tells anyone probing the host where a
  # report belongs: monitoring@766c70.com, the mailbox pentest-fetch
  # already watches. Served by Caddy like robots.txt: respond sorts
  # before basic_auth and reverse_proxy, so every vhost - including
  # the ami-protected ones - answers with this exact 200 and the
  # upstream never sees the request. Expires is mandatory per the
  # RFC: bump it yearly along the way - a stale date makes tools
  # assume the file is abandoned.
  securityTxt = ''
    @sectxt path /.well-known/security.txt
    respond @sectxt 200 {
      close
      body <<EOT
      Contact: mailto:monitoring@766c70.com
      Expires: 2027-11-21T17:00:00.000Z
      Preferred-Languages: fr, en
      EOT
    }
  '';

  # A plain proxy vhost: json log, upstream, well-known files,
  # security headers.
  proxyVhost = frame: target: accessLog + robotsTxt + securityTxt + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;

  # Same with the "ami" basic auth in front.
  authProxyVhost = frame: target: accessLog + robotsTxt + securityTxt + amiAuth + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;
in
{
  services.caddy = {
    enable = true;
    # ACME account contact: certificate problem and expiry notices.
    email = "contact@766c70.com";

    # DNS-01 via Infomaniak (the 766c70.com zone is hosted there:
    # ns11/ns12.infomaniak.ch). share/start now resolve to proxy-766c70,
    # which forwards 443 to this host over the tailnet with Host/SNI
    # preserved - so HTTP-01 can no longer reach maison for those names
    # and their certs would expire. With a global acme_dns every cert
    # (share, start, and all other vhosts, wildcard included if ever
    # requested) is issued/renewed through DNS-01, no inbound 80 needed.
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/infomaniak@v1.0.2" ];
      hash = "sha256-7Y0jwJF8/hQo9xHUgZxmyK4x01HKU0qeWPGndEDm7o0=";
    };

    # Caddy answers every HTTPS response with "alt-svc: h3=\":443\"",
    # telling clients and scanners to try HTTP/3 over QUIC/UDP 443 -
    # a port the firewall deliberately does not open (doctrine: no
    # port without a reason). Result: QUIC attempts time out and fall
    # back, pure latency noise plus a phantom surface the recon
    # flagged as "to scan separately". Restricting the protocols to
    # h1/h2 removes both the alt-svc advertisement and the UDP
    # listener. If HTTP/3 is ever wanted: open UDP 443 in the
    # firewall AND delete this block.
    globalConfig = ''
      acme_dns infomaniak {env.INFOMANIAK_API_TOKEN}
      servers {
        protocols h1 h2
      }
    '';

    virtualHosts."start.766c70.com".extraConfig = accessLog + robotsTxt + securityTxt + ''
      root * /var/www/Minimal-Startpage
      file_server
    '' + securityHeaders "SAMEORIGIN";

    virtualHosts."maison.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8123";
    virtualHosts."ntfy.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:2586";
    virtualHosts."rss.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8080";
    virtualHosts."pictures.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:2283";
    virtualHosts."dav.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:5232";
    virtualHosts."share.766c70.com".extraConfig = authProxyVhost "DENY" "http://${local_ip}:8097";
    # Password vault: Caddy is the only door to the loopback-bound
    # vaultwarden (see services/vaultwarden.nix for the backup chain).
    virtualHosts."pass.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8222";

    # Etherpad behind the shared basic auth. Note: the old explicit
    # "header { header_up ... }" block here was dead code - header_up
    # is only valid inside reverse_proxy, and caddy adapt turned it
    # into a response-header named "header_up" that never reached the
    # app. Removed; reverse_proxy already forwards X-Forwarded-For and
    # X-Forwarded-Proto from the client, which is what etherpad actually
    # runs on (and trusts, from 127.0.0.1).
    virtualHosts."pad.766c70.com".extraConfig = authProxyVhost "SAMEORIGIN" "http://${local_ip}:3000";

    virtualHosts."edp.766c70.com".extraConfig = accessLog + robotsTxt + securityTxt + amiAuth + ''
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

  # The Infomaniak API token (scopes domain:read, dns:read, dns:write) for
  # the DNS-01 challenge comes from the agenix secret, stored as
  # KEY=VALUE so systemd exports it to the caddy process; the Caddyfile
  # resolves {env.INFOMANIAK_API_TOKEN}. Never commit the token itself.
  systemd.services.caddy.serviceConfig.EnvironmentFile = config.age.secrets.dns_infomaniak.path;
}
