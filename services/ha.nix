{ config
, pkgs
, inputs
, ...
}:
{
  services.home-assistant = {
    enable = true;
    # 2026.12.3 from the dedicated nixpkgs-ha input pinned in flake.nix
    # (26.05 ships 2026.5.4, nixos-unstable 2026.11.2). The frigate
    # custom component must come from the same input so its version
    # matches the HA core version (5.16.0). All extraComponents below
    # were verified to still exist in 2026.12.3. HA state under
    # /var/lib/home-assistant migrates itself at startup. Drop the
    # override when an input catches up.
    package = (inputs.nixpkgs-ha.legacyPackages.x86_64-linux.home-assistant.override { extraPackages = ps: [ ps.psycopg2 ]; });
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
    customComponents = with inputs.nixpkgs-ha.legacyPackages.x86_64-linux.home-assistant-custom-components; [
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
