let
  user1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBPQ5fvwLItahdBiHWbQOm7J97PzlZ5QweNk3/m0Weu+ root@maison";
  user2 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID8tl4ACfbuY+gY33fBKAu/V9UbXZVXIYSdHDNRLOjQv";
  user3 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMeZmfJWJaN1lgBWOvD2l/pOQLpNvTflIotJnGeyND+d vlp@maison";
in
{
  "prom.age".publicKeys = [ user1 ];
  "mail_infomaniak.age".publicKeys = [ user1 user2 user3 ];
  "luks_sdb1.age".publicKeys = [ user1 ];
  "mqtt.age".publicKeys = [ user1 ];
  "mqtt_sensors.age".publicKeys = [ user1 ];
  "mqtt_frigate.age".publicKeys = [ user1 ];
  "meshmap.age".publicKeys = [ user1 ];
  "liammap.age".publicKeys = [ user1 ];
  "cross_seed.age".publicKeys = [ user1 ];
  "radicale_users.age".publicKeys = [ user1 ];
  "miniflux_admin.age".publicKeys = [ user1 ];
  "syncthing.age".publicKeys = [ user1 ];
  "webguest.age".publicKeys = [ user1 ];
  "dns_infomaniak.age".publicKeys = [ user1 ];
  "murmur.age".publicKeys = [ user1 ];
  # OpenVPN FDN configuration (fdn.conf): contains the account
  # credentials, hence root-only like the other root-read secrets.
  "fdn_vpn.age".publicKeys = [ user1 ];
  # botbot_news config.json (LLM api keys, ntfy password, Miniflux
  # token): read by the system botbot user only.
  "botbot.age".publicKeys = [ user1 ];
  # ntfy credentials for this host's notification identity ("maison"
  # user, one topic per alert type), read by root-run services only:
  # currently pentest-fetch publishing on the pentest_report topic.
  "ntfy_maison.age".publicKeys = [ user1 ];
  # Vaultwarden environment file (ADMIN_TOKEN, argon2 PHC form):
  # read by the vaultwarden service user only.
  "vaultwarden.age".publicKeys = [ user1 ];
  # Recyclarr EnvironmentFile with the *arr API keys, read by the
  # recyclarr-sync service user only.
  "recyclarr-env.age".publicKeys = [ user1 ];
  # Maintainerr UI/API key (the app is single-user, API-key auth): let
  # the interactive user read it at /run/agenix/maintainerr-apikey.
  "maintainerr-apikey.age".publicKeys = [ user1 ];
}
