{ config
, lib
, pkgs
, ...
}:
{
  services.caddy = {
    enable = true;
    virtualHosts."nuage.vlp.fdn.fr".extraConfig = ''
      reverse_proxy http://localhost:8080 {
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
      }
    '';
    virtualHosts."maison.vlpnet.hs.766c70.com".extraConfig = ''
      reverse_proxy http://localhost:8080 {
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
      }
    '';
  };

  systemd.tmpfiles.rules = [
    "d /var/log/caddy 0770 caddy caddy -"
  ];
}
