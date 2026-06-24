# nixos_maison

Declarative NixOS + Home Manager configuration for the `maison` home server.

## Overview

This repository defines a flake-based NixOS system with modular services for:

- Nextcloud (PostgreSQL + Redis) behind Caddy
- Media stack (Jellyfin, Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Seerr, cross-seed)
- Mosquitto MQTT broker with Meshtastic bridges
- Prometheus node monitoring with Grafana Cloud remote write
- Encrypted backup workflow with local and remote sync timers
- fail2ban + nftables firewall hardening
- Agenix-managed secrets

## Repository layout

```text
.
├── flake.nix
├── configuration.nix
├── hardware-configuration.nix
├── home.nix
├── apps.nix
├── services/
│   ├── caddy.nix
│   ├── fail2ban.nix
│   ├── firewall.nix
│   ├── jellyfin.nix
│   ├── luks-sdb1.nix
│   ├── mqtt.nix
│   ├── msmtp.nix
│   ├── nfs-mounts.nix
│   ├── nextcloud.nix
│   ├── prom.nix
│   ├── timers.nix
│   ├── transmission.nix
│   └── vim.nix
├── secrets/
└── docs/
```

## Hosts and entry points

- Hostname: `maison`

Most media/admin services are intentionally exposed on Tailscale only.

## Build and deploy

```bash
frd   # dry-activate
fr    # switch
```

## Secrets

Secrets are managed with [agenix](https://github.com/ryantm/agenix) and declared in `secrets/secrets.nix`.

Edit a secret:

```bash
echo -n "value" | agenix -e secrets/<name>.age
```

## Radicale pass

```bash
nix-shell -p python3 python3Packages.bcrypt --run   "python3 -c \"import bcrypt; print('vlp:' + bcrypt.hashpw(b'REDACTED', bcrypt.gensalt(12)).decode())\""
echo -n "vlp:hash_with_\_before_$" | agenix -e secrets/<name>.age
```

## Operational notes

### Backups

- `backup_nc`: local Nextcloud data backup to `/home/vlp/backup/nextcloud/`
- `remote_backup_nc`: rsync backup copy to remote host `100.64.0.13`
- Backup failure notifications are sent via `msmtp`

### Monitoring and alerts

- Prometheus scrapes local node exporter and pushes metrics to Grafana Cloud
- `my_ip` systemd timer checks public IP every 2 hours and emails on change

### Security

- SSH key-based auth only
- nftables firewall + explicit allow-list
- fail2ban jails for SSH, Caddy auth failures, and Nextcloud login abuse

## License

Personal infrastructure repository shared as reference material.
