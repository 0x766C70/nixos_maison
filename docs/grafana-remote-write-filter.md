# Mémo pour azul et proxy-766c70 — filtre des métriques envoyées à Grafana Cloud (2026-12-25)

À destination des opérateurs d'azul (100.64.0.13) et de proxy-766c70 (83.228.242.159).
Objectif : appliquer sur les 3 hosts le même filtre de métriques poussées vers
Grafana Cloud, posé ce jour sur maison (commit `8a48f9e`, `system/prom.nix`).

## Pourquoi
Grafana Cloud facture/limite l'ingestion. On ne pousse que les séries utiles aux
dashboards ; prometheus local continue d'ingérer toutes les séries node-*.

## Ce qui a été fait sur maison
Dans `system/prom.nix`, bloc `services.prometheus.remoteWrite` : ajout d'un
`write_relabel_configs` en keep-list (une seule règle `keep` — tout le reste est
dropped) :

```nix
write_relabel_configs = [
  {
    source_labels = [ "__name__" ];
    regex = "node_(cpu_seconds_total|load1|load5|load15|procs_running|procs_blocked|memory_Mem(Total|Available|Free|Buffers|Cached)_bytes|memory_Swap(Total|Free)_bytes|filesystem_(avail|size|free)_bytes|disk_(read|written)_bytes_total|disk_(reads|writes)_completed_total|disk_io_time_seconds_total|disk_io_now|network_(receive|transmit)_(bytes|packets|errs|drop)_total|hwmon_temp_(celsius|max_celsius|crit_celsius)|thermal_zone_temp|systemd_unit_state|uname_info|boot_time_seconds|time_seconds|netstat_|sockstat_)";
    action = "keep";
  }
];
```

Règle importante : prometheus ancre le regex (comportement RE2) — la keep-list
ci-dessus match les noms complets. Ne pas chaîner plusieurs règles `keep`
(la première règle `keep` droppe tout ce qui ne matche pas, les suivantes ne
voient plus rien).

## À faire sur azul et proxy-766c70

1. Copier le bloc `write_relabel_configs` ci-dessus dans le `remoteWrite` de leur
   `system/prom.nix` (ou équivalent) — adapter si leur remote write a plusieurs entrées.
2. **Schéma de labels multi-host (retenu, cf. azul `f2edc09`)** : job de scrape
   identique sur tous les hosts + label `host` distinct —
   ```nix
   globalConfig = {
     scrape_interval = "10s";
     external_labels = { host = config.networking.hostName; };
   };
   # et dans le scrape config :
   job_name = "node_exporter";
   ```
   Les séries partent vers Grafana avec `job="node_exporter", host="<host>"` —
   les dashboards filtrent sur `host="azul"` / `host="maison"` / `host="proxy-766c70"`.
   (`external_labels` ne s'applique qu'au remote write, pas à la TSDB locale.)
3. **Secret agenix `prom`** : chaque repo a besoin de son `secrets/prom.age`
   contenant le mot de passe Grafana Cloud (basic auth, user `737153`, endpoint
   `https://prometheus-prod-01-eu-west-0.grafana.net/api/prom/push`). Même stack
   Grafana Cloud pour les 3 hosts → mêmes credentials, label host différent.
4. Adapter le `job_name` / les targets à leur node-exporter local.

## Validation après `fr`

```bash
systemctl is-active prometheus prometheus-node-exporter
curl -s http://127.0.0.1:9090/metrics | grep -E '^prometheus_remote_storage_(samples_total|samples_failed_total|queue_highest_sent_timestamp_seconds)'
# samples_failed_total doit rester à 0, queue_highest_sent ≈ now (les données partent)
curl -s http://127.0.0.1:9090/api/v1/query --data-urlencode 'query=up'   # = 1
```

Côté Grafana Cloud : l'ingestion (series actives / samples ingérés) doit chuter
fortement par rapport à avant, les dashboards existants continuent de marcher.

## Optionnel (réduire aussi la volumétrie locale)
Dans `services.prometheus.exporters.node.extraFlags`, retirer les collecteurs
bruyants sur un serveur headless : `--collector.wifi`, `--collector.tcpstat`,
`--collector.softirqs`, voire `--collector.ethtool` (cardinalité par file réseau).

## Références
- Commit maison : `8a48f9e` (system/prom.nix + README)
- Doc prometheus : remote_write `write_relabel_configs`
  https://prometheus.io/docs/prometheus/latest/configuration/configuration/#remote_write
