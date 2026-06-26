{ config
, pkgs
, ...
}:
{
  services.immich = {
    enable = true;
    port = 2283;
    host = "0.0.0.0"; # Makes it accessible on your network
    accelerationDevices = null;
    mediaLocation = "/mnt/pictures/"; # Ensure this has enough space
  };
}
