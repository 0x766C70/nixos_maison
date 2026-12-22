{ config
, pkgs
, inputs
, tailscaleIP
, ...
}:
{
  services.syncthing = {
    enable = true;
    # 2.1.7 from nixpkgs-unstable (26.05 pin ships 2.0.15); minor release.
    # Drop the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.syncthing;
    # openDefaultPorts=true opens 22000 and the local-discovery ports on
    # ALL interfaces (Incus bridge and FDN VPN public IP included). The
    # ports are scoped to eno1 and tailscale0 in system/firewall.nix;
    # remote sync falls back to relays if direct connection is blocked.
    openDefaultPorts = false;
    guiAddress = "${tailscaleIP}:8384";
    dataDir = "/mnt/data";
    guiPasswordFile = config.age.secrets.syncthing.path;
    settings = {
      gui.user = "vlp";
      devices = {
        "maison" = { id = "VNRGVDJ-FMZSOFU-3XGLCOX-B4CLROH-2N3YZ3N-5OUKBTS-IWZPMKJ-MPKLOQZ"; };
        "pixel" = { id = "JDSJH4Z-O4ZDJZ3-JFQINTF-ZVQ2C4R-EXU2UK7-MPTQOYL-2MDWC5I-JWGOGQ3"; };
        "laptop" = { id = "CQTDKIV-6US3YSB-44JSGTR-JEHQNNE-QMWUAEW-SDZFRPJ-MQUQPZ2-L6NUOQU"; };
        "mifa" = { id = "CQP2TPJ-EUNHS67-GC6ADQQ-QLZFGV7-NLZ2NOQ-3HZISFT-ELUSCB2-RCR6LQD"; };
      };
      folders = {
        "Documents" = {
          path = "~/documents_perso";
          devices = [ "maison" "pixel" "laptop" "mifa" ];
        };
        "Documents_mifa" = {
          path = "~/documents_mifa";
          devices = [ "maison" "pixel" "laptop" "mifa" ];
        };
      };
    };
  };

  # Syncthing keeps everything on the NAS: the synced folders, and also the
  # config and index database (dataDir/.config/syncthing, see the module's
  # configDir default). Bind the NFS mount into both units so they wait for
  # the export at start and cannot silently fall back to writing to the
  # local mountpoint directory while the NAS is down.
  systemd.services = {
    syncthing = {
      serviceConfig = {
        BindPaths = [ "/mnt/data" ];
        # Defense in depth on top of the module's hardening (PrivateUsers,
        # MemoryDenyWriteExecute, PrivateDevices, ...): the only writable
        # path left is the mount.
        ProtectSystem = "strict";
        ReadWritePaths = [ "/mnt/data" ];
        ProtectHome = true;
      };
    };
    syncthing-init = {
      serviceConfig.BindPaths = [ "/mnt/data" ];
    };
  };
}
