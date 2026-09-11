{ pkgs, ... }:
let
  settings = {
    ip = "127.0.0.1";
    port = 3000;
    trustProxy = true;
    dbType = "sqlite";
    dbSettings = {
      filename = "$STATE_DIRECTORY/db.sqlite";
    };
  };
  settingsFile = pkgs.writeText "etherpad-lite-settings.json" (builtins.toJSON settings);
in
{
  users.groups.etherpad-lite = { };
  users.users.etherpad-lite = {
    isSystemUser = true;
    group = "etherpad-lite";
    home = "/var/lib/etherpad-lite";
    createHome = true;
  };

  systemd.services.etherpad-lite = {
    description = "Etherpad Lite collaborative editor";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      WorkingDirectory = "${pkgs.etherpad-lite}/lib/etherpad-lite";
      ExecStart = "${pkgs.etherpad-lite}/bin/etherpad-lite --settings ${settingsFile}";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
