{ config
, pkgs
, ...
}:
{
  # The whole monitoring stack talks to itself and pushes to Grafana
  # Cloud: the exporter is scraped over localhost and the server
  # remote-writes upstream. Nothing needs to reach either port from
  # outside, so both bind explicitly to localhost (double barrier with
  # the interface firewall, per the doctrine in system/firewall.nix).
  # To inspect Prometheus' UI, tunnel: ssh -L 9090:localhost:9090.
  services.prometheus.exporters.node = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 9000;
    enabledCollectors = [ "systemd" ];
    extraFlags = [ "--collector.ethtool" "--collector.softirqs" "--collector.tcpstat" "--collector.wifi" ];
  };

  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    globalConfig.scrape_interval = "10s"; # "1m"
    checkConfig = "syntax-only";
    scrapeConfigs = [
      {
        job_name = "maison_node";
        static_configs = [{
          targets = [ "localhost:${toString config.services.prometheus.exporters.node.port}" ];
        }];
      }
    ];
    remoteWrite = [
      {
        url = "https://prometheus-prod-01-eu-west-0.grafana.net/api/prom/push";
        basic_auth = {
          username = "737153";
          password_file = config.age.secrets.prom.path;
        };
      }
    ];
  };

}
