{ ... }:
let
  start_fqdn = "start.766c70.com";
  start_folder = "/var/www/Minimal-Startpage";
  ntfy_fqdn = "ntfy.766c70.com";
  ntfy_port = "2586";
  dashboard_fqdn = "dashboard.766c70.com";
  dashboard_port = "8123";
  pictures_fqdn = "pictures.766c70.com";
  pictures_port = "2283";
  radicale_fqdn = "dav.766c70.com";
  radicale_port = "5232";
  rss_fqdn = "rss.766c70.com";
  rss_port = "8580";
  ojos_fqdn = "ojos.766c70.com";
  ojos_port = "8580";
  local_ip = "127.0.0.1";
  azul_ip = "192.168.2.8";
in
{
  services.caddy = {
    enable = true;
    virtualHosts.${start_fqdn}.extraConfig = ''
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
      reverse_proxy http://${local_ip}:${ntfy_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${dashboard_fqdn}.extraConfig = ''
      reverse_proxy http://${azul_ip}:${dashboard_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Po_port = "8580"slicy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${ojos_fqdn}.extraConfig = ''
      basicauth * {
        vlp $2a$14$8LNF07E822AckAV7QUVziO9cvKS3xUamuCTAGh7VweJgOspyBaIye
      }

      reverse_proxy http://${azul_ip}:${ojos_port}
      
      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Po_port = "8580"slicy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${rss_fqdn}.extraConfig = ''
      reverse_proxy http://${azul_ip}:${rss_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Po_port = "8580"slicy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${pictures_fqdn}.extraConfig = ''
      reverse_proxy http://${local_ip}:${pictures_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${radicale_fqdn}.extraConfig = ''
      reverse_proxy http://${local_ip}:${radicale_port}

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
  };
}
