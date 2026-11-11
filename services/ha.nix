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
        # Only the local Caddy reverse proxy actually forwards requests;
        # trusting whole network ranges here only widened the
        # X-Forwarded-For spoofing surface (any LAN client could claim
        # another origin in logs and ban logic).
        trusted_proxies = [
          "127.0.0.1"
          "::1"
        ];
      };
    };
  };
}
