{ config
, pkgs
, inputs
, tailscaleIP
, ...
}:
{
  services.radicale = {
    enable = true;
    # Pin the package explicitly; leaving it null keeps legacy
    # storage-format warnings in the mix. 3.9.2 from nixpkgs-unstable
    # (26.05 pin ships 3.7.4); minor release. Drop the override when
    # 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.radicale;
    settings = {
      # Reachable by Caddy (localhost) and by CalDAV/CardDAV clients over
      # Tailscale; the firewall restricts 5232 to the tailscale0 interface.
      server.hosts = [
        "127.0.0.1:5232"
        "${tailscaleIP}:5232"
      ];
      auth = {
        type = "htpasswd";
        htpasswd_filename = config.age.secrets.radicale_users.path;
        htpasswd_encryption = "bcrypt";
      };
      # Each authenticated user only sees their own collections. This is
      # the safe default; make it explicit so a future upstream default
      # change cannot silently widen access.
      rights.type = "owner_only";
    };
  };
}
