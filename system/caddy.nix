{ config, edp, ... }:
let
  start_fqdn = "start.766c70.com";
  start_folder = "/var/www/Minimal-Startpage";
  azul_fqdn = "azul.766c70.com";
  azul_port = "8123";
  maison_fqdn = "maison.766c70.com";
  maison_port = "8123";
  ntfy_fqdn = "ntfy.766c70.com";
  ntfy_port = "2586";
  pictures_fqdn = "pictures.766c70.com";
  pictures_port = "2283";
  pad_fqdn = "pad.766c70.com";
  pad_port = "3000";
  radicale_fqdn = "dav.766c70.com";
  radicale_port = "5232";
  rss_fqdn = "rss.766c70.com";
  rss_port = "8080";
  share_fqdn = "share.766c70.com";
  share_port = "8097";
  edp_fqdn = "edp.766c70.com";
  local_ip = "127.0.0.1";
  azul_ip = "192.168.2.17";
in
{
  services.caddy = {
    enable = true;
    virtualHosts.${start_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }
      
      root * ${start_folder}
      file_server

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${ntfy_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }
      
      reverse_proxy http://${local_ip}:${ntfy_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${azul_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      reverse_proxy http://${azul_ip}:${azul_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${maison_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      reverse_proxy http://${local_ip}:${maison_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${rss_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      reverse_proxy http://${local_ip}:${rss_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${pictures_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }
      
      reverse_proxy http://${local_ip}:${pictures_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${pad_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      basic_auth {
        ami {file.${config.age.secrets.webguest.path}}
      }	
      
      reverse_proxy http://${local_ip}:${pad_port}
      
      header {
        header_up Host {host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Host {host}
        header_up X-Forwarded-Proto {scheme}
      }

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${radicale_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }
      
      reverse_proxy http://${local_ip}:${radicale_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${share_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      basic_auth {
        ami {file.${config.age.secrets.webguest.path}}
      }	

      reverse_proxy http://${local_ip}:${share_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${edp_fqdn}.extraConfig = ''
      log {
        output stdout
        format json
      }

      basic_auth {
        ami {file.${config.age.secrets.webguest.path}}
      }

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
          header_down Set-Cookie "domain=ecoledirecte\.com" "domain=edp.766c70.com"
        }
      }

      handle {
        root * ${edp}
        header Cache-Control "no-cache"
        try_files {path} /index.html
        file_server
      }

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
  };
}
