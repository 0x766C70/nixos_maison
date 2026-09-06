{ ... }:
{
  services.filebrowser = {
    enable = true;
    settings = {
      address = "127.0.0.1";
      port = 8097;
      root = "/mnt/media/library";
      database = "/var/lib/filebrowser/database.db";
    };
  };

  # Keep shared media scope read-only from File Browser.
  systemd.services.filebrowser.serviceConfig.BindReadOnlyPaths = [ "/mnt/media/library" ];
}
