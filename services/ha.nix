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
      # Loaded via config entries / discovery but absent from the master
      # module's defaultIntegrations: without them their requirements
      # (ibeacon_ble, aioacaia) are not in the package and the integrations
      # fail to load with ModuleNotFoundError at boot.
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
      # NOTE: no `http:` block here on purpose. Since 2026.12 the http
      # integration is UI-managed (Settings > System > Network, stored in
      # .storage) and the YAML form is deprecated (removed in 2027.2).
      # The values were imported to .storage at the 2026.12.3 upgrade:
      # use_x_forwarded_for=true, trusted_proxies = 127.0.0.1, ::1 and
      # 100.64.0.0/10 (tailnet: proxy-766c70 forwards maison.766c70.com
      # over the tailnet and sets X-Forwarded-For; without the tailnet
      # range in trusted_proxies HA answers 400 and logs the proxy IP).
      # On a from-scratch install, re-enter them in the UI once - see
      # docs/disaster-recovery.md phase 4.
    };
  };
}
