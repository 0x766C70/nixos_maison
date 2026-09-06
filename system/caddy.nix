{ config, ... }:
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
  radicale_fqdn = "dav.766c70.com";
  radicale_port = "5232";
  rss_fqdn = "rss.766c70.com";
  rss_port = "8080";
  share_fqdn = "share.766c70.com";
  share_port = "8097";
  share_users_path = "/run/caddy/caddy_filebrowser_users";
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

      basicauth {
        import ${share_users_path}
      }

      reverse_proxy http://${local_ip}:${share_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
  };

  systemd.services.caddy.preStart = ''
    umask 0077
    tmp_file="$(mktemp)"
    awk '
      /^[[:space:]]*($|#)/ { next }
      {
        if (index($0, ":") > 0) {
          user = $0
          pass = $0
          sub(/:.*/, "", user)
          sub(/^[^:]*:/, "", pass)
        } else {
          user = $1
          pass = $2
        }
        if (user == "" || pass == "") {
          printf "Invalid basic auth entry in %s: %s\n", FILENAME, $0 > "/dev/stderr"
          exit 1
        }
        printf "%s %s\n", user, pass
      }
    ' ${config.age.secrets.caddy_filebrowser_users.path} > "$tmp_file"
    install -o caddy -g caddy -m 0400 "$tmp_file" ${share_users_path}
    rm -f "$tmp_file"
  '';
}
