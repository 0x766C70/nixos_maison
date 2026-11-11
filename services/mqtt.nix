{ config
, pkgs
, ...
}:
{
  services.mosquitto = {
    enable = true;
    listeners = [
      {
        # Local broker. Binds all interfaces but the firewall only
        # exposes 1883 on tun0 (the VPN) so Home Assistant on azul can
        # reach it; LAN, Tailscale and WAN cannot. Anonymous access is
        # refused by the password-file auth plugin - keep it explicit so
        # a change of defaults (module or upstream) cannot silently
        # reopen the broker. User passwords come from agenix via
        # systemd credentials and never reach the Nix store.
        settings.allow_anonymous = false;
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
          ];
          passwordFile = config.age.secrets.mqtt_frigate.path;
        };
      }
    ];
    # Uplinks to the public Meshtastic brokers. remote_username and
    # remote_password are the documented PUBLIC credentials of these
    # brokers (meshdev/large4cats and uplink/uplink), so keeping them
    # here as plaintext is fine - they carry no secret value.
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
        remote_password = "uplink";
        bridge_protocol_version = "mqttv311";
        bridge_insecure = false;
        cleansession = true;
        notifications = false;
        start_type = "automatic";
        try_private = true;
        restart_timeout = "10";
      };
    };
  };
}
