{ lib
, ...
}:
{
  services.ntfy-sh = {
    enable = true;
    settings = {
      # Listen on localhost only — Caddy handles TLS termination and the
      # firewall opens 2586 nowhere else.
      listen-http = "127.0.0.1:2586";
      # Persist the message cache across restarts.
      cache-file = "/var/lib/ntfy-sh/cache.db";
      cache-duration = "12h";
      # Users are managed in the auth database via the CLI, against the
      # generated config file, e.g.:
      #   sudo ntfy user add --role=admin vlp \
      #     --config "$(systemctl cat ntfy-sh | grep -oP '(?<=-c )/nix/store/[^ ]+')"
      # The former "auth-users" key does not exist in ntfy's config schema:
      # the server ignored it (live stats reported 1 user while 3 were
      # declared) and it only leaked bcrypt hashes into the repository and
      # the world-readable Nix store. Passwords whose hashes were
      # committed should be rotated with the command above.
      auth-file = "/var/lib/ntfy-sh/auth.db";
      auth-default-access = "deny-all";
      base-url = "https://ntfy.766c70.com";
      # Caddy reverse-proxies to ntfy: honor X-Forwarded-For. Without
      # this, every client appears as 127.0.0.1 and the per-visitor rate
      # limiting collapses into a single bucket.
      behind-proxy = true;
    };
  };

  systemd.services.ntfy-sh.serviceConfig = {
    # The module ships a solid baseline (NoNewPrivileges, MDWX, Private*,
    # Restrict*, CAP_NET_BIND_SERVICE only). Tighten what remains.
    ProtectSystem = lib.mkForce "strict";
    ProtectHome = true;
    ProtectClock = true;
    ProtectHostname = true;
    ProtectProc = "invisible";
    RestrictAddressFamilies = [
      "AF_INET"
      "AF_INET6"
      "AF_UNIX"
      "AF_NETLINK"
    ];
    SystemCallArchitectures = "native";
    # Never bind anything but the configured HTTP port.
    SocketBindDeny = "any";
    SocketBindAllow = "tcp:2586";
    UMask = "0077";
  };
}
