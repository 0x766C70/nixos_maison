{ inputs, ... }:
{
  services.immich = {
    enable = true;
    package = inputs.nixpkgs-immich.legacyPackages.x86_64-linux.immich;
    port = 2283;
    host = "0.0.0.0";
    accelerationDevices = [ "char-drm" ];
    mediaLocation = "/mnt/pictures";
  };

  systemd.services.immich-server.serviceConfig.BindPaths = [ "/mnt/pictures" ];
}
