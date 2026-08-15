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
          passwordFile = config.age.secrets.mqtt.path;
        };
        users.sensors = {
          acl = [
            "readwrite sensors/#"
          ];
          passwordFile = config.age.secrets.mqtt_sensors.path;
        };
        users.frigate = {
          acl = [
            "readwrite frigate/#"
            "readwrite test/#"
          ];
          passwordFile = config.age.secrets.mqtt_frigate.path;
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
        # Public password
        remote_password = "large4cats";
        bridge_protocol_version = "mqttv311";
        bridge_insecure = false;
        cleansession = true;
        notifications = false;
        start_type = "automatic";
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
        # Public Password
        remote_password = "uplink";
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
