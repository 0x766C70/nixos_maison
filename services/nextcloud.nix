{ config
, pkgs
, lib
, ...
}:
let
  publicFqdn = "nuage.vlp.fdn.fr";
in {
  services.nextcloud = {
    enable = true;
    package = pkgs.nextcloud33;
    hostName = publicFqdn;
    database.createLocally = true;
    configureRedis = true;
    maxUploadSize = "1G";
    https = true;
    autoUpdateApps.enable = true;
    config = {
      adminpassFile = config.age.secrets.nextcloud.path;
      dbtype = "pgsql";
    };
    settings = {
      overwriteHost = publicFqdn;
      overwriteProtocol = "https";
      default_phone_region = "FR";
      trusted_domains = [
        publicFqdn
        "maison.vlpnet.hs.766c70.com"
      ];
      trusted_proxies = [
        "127.0.0.1"
        "::1"
        "192.168.1.42"
      ];
      forwarded_for_headers = [
        "HTTP_X_FORWARDED_FOR"
        "HTTP_X_REAL_IP"
      ];
      log_type = "file";
      memories.exiftool = "${lib.getExe pkgs.exiftool}";
      enabledPreviewProviders = [
        "OC\\Preview\\BMP"
        "OC\\Preview\\PDF"
        "OC\\Preview\\Movie"
        "OC\\Preview\\GIF"
        "OC\\Preview\\JPEG"
        "OC\\Preview\\Krita"
        "OC\\Preview\\MarkDown"
        "OC\\Preview\\MP3"
        "OC\\Preview\\OpenDocument"
        "OC\\Preview\\PNG"
        "OC\\Preview\\TXT"
        "OC\\Preview\\XBitmap"
        "OC\\Preview\\HEIC"
      ];
    };
    extraApps = {
      inherit (config.services.nextcloud.package.packages.apps) news bookmarks contacts calendar tasks cookbook notes memories previewgenerator deck recognize;
    };
    extraAppsEnable = true;
    phpOptions."opcache.interned_strings_buffer" = "13";
  };
  services.nginx.virtualHosts.${config.services.nextcloud.hostName}.listen = [{ addr = "127.0.0.1"; port = 8080; }];
  
  systemd.services.phpfpm-nextcloud.serviceConfig = {
    DeviceAllow = "/dev/dri/renderD128 rw";
    PrivateDevices = lib.mkForce false;
  };

}
