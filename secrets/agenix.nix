{ ... }:
{
  age.identityPaths = [ "/root/.ssh/id_ed25519" ];
  age.secrets.prom = {
    file = ./prom.age;
    owner = "prometheus";
    group = "prometheus";
  };
  age.secrets.mail_infomaniak = {
    file = ./mail_infomaniak.age;
    owner = "root";
    group = "root";
  };
  age.secrets.luks_sdb1 = {
    file = ./luks_sdb1.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };
  age.secrets.mqtt = {
    file = ./mqtt.age;
    owner = "mosquitto";
    group = "mosquitto";
    mode = "0400";
  };
  age.secrets.mqtt_sensors = {
    file = ./mqtt_sensors.age;
    owner = "mosquitto";
    group = "mosquitto";
    mode = "0400";
  };
  age.secrets.mqtt_frigate = {
    file = ./mqtt_frigate.age;
    owner = "mosquitto";
    group = "mosquitto";
    mode = "0400";
  };
  age.secrets.meshmap = {
    file = ./meshmap.age;
    owner = "mosquitto";
    group = "mosquitto";
    mode = "0400";
  };
  age.secrets.liammap = {
    file = ./liammap.age;
    owner = "mosquitto";
    group = "mosquitto";
    mode = "0400";
  };
  age.secrets.cross_seed = {
    file = ./cross_seed.age;
    owner = "servarr";
    group = "servarr";
    mode = "0400";
  };
  age.secrets.radicale_users = {
    file = ./radicale_users.age;
    owner = "radicale";
    group = "radicale";
    mode = "0400";
  };
  age.secrets.miniflux_admin = {
    file = ./miniflux_admin.age;
    owner = "miniflux";
    group = "miniflux";
    mode = "0400";
  };
  age.secrets.syncthing = {
    file = ./syncthing.age;
    owner = "syncthing";
    group = "syncthing";
    mode = "0400";
  };
  age.secrets.webguest = {
    file = ./webguest.age;
    owner = "caddy";
    group = "caddy";
    mode = "0400";
  };
  age.secrets.dns_infomaniak = {
    file = ./dns_infomaniak.age;
    owner = "caddy";
    group = "caddy";
    mode = "0400";
  };
  age.secrets.murmur = {
    file = ./murmur.age;
    owner = "murmur";
    group = "murmur";
    mode = "0400";
  };
  age.secrets.fdn_vpn = {
    file = ./fdn_vpn.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };
  age.secrets.botbot = {
    file = ./botbot.age;
    owner = "botbot";
    group = "botbot";
    mode = "0400";
  };
  age.secrets.ntfy_maison = {
    file = ./ntfy_maison.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };
  age.secrets.vaultwarden = {
    file = ./vaultwarden.age;
    owner = "vaultwarden";
    group = "vaultwarden";
    mode = "0400";
  };
  age.secrets.recyclarr-env = {
    file = ./recyclarr-env.age;
    owner = "recyclarr";
    group = "recyclarr";
    mode = "0400";
  };
  age.secrets.maintainerr-apikey = {
    file = ./maintainerr-apikey.age;
    owner = "vlp";
    group = "users";
    mode = "0400";
  };
}
