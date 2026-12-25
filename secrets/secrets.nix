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
  "fdn_vpn.age".publicKeys = [ user1 ];
  "botbot.age".publicKeys = [ user1 ];
  "ntfy_maison.age".publicKeys = [ user1 ];
  "vaultwarden.age".publicKeys = [ user1 ];
  "recyclarr-env.age".publicKeys = [ user1 ];
  "maintainerr-apikey.age".publicKeys = [ user1 ];
}
