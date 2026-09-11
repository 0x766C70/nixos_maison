{ pkgs, ... }:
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
      printf '%s\n' '${builtins.toJSON settings}' \
        | ${pkgs.gnused}/bin/sed "s#__STATE_DIRECTORY__#$STATE_DIRECTORY#g" \
        > "$STATE_DIRECTORY/settings.json"
    '';
    script = ''
      exec ${pkgs.etherpad-lite}/bin/etherpad-lite --settings "$STATE_DIRECTORY/settings.json"
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      WorkingDirectory = "${pkgs.etherpad-lite}/lib/etherpad-lite";
      Environment = [ "NODE_ENV=production" ];
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
