{ config
, botbotNewsPkg
, lib
, ...
}:
let
  digests = [
    {
      category = "Tech";
      onCalendar = "*-*-* 08/2:00";
    }
    {
      category = "News";
      onCalendar = "*-*-* 09/2:00";
    }
  ];

  botbotHome = "/var/lib/botbot";
in
{
  users.users.botbot = {
    isSystemUser = true;
    group = "botbot";
    description = "botbot news digest";
    home = botbotHome;
    createHome = false;
  };
  users.groups.botbot = { };

  systemd.tmpfiles.rules = [
    "d ${botbotHome} 0750 botbot botbot - -"
    "d ${botbotHome}/.config/botbot 0750 botbot botbot - -"
  ];

  systemd.services."botbot-news@" = {
    description = "botbot_news digest for category %i";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    onFailure = [ "backup-failure-notification@%n.service" ];

    serviceConfig = {
      Type = "oneshot";
      User = "botbot";
      Group = "botbot";
      ExecStart = "${botbotNewsPkg}/bin/botbot-news -d %i";
      BindReadOnlyPaths =
        "${config.age.secrets.botbot.path}:${botbotHome}/.config/botbot/config.json";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
      CapabilityBoundingSet = "";
    };
  };

  systemd.timers = builtins.listToAttrs (builtins.map
    (d: {
      name = "botbot-news@${d.category}";
      value = {
        description = "botbot_news digest timer for ${d.category}";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = d.onCalendar;
          RandomizedDelaySec = "30m";
          Persistent = true;
          Unit = "botbot-news@${d.category}.service";
        };
      };
    })
    digests);
}
