{ config, ... }:
{
  services.miniflux = {
    enable = true;
    config = {
      LISTEN_ADDR = "127.0.0.1:8080";
      BASE_URL = "https://rss.766c70.com";
    };
    adminCredentialsFile = config.age.secrets.miniflux_admin.path;
  };
}
