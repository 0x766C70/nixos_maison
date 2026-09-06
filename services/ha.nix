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
      default_config = {
      };
      homeassistant = {
        external_url = "https://maison.766c70.com";
        internal_url = "http://192.168.1.42:8123";
        name = "Paris";
        latitude = "48.8830";
        longitude = "2.3820";
        elevation = 35;
        country = "FR";
        currency = "EUR";
        unit_system = "metric";
        time_zone = "Europe/Paris";
      };
      http = {
        use_x_forwarded_for = true;
        trusted_proxies = [
          "127.0.0.1" # localhost (Caddy reverse proxy)
          "::1" # localhost IPv6
          "192.168.1.0/24" # Paris network
          "192.168.2.0/24" # Azul network
          "100.64.0.0/10" # Tailscale CGNAT range
        ];
      };
    };
  };
}
