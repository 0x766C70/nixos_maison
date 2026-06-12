{ ... }:
let
  nuage_fqdn = "nuage.vlp.fdn.fr";
  mqtt_fqdn = "mqtt.vlp.fdn.fr";
  maison_fqdn = "maison.vlp.fdn.fr";
in {
  services.caddy = {
    enable = true;
    virtualHosts.${nuage_fqdn}.extraConfig = ''
      redir https://vlp.fdn.fr{uri} permanent
    '';
    virtualHosts.${maison_fqdn}.extraConfig = ''
      redir https://vlp.fdn.fr{uri} permanent
    '';
  };
}
