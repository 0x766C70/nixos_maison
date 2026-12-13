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
    # Read by root-run msmtp units only (see system/msmtp.nix); it must
    # not be readable by the interactive user.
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
    # Infomaniak API token for the ACME DNS-01 challenge (scopes
    # domain:read, dns:read, dns:write). Read by the caddy unit via
    # EnvironmentFile (system/caddy.nix). Content format:
    #   INFOMANIAK_API_TOKEN=<token>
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
  # OpenVPN FDN client configuration, read by the root-run
  # openvpn-officeVPN service (configuration.nix). Replaces the
  # plaintext /root/fdn.conf that a fresh machine would not have.
  age.secrets.fdn_vpn = {
    file = ./fdn_vpn.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };
  # botbot_news config.json (LLM api keys, ntfy password, Miniflux
  # token), bind-mounted read-only into the botbot-news@ services.
  age.secrets.botbot = {
    file = ./botbot.age;
    owner = "botbot";
    group = "botbot";
    mode = "0400";
  };
  # ntfy credentials for this host's notification identity (user
  # "maison", one ntfy topic per alert type so the phone can filter
  # them). Currently consumed by systemd (LoadCredential of
  # pentest-analyze.service, which pings the pentest_report topic only
  # when a remediation PR is actually opened); other consumers can
  # reuse the same credential mechanism for their own topics.
  age.secrets.ntfy_maison = {
    file = ./ntfy_maison.age;
    owner = "root";
    group = "root";
    mode = "0400";
  };
  # Vaultwarden environment file (ADMIN_TOKEN in argon2 PHC form):
  # read by the vaultwarden service user only.
  age.secrets.vaultwarden = {
    file = ./vaultwarden.age;
    owner = "vaultwarden";
    group = "vaultwarden";
    mode = "0400";
  };
  # Recyclarr environment file (RADARR_API_KEY, SONARR_API_KEY):
  # consumed as EnvironmentFile by recyclarr-sync.service, so the *arr
  # API keys never appear in the git-tracked recyclarr.yml.
  age.secrets.recyclarr-env = {
    file = ./recyclarr-env.age;
    owner = "recyclarr";
    group = "recyclarr";
    mode = "0400";
  };
  # Maintainerr UI/API key: the interactive user logs into the web UI
  # (port 6246) with it, so it is readable by vlp at runtime.
  age.secrets.maintainerr-apikey = {
    file = ./maintainerr-apikey.age;
    owner = "vlp";
    group = "users";
    mode = "0400";
  };
}
