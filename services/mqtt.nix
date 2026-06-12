{ config
, pkgs
, ...
}:
{
  services.mosquitto = {
    enable = true;
    listeners = [
      {
        users.meshdevices = {
          acl = [
            "readwrite msh/#"
          ];
          password = "${config.age.secrets.mqtt.path}";
        };
      }
    ];
    bridges."mqtt_meshtastic.org" = {
      addresses = [{
        address = "mqtt.meshtastic.org";
        port = 1883;
      }];
      topics = [
        "msh/+/2/map/# out 0"
        "msh/# out 0"
      ];
      settings = {
        remote_username = "meshdev";
        remote_password = "${config.age.secrets.meshmap.path}";
        bridge_protocol_version = "mqttv311";
        bridge_insecure = false;
        cleansession = true;
        notifications = false;
        start_type = "automatic";
        #use_identity_as_username = false;
        try_private = true;
        restart_timeout = "10";
      };
    };
    bridges."mqtt_meshtastic_liamcottle_net" = {
      addresses = [{
        address = "mqtt.meshtastic.liamcottle.net";
        port = 1883;
      }];
      topics = [
        "msh/+/2/map/# out 0"
        "msh/# out 0"
      ];
      settings = {
        remote_username = "uplink";
        remote_password = "${config.age.secrets.liammap.path}";
        bridge_protocol_version = "mqttv311";
        bridge_insecure = false;
        cleansession = true;
        notifications = false;
        start_type = "automatic";
        #use_identity_as_username = false;
        try_private = true;
        restart_timeout = "10";
      };
    };
  };
}
