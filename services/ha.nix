{ config
, pkgs
, ...
}:
{
  services.home-assistant = {
    enable = true;
    package = (pkgs.home-assistant.override { extraPackages = ps: [ ps.psycopg2 ]; });
    extraComponents = [
      # Components required to complete the onboarding
      "analytics"
      "google_translate"
      "radio_browser"
      "met"
      "isal"
      "shelly"
      "mqtt"
      "xiaomi_ble"
      "xiaomi_miio"
      "sonos"
      "ntfy"
      "brother"
      "immich"
      "sonarr"
      "radarr"
      "lidarr"
      "nintendo_parental_controls"
    ];
    customComponents = with pkgs.home-assistant-custom-components; [
      frigate
    ];
    config = {
      default_config = { };
      homeassistant = {
        external_url = "https://maison.766c70.com";
        # LAN-facing address; firewall.nix opens 8123 on eno1 for it.
        internal_url = "http://192.168.1.42:8123";
        name = "Paris";
        # Rounded to ~1 km on purpose: Home Assistant only needs this for
        # sun elevation and weather; the repository is public, the exact
        # street address location is nobody's business.
        latitude = "48.88";
        longitude = "2.38";
        elevation = 35;
        country = "FR";
        currency = "EUR";
        unit_system = "metric";
        time_zone = "Europe/Paris";
      };
      http = {
        use_x_forwarded_for = true;
        # Local Caddy (loopback) plus the tailnet range: proxy-766c70
        # (100.64.0.5) now forwards maison.766c70.com straight to HA over
        # the tailnet and sets X-Forwarded-For - without 100.64.0.0/10 in
        # trusted_proxies, HA answers 400 (untrusted proxy) and logs the
        # proxy IP instead of real client IPs. The tailnet only carries
        # our own devices, so the X-Forwarded-For spoofing surface stays
        # small; LAN ranges stay untrusted on purpose.
        trusted_proxies = [
          "127.0.0.1"
          "::1"
          "100.64.0.0/10"
        ];
      };
    };
  };
}
