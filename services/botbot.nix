{ config
, botbotNewsPkg
, lib
, ...
}:
let
  # One timer per Miniflux category. The even/odd-hour split keeps the
  # Tech and News digests from colliding, and the systemd-side
  # randomized delay replaces the script's internal "sleep 0-30min"
  # (run with -d): the digest lands somewhere within the half hour
  # after the planned time, which reads far less metronomic on the
  # phone than an exact hourly ping.
  digests = [
    {
      category = "Tech";
      # 08, 10, 12 ... 22
      onCalendar = "*-*-* 08/2:00";
    }
    {
      category = "News";
      # 09, 11, 13 ... 19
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

  # Template unit: the instance name (%i) is the Miniflux category.
  systemd.services."botbot-news@" = {
    description = "botbot_news digest for category %i";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # The backup-failure-notification template sends mail on failure -
    # here a lost digest means the family lost its news, quietly.
    onFailure = [ "backup-failure-notification@%n.service" ];

    serviceConfig = {
      Type = "oneshot";
      User = "botbot";
      Group = "botbot";
      # %i (the instance name = the Miniflux category) is only
      # expanded by systemd in ExecStart itself, never inside script
      # blocks - using script= passed a literal "%i" to botbot-news.
      # -d skips the internal randomized sleep; systemd handles randomization.
      ExecStart = "${botbotNewsPkg}/bin/botbot-news -d %i";
      # The script resolves ${HOME}/.config/botbot/config.json.
      # Mount the agenix secret there, read-only, instead of copying
      # it around: one source of truth, no world-readable copies.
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
