{ config
, pkgs
, inputs
, ...
}:
{
  services.home-assistant = {
    enable = true;
    package = (inputs.nixpkgs-ha.legacyPackages.x86_64-linux.home-assistant.override { extraPackages = ps: [ ps.psycopg2 ]; });
    extraComponents = [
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
      "ibeacon"
      "acaia"
    ];
    customComponents = with inputs.nixpkgs-ha.legacyPackages.x86_64-linux.home-assistant-custom-components; [
      frigate
    ];
    config = {
      default_config = { };
      homeassistant = {
        external_url = "https://maison.766c70.com";
        internal_url = "http://192.168.1.42:8123";
        name = "Paris";
        latitude = "48.88";
        longitude = "2.38";
        elevation = 35;
        country = "FR";
        currency = "EUR";
        unit_system = "metric";
        time_zone = "Europe/Paris";
      };
    };
  };
}
