{ config
, pkgs
, ...
}:
{
  services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-contrib;
    settings = {
      extensions = {
        # Grafana Cloud : auth basique = (instance id, cle API de la stack)
        # La cle API est dans le secret grafana_otlp, l'id prometheus est ici
        "basicauth/prom".client_auth = {
          username = "737153";
          password = "\${env:GRAFANA_API_KEY}";
        };
        "basicauth/tempo".client_auth = {
          username = "\${env:GRAFANA_TEMP_USER}";
          password = "\${env:GRAFANA_API_KEY}";
        };
        "basicauth/loki".client_auth = {
          username = "\${env:GRAFANA_LOKI_USER}";
          password = "\${env:GRAFANA_API_KEY}";
        };
      };

      receivers = {
        # Reception OTLP des apps locales (traces/metrics/logs)
        otlp.protocols = {
          grpc.endpoint = "127.0.0.1:4317";
          http.endpoint = "127.0.0.1:4318";
        };
        # Logs systeme : tout le journal systemd
        journald = {
          operators = [
            {
              type = "move";
              from = "attributes._SYSTEMD_UNIT";
              to = "resource[\"service.name\"]";
              "if" = "attributes._SYSTEMD_UNIT != nil";
            }
          ];
        };
      };

      processors = {
        memory_limiter = {
          check_interval = "1s";
          limit_percentage = 75;
          spike_limit_percentage = 15;
        };
        resourcedetection.detectors = [ "system" ];
        resource.attributes = [
          {
            key = "deployment.environment.name";
            value = "maison";
            action = "upsert";
          }
        ];
        batch = { };
      };

      exporters = {
        # Traces -> Tempo (l'exporter ajoute /v1/traces)
        "otlphttp/tempo" = {
          endpoint = "https://tempo-prod-01-eu-west-0.grafana.net/otlp";
          auth.authenticator = "basicauth/tempo";
        };
        # Logs -> Loki (l'exporter ajoute /v1/logs)
        "otlphttp/loki" = {
          endpoint = "https://logs-prod-01-eu-west-0.grafana.net/otlp";
          auth.authenticator = "basicauth/loki";
        };
        # Metrics OTLP -> Prometheus Grafana Cloud (meme push URL que prom.nix)
        "prometheusremotewrite/prom" = {
          endpoint = "https://prometheus-prod-01-eu-west-0.grafana.net/api/prom/push";
          auth.authenticator = "basicauth/prom";
        };
      };

      service = {
        extensions = [ "basicauth/prom" "basicauth/tempo" "basicauth/loki" ];
        telemetry.metrics.level = "basic";
        pipelines = {
          traces = {
            receivers = [ "otlp" ];
            processors = [ "memory_limiter" "resourcedetection" "resource" "batch" ];
            exporters = [ "otlphttp/tempo" ];
          };
          metrics = {
            receivers = [ "otlp" ];
            processors = [ "memory_limiter" "resourcedetection" "resource" "batch" ];
            exporters = [ "prometheusremotewrite/prom" ];
          };
          logs = {
            receivers = [ "otlp" "journald" ];
            processors = [ "memory_limiter" "resourcedetection" "resource" "batch" ];
            exporters = [ "otlphttp/loki" ];
          };
        };
      };
    };
  };

  # Identifiants Grafana Cloud passes par systemd (le module utilise DynamicUser)
  systemd.services.opentelemetry-collector.serviceConfig.EnvironmentFile = [
    config.age.secrets.grafana_otlp.path
  ];
}
