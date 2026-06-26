{ config
, pkgs
, ...
}:
{
{
  services.immich = {
    enable = true;
    port = port;
    host = "0.0.0.0"; # Makes it accessible on your network
    mediaLocation = "/var/lib/immich"; # Ensure this has enough space
    openFirewall = true; # Auto-opens the port
  };
}
}
