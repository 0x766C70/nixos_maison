{ ... }:
{
  services.ntfy-sh = {
    enable = true;
    settings = {
      # Listen on localhost only — Caddy handles TLS termination
      listen-http = "127.0.0.1:2586";
      # Persist messages across restarts
      cache-file = "/var/lib/ntfy-sh/cache.db";
      cache-duration = "12h";
      # Enforce auth: only authenticated users can publish/subscribe
      auth-file = "/var/lib/ntfy-sh/auth.db";
      auth-default-access = "deny-all";
      auth-users = [
        "vlp:$2b$10$MVZEkDBlQXkiWCbJL76O4u4khV9axN0w3a98U5yW2XnrOyCa2pjp2:admin"
      ];
      # Useful for self-hosted — set your public base URL
      base-url = "https://ntfy.vlp.fdn.fr";
    };
  };
}
