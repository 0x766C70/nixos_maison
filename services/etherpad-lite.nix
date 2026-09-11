{ pkgs, ... }:
let
  settings = {
    ip = "127.0.0.1";
    port = 3000;
    trustProxy = true;
    dbType = "sqlite";
    dbSettings = {
      filename = "\${STATE_DIRECTORY}/db.sqlite";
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
    after = [ "network.target" ];

    preStart = ''
      cat > "$RUNTIME_DIRECTORY/settings.json" <<EOF
      ${builtins.toJSON settings}
      EOF
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      RuntimeDirectory = "etherpad-lite";
      WorkingDirectory = "${pkgs.etherpad-lite}/lib/etherpad-lite";
      ExecStart = "${pkgs.etherpad-lite}/bin/etherpad-lite --settings %t/etherpad-lite/settings.json";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
