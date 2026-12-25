{ config
, pkgs
, inputs
, tailscaleIP
, ...
}:
{
  services.radicale = {
    enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.radicale;
    settings = {
      server.hosts = [
        "127.0.0.1:5232"
        "${tailscaleIP}:5232"
      ];
      auth = {
        type = "htpasswd";
        htpasswd_filename = config.age.secrets.radicale_users.path;
        htpasswd_encryption = "bcrypt";
      };
      rights.type = "owner_only";
    };
  };
}
