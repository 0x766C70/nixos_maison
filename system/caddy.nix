{ config, edp, pkgs, ... }:
let
  local_ip = "127.0.0.1";

  accessLog = ''
    log {
      output stdout
      format json
    }
  '';

  securityHeaders = frame: ''
    header {
      >Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
      >X-Content-Type-Options "nosniff"
      >X-Frame-Options "${frame}"
      >Referrer-Policy "strict-origin-when-cross-origin"
    }
  '';

  amiAuth = ''
    basic_auth {
      ami {file.${config.age.secrets.webguest.path}}
    }
  '';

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

  proxyVhost = frame: target: accessLog + robotsTxt + securityTxt + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;

  authProxyVhost = frame: target: accessLog + robotsTxt + securityTxt + amiAuth + ''
    reverse_proxy ${target}
  '' + securityHeaders frame;
in
{
  services.caddy = {
    enable = true;
    email = "contact@766c70.com";

    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/infomaniak@v1.0.2" ];
      hash = "sha256-BUnH4lM1qMHaBxs6k9eWu6mCvCcqXqndlbNlt7ubmaY=";
    };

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
    virtualHosts."pass.766c70.com".extraConfig = proxyVhost "DENY" "http://${local_ip}:8222";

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

  systemd.services.caddy.serviceConfig.EnvironmentFile = config.age.secrets.dns_infomaniak.path;
}
