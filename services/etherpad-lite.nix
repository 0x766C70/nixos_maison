{ pkgs, lib, ... }:
let
  settings = {
    ip = "127.0.0.1";
    port = 3000;
    trustProxy = true;
    dbType = "sqlite";
    dbSettings = {
      filename = "__STATE_DIRECTORY__/db.sqlite";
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
      ${pkgs.python3}/bin/python -c 'import json, os, sys; from pathlib import Path; settings = json.loads(sys.argv[1]); state_dir = os.environ["STATE_DIRECTORY"]; settings["dbSettings"]["filename"] = settings["dbSettings"]["filename"].replace("__STATE_DIRECTORY__", state_dir); Path(state_dir, "settings.json").write_text(json.dumps(settings), encoding="utf-8")' ${lib.escapeShellArg (builtins.toJSON settings)}
    '';
    script = ''
      exec ${pkgs.etherpad-lite}/bin/etherpad-lite --settings "$STATE_DIRECTORY/settings.json"
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      WorkingDirectory = "/var/lib/etherpad-lite";
      Environment = [ "NODE_ENV=production" ];
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
