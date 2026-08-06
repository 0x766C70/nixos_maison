{ config
, pkgs
, tailscaleIP
, ...
}:
{
  services.radicale = {
    enable = true;
    settings = {
      server.hosts = [ "127.0.0.1:5232" "${tailscaleIP}:5232" ];
      auth = {
        type = "htpasswd";
        htpasswd_filename = config.age.secrets.radicale_users.path;
        htpasswd_encryption = "bcrypt";
      };
    };
  };
}
