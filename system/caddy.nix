{ tailscaleIP, ... }:
let
  start_fqdn = "start.766c70.com";
  ntfy_fqdn = "ntfy.766c70.com";
  dashboard_fqdn = "dashboard.766c70.com";
  pictures_fqdn = "pictures.766c70.com";
  radicale_fqdn = "radicale.766c70.com";
in
{
  services.caddy = {
    enable = true;
    virtualHosts.${start_fqdn}.extraConfig = ''
      root * /var/www/Minimal-Startpage
      file_server

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${ntfy_fqdn}.extraConfig = ''
      reverse_proxy http://127.0.0.1:2586

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${dashboard_fqdn}.extraConfig = ''
      reverse_proxy http://192.168.2.8:8123

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${pictures_fqdn}.extraConfig = ''
      reverse_proxy http://127.0.0.1:2283

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${radicale_fqdn}.extraConfig = ''
      reverse_proxy http://${tailscaleIP}:5232

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
  };
}
