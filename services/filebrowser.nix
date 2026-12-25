{ lib
, inputs
, ...
}:
{
  services.filebrowser = {
    enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.filebrowser;
    settings = {
      address = "127.0.0.1";
      port = 8097;
      root = "/mnt/media/library";
      database = "/var/lib/filebrowser/database.db";
    };
  };

  systemd.tmpfiles.settings.filebrowser."/mnt/media/library".d = {
    user = lib.mkForce "vlp";
    group = lib.mkForce "servarr";
    mode = lib.mkForce "0771";
  };


  systemd.services.filebrowser.serviceConfig = {
    BindReadOnlyPaths = [ "/mnt/media/library" ];
    ProtectSystem = "strict";
    PrivateTmp = true;
    ProtectHome = true;
    ProtectClock = true;
    ProtectHostname = true;
    ProtectKernelLogs = true;
    ProtectProc = "invisible";
    RemoveIPC = true;
  };
}
