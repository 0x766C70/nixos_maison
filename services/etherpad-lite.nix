{ pkgs, ... }:
let
  settings = {
    ip = "127.0.0.1";
    port = 3000;
    trustProxy = true;
    dbType = "sqlite";
    dbSettings = {
      filename = "/var/lib/etherpad-lite/db.sqlite";
    };
  };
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
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    preStart = ''
      printf '%s\n' '${builtins.toJSON settings}' > "$STATE_DIRECTORY/settings.json"
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      WorkingDirectory = "/var/lib/etherpad-lite";
      ExecStart = "${pkgs.etherpad-lite}/bin/etherpad-lite --settings /var/lib/etherpad-lite/settings.json";
      Environment = [ "NODE_ENV=production" ];
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
