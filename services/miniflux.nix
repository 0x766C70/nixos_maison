{ config, inputs, ... }:
{
  services.miniflux = {
    enable = true;
    # 2.3.5 from nixpkgs-unstable (26.05 pin ships 2.3.1); patch release.
    # Drop the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.miniflux;
    config = {
      LISTEN_ADDR = "127.0.0.1:8080";
      BASE_URL = "https://rss.766c70.com";
    };
    adminCredentialsFile = config.age.secrets.miniflux_admin.path;
  };
}
