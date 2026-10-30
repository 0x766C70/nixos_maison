{ config, ... }:
let
  domain = "766c70.com";
  local_ip = "127.0.0.1";
  azul_ip = "192.168.2.17";
  start_folder = "/var/www/Minimal-Startpage";

  # JSON access log to stdout, captured by journald.
  accessLog = ''
    log {
      output stdout
      format json
    }
  '';

  # Security headers shared by all virtual hosts.
  securityHeaders = frameOption: ''
    header {
      Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
      X-Content-Type-Options "nosniff"
      X-Frame-Options "${frameOption}"
      Referrer-Policy "strict-origin-when-cross-origin"
    }
  '';

  # Basic auth protecting the pad and share virtual hosts.
  basicAuth = ''
    basic_auth {
      ami {file.${config.age.secrets.webguest.path}}
    }
  '';

  # Reverse proxy virtual host. The module's default per-host file access log
  # is disabled (logFormat = null) since the same stream already goes to
  # journald via the stdout log above.
  proxy = upstream: frameOption: extra: {
    logFormat = null;
    extraConfig = ''
      ${accessLog}
      reverse_proxy ${upstream}
      ${securityHeaders frameOption}
      ${extra}
    '';
  };
in
{
  services.caddy = {
    enable = true;

    virtualHosts."start.${domain}" = {
      logFormat = null;
      extraConfig = ''
        ${accessLog}
        root * ${start_folder}
        file_server

        ${securityHeaders "SAMEORIGIN"}
      '';
    };

    virtualHosts."azul.${domain}" = proxy "http://${azul_ip}:8123" "DENY" "";
    virtualHosts."maison.${domain}" = proxy "http://${local_ip}:8123" "DENY" "";
    virtualHosts."ntfy.${domain}" = proxy "http://${local_ip}:2586" "DENY" "";
    virtualHosts."pictures.${domain}" = proxy "http://${local_ip}:2283" "DENY" "";
    virtualHosts."rss.${domain}" = proxy "http://${local_ip}:8080" "DENY" "";
    virtualHosts."dav.${domain}" = proxy "http://${local_ip}:5232" "DENY" "";
    virtualHosts."pad.${domain}" = proxy "http://${local_ip}:3000" "SAMEORIGIN" basicAuth;
    virtualHosts."share.${domain}" = proxy "http://${local_ip}:8097" "SAMEORIGIN" basicAuth;
  };
}
