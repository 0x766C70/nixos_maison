{ config
, pkgs
, inputs
, tailscaleIP
, ...
}:
{
  services.syncthing = {
    enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.syncthing;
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

  systemd.services = {
    syncthing = {
      serviceConfig = {
        BindPaths = [ "/mnt/data" ];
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
