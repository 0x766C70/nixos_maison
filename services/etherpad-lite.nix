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
      if [ ! -d "$STATE_DIRECTORY/node_modules" ]; then
        cp -R --no-preserve=mode,ownership \
          ${pkgs.etherpad-lite}/lib/etherpad-lite/node_modules \
          ${pkgs.etherpad-lite}/lib/etherpad-lite/ui \
          ${pkgs.etherpad-lite}/lib/etherpad-lite/src \
          ${pkgs.etherpad-lite}/lib/etherpad-lite/doc \
          ${pkgs.etherpad-lite}/lib/etherpad-lite/admin \
          "$STATE_DIRECTORY/"
      fi

      printf '%s\n' '${builtins.toJSON settings}' > "$STATE_DIRECTORY/settings.json"
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      WorkingDirectory = "/var/lib/etherpad-lite";
      ExecStart = "${pkgs.nodejs}/bin/node --require ./node_modules/tsx/cjs ./node_modules/ep_etherpad-lite/node/server.ts --settings ./settings.json";
      Environment = [
        "NODE_ENV=production"
        "NODE_PATH=/var/lib/etherpad-lite/node_modules:/var/lib/etherpad-lite/node_modules/ep_etherpad-lite/node_modules"
      ];
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
