{ ... }:
let
  nuage_fqdn = "nuage.vlp.fdn.fr";
  mqtt_fqdn = "mqtt.vlp.fdn.fr";
  maison_fqdn = "maison.vlp.fdn.fr";
in {
  services.caddy = {
    enable = true;
    virtualHosts.${nuage_fqdn}.extraConfig = ''
      reverse_proxy http://localhost:8080 {
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
      }

      header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
      }
    '';
    virtualHosts.${maison_fqdn}.extraConfig = ''
      redir https://vlp.fdn.fr{uri} permanent
    '';
    virtualHosts.${mqtt_fqdn}.extraConfig = ''
      redir https://vlp.fdn.fr{uri} permanent
    '';
  };
}
