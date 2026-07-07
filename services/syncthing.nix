{ config
, pkgs
, tailscaleIP
, ...
}:
{
  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    guiAddress = "${tailscaleIP}:8384";
    dataDir = "/mnt/data/";
    guiPasswordFile = config.age.secrets.syncthing.path;
    settings = {
      gui.user = "vlp";
    };
    devices = {
      "maison" = { id = "VNRGVDJ-FMZSOFU-3XGLCOX-B4CLROH-2N3YZ3N-5OUKBTS-IWZPMKJ-MPKLOQZ"; };
      "pixel" = { id = "JDSJH4Z-O4ZDJZ3-JFQINTF-ZVQ2C4R-EXU2UK7-MPTQOYL-2MDWC5I-JWGOGQ3"; };
      "laptop" = { id = "CQTDKIV-6US3YSB-44JSGTR-JEHQNNE-QMWUAEW-SDZFRPJ-MQUQPZ2-L6NUOQU"; };
    };
    folders = {
      "Documents" = {
        path = "~/documents_perso";
        devices = [ "maison" "pixel" "laptop"];
      };
      "Documents_mifa" = {
        path = "~/documents_mifa";
        devices = [ "maison" "pixel" "laptop"];
      };
    };
  };
}
