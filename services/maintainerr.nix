{ config
, lib
, inputs
, ...
}:

let
  # Maintainerr has no package in the pinned 26.05 nixpkgs (and no NixOS
  # module in any nixpkgs): pull the binary from the dedicated
  # nixpkgs-maintainerr input pinned in flake.nix (3.34.0 - restores the
  # Radarr "unmonitor and delete" action needed with Radarr 7; nixos-
  # unstable still ships 3.32.0). Keep that input narrow - never switch
  # the whole system to it.
  maintainerr = inputs.nixpkgs-maintainerr.legacyPackages.x86_64-linux.maintainerr;
in
{
  # Maintainerr is the "watched media cleanup" tool for the *arr stack:
  # rules gather matching items (e.g. movies played more than N days
  # ago in Jellyfin, minus items carrying an exclusion tag), put them in
  # a Jellyfin collection for a configurable countdown, then delete them
  # through the Radarr API - files land in the recycle bin configured
  # on Radarr (/mnt/media/.recyclebin), so deletions stay recoverable.
  # Rules run in test/dry-run mode first: no files are deleted until the
  # rule is executed for real.
  #
  # First-run setup (admin account, Jellyfin + Radarr/Sonarr API keys,
  # rules) happens in the web UI and is stored in the sqlite DB under
  # DATA_DIR - that state is backed up by backup_servarr (see
  # system/timers.nix servarrState).
  #
  # The unit does NOT join mediaServices: all deletions go through the
  # *arr HTTP APIs, so no /mnt/media bind is needed (the download-client
  # side stays with cleanuparr). The web UI listens on 6246 (upstream
  # default) and is exposed on tailscale0 only (system/firewall.nix).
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
      # Upstream's start.sh reads DATA_DIR for the app state (sqlite DB,
      # config, logs); without it the app would write next to the binary
      # in the read-only nix store.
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
      # Same hardening level as the other hand-rolled units. strict is
      # fine here (unlike cleanuparr): no NFS bind, and the
      # StateDirectory (DATA_DIR) stays writable under strict.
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
