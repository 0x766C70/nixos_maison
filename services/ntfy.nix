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
        "vlp:$2b$12$GlkHeg54e3pYhBMkbHT3jexjww3Y3zm.BlbfLoLfkVhbh6SaaMCdO:admin"
        "botbot:$2b$12$jdkS7Un/muN78gnfZos2gu0qpjz4NXHKzWTTSkUKkj.PUe8EUmR7K:user"
        "garance:$2b$12$9CvUjM3bdd/avO97XjydtOJJ26enXihKOoQSYJwQaUsCbGYJpuAom:user"
      ];
      # Useful for self-hosted — set your public base URL
      base-url = "https://ntfy.766c70.com";
    };
  };
}
