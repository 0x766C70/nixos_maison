{ config
, pkgs
, lib
, ...
}:
{
  services.transmission = {
    enable = true;
    package = pkgs.transmission_4;
    webHome = pkgs.flood-for-transmission;
    settings = {
      incomplete-dir = "/mnt/downloads/.incomplete/";
      download-dir = "/mnt/downloads/";
      ReadWritePaths = lib.mkAfter  ["/mnt/tvshows" "/mnt/audio" "/mnt/ebooks" "/mnt/docu" "/mnt/games" "/mnt/movies" "/mnt/animations"];
      rpc-bind-address = "0.0.0.0";
      rpc-host-whitelist = "maison.vlpnet.hs.766c70.com";
      rpc-whitelist = "127.0.0.1,100.64.0.4,100.64.0.7,100.64.0.1,100.64.0.10,100.64.0.3";
      peer-port = 51413;
      peer-port-random-on-start = false;
      utp-enabled = true;
      dht-enabled = true; # Distributed Hash Table — finds peers without a tracker
      pex-enabled = true; # Peer Exchange — peers share their peer lists with you
      lpd-enabled = true; # Local Peer Discovery — useful on LAN
    };
  };

  # The NixOS transmission module locks the daemon inside a hardened systemd
  # sandbox with ReadWritePaths set only to download-dir and incomplete-dir.
  # Any path outside that list gets an EACCES at the kernel level regardless
  # of filesystem ACLs.  Add every NFS share Transmission may write to here.
  systemd.services.transmission = {
    serviceConfig = {
      ReadWritePaths = lib.mkAfter [ "/mnt/tvshows" ];
    };
  };
}
