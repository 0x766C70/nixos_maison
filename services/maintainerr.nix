{ config
, lib
, inputs
, ...
}:

let
  maintainerr = inputs.nixpkgs-maintainerr.legacyPackages.x86_64-linux.maintainerr;
in
{
  systemd.services.maintainerr = {
    description = "Maintainerr - rules-based cleanup of watched media (Jellyfin + *arr)";
    after = [
      "network-online.target"
      "jellyfin.service"
      "radarr.service"
      "sonarr.service"
    ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      DATA_DIR = "/var/lib/maintainerr";
      TZ = "Europe/Paris";
    };

    serviceConfig = {
      Type = "exec";
      User = "maintainerr";
      Group = "maintainerr";
      ExecStart = "${maintainerr}/bin/maintainerr";
      StateDirectory = "maintainerr";
      StateDirectoryMode = "0750";
      Restart = "on-failure";
      RestartSec = "10s";
      UMask = "0027";
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      CapabilityBoundingSet = "";
    };
  };
}
