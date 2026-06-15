{ ... }:
{
  age.identityPaths = [ "/root/.ssh/id_ed25519" ];
  age.secrets.nextcloud = {
    file = ./nextcloud.age;
    owner = "nextcloud";
    group = "nextcloud";
  };
  age.secrets.prom = {
    file = ./prom.age;
    owner = "prometheus";
    group = "prometheus";
  };
  age.secrets.mail_infomaniak = {
    file = ./mail_infomaniak.age;
    owner = "vlp";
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
    owner = "cross-seed";
    group = "cross-seed";
    mode = "0400";
  };
}
