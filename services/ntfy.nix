{ lib
, ...
}:
{
  services.ntfy-sh = {
    enable = true;
    settings = {
      listen-http = "127.0.0.1:2586";
      cache-file = "/var/lib/ntfy-sh/cache.db";
      cache-duration = "12h";
      auth-file = "/var/lib/ntfy-sh/auth.db";
      auth-default-access = "deny-all";
      base-url = "https://ntfy.766c70.com";
      behind-proxy = true;
    };
  };

  systemd.services.ntfy-sh.serviceConfig = {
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
    SocketBindDeny = "any";
    SocketBindAllow = "tcp:2586";
    UMask = "0077";
  };
}
