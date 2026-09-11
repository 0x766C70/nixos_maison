# nixos_maison

Declarative NixOS + Home Manager configuration for the `maison` home server.

## Overview

This repository defines a flake-based NixOS host with modular configuration for:

- Media automation and streaming: Jellyfin, Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Lidarr, Seerr, and cross-seed
- Photo management with Immich
- File sync with Syncthing (maison, pixel, laptop)
- Calendar and contacts sync with Radicale (`dav.766c70.com`)
- Collaborative Markdown editing with HedgeDoc
- Mosquitto MQTT with Meshtastic bridges
- Murmur voice server
- Push notifications with ntfy (self-hosted, auth-gated)
- Read-only direct media sharing with File Browser behind Caddy basic auth
- Prometheus node monitoring with Grafana Cloud remote write
- Local and remote backup timers with email failure notifications
- Samba file sharing, OpenVPN, Tailscale, and Incus
- Caddy reverse proxying for public web entry points
- Firewall hardening, fail2ban, LUKS mount automation, and agenix-managed secrets
- Epson scan integration via a declarative `scan` wrapper script

## Repository layout

```text
.
├── flake.nix
├── configuration.nix
├── hardware-configuration.nix
├── home.nix
├── apps.nix
├── services/
│   ├── immich.nix
│   ├── filebrowser.nix
│   ├── hedgedoc.nix
│   ├── mqtt.nix
│   ├── murmur.nix
│   ├── ntfy.nix
│   ├── radicale.nix
│   ├── servarr.nix
│   └── syncthing.nix
├── system/
│   ├── caddy.nix
│   ├── fail2ban.nix
│   ├── firewall.nix
│   ├── luks-sdb1.nix
│   ├── msmtp.nix
│   ├── nfs-mounts.nix
│   ├── prom.nix
│   ├── samba.nix
│   ├── scan.nix
│   ├── timers.nix
│   └── vim.nix
├── scripts/
└── secrets/
```

## Host and access model

- Hostname: `maison`
- SSH listens on port `1337`
- Tailscale is enabled for private admin and media access
- OpenVPN (`tun0`) is used for the public reverse-proxied entry points

### Network exposure

- Public interfaces: SSH (`1337`) only
- OpenVPN only: Caddy (`80`, `443`), Mosquitto (`1883`), Transmission peer traffic (`51413`)
- Tailscale only: Immich (`2283`), ntfy (`2586`), Seerr (`5055`), Radicale (`5232`, also reverse proxied as `dav.766c70.com`), Murmur (`64738` TCP/UDP), Radarr (`7878`), SABnzbd (`8085`), Jellyfin (`8096`), Syncthing (`8384`), Lidarr (`8686`), Sonarr (`8989`), Transmission UI (`9091`), Prowlarr (`9696`)
- HedgeDoc runs on localhost (`127.0.0.1:3000`) and is exposed through Caddy (`80/443` on `tun0`)
- File Browser runs on localhost (`127.0.0.1:8097`) and is exposed only through Caddy (`80/443` on `tun0`)

That split is deliberate. Exposing everything to the open internet would be a bit too Death Star exhaust port for my taste.

## Build and deploy

Preferred local aliases from `home.nix`:

```bash
frd   # sudo nixos-rebuild dry-activate --flake /home/vlp/nixos_maison
fr    # sudo nixos-rebuild switch --flake /home/vlp/nixos_maison
```

Equivalent direct commands:

```bash
sudo nixos-rebuild dry-activate --flake /home/vlp/nixos_maison#maison
sudo nixos-rebuild switch --flake /home/vlp/nixos_maison#maison
```

## Secrets

Secrets are managed with [agenix](https://github.com/ryantm/agenix) and declared in `secrets/agenix.nix`.

Edit a secret:

```bash
echo -n "value" | agenix -e secrets/<name>.age
```

Edit a secret to produce htaccess

```bash
nix-shell -p python3 python3Packages.bcrypt --run   "python3 -c \"import bcrypt; print('vlp:' + bcrypt.hashpw(b'REDACTED', bcrypt.gensalt(12)).decode())\""
echo -n "hash_with_\_before_$" | agenix -e secrets/<name>.age
```

Current encrypted secrets cover:

- Grafana Cloud remote write credentials
- SMTP credentials for notifications
- LUKS unlock material
- Mosquitto credentials
- Meshtastic bridge configuration
- cross-seed settings
- Radicale htpasswd users
- Syncthing GUI credentials
- Caddy basic-auth users for File Browser

## Reverse-proxied endpoints

Caddy currently handles:

- `start.766c70.com` → static start page
- `ntfy.766c70.com` → ntfy push notification service (auth-gated, `127.0.0.1:2586`)
- `pad.766c70.com` → HedgeDoc collaborative Markdown editor (`127.0.0.1:3000` behind the VPN-only Caddy listener on `tun0`; the hostname is only reachable through that VPN path)
- `dav.766c70.com` → Radicale calendar/contact sync service (reverse proxied by Caddy to the service on port `5232`)
- `share.766c70.com` → File Browser read-only sharing UI (`127.0.0.1:8097`, Caddy basic-auth protected)

## Operational notes

### Backups

- `backup_data`: daily local backup of `/mnt/pictures/` and `/mnt/data/` to `/home/vlp/backup/`
- `remote_backup_data`: daily rsync copy of the local backup set to `azul` over Tailscale
- `backup-failure-notification@.service`: sends failure alerts via `msmtp`
- `luks-sdb1-unlock` must succeed before writing to `/home/vlp/backup`

### Monitoring and alerts

- Prometheus scrapes the local node exporter on port `9000`
- Metrics are forwarded to Grafana Cloud via `remoteWrite`
- `my_ip` checks the public IP every 2 hours and emails on change

### Storage and sharing

- Samba exports `/mnt/media/library/audio/` as the `Music` share
- Several media services bind `/mnt/media/` into their service sandboxes
- Immich stores data under `/mnt/pictures/` — `exiftool`, `ffmpeg`, and `imagemagick` are installed globally as system packages to support its metadata extraction, video transcoding, and preview generation pipelines
- Syncthing uses `/mnt/data/` as its data directory and syncs the `Documents` and `Documents_mifa` folders across three peers: `maison`, `pixel`, and `laptop`
- File Browser serves `/mnt/data/` for share links and is bound read-only by systemd

### Voice chat

- Murmur (Mumble server) is enabled with default service settings and is reachable only on Tailscale (`64738` TCP/UDP)

### Security

- SSH key-based auth only
- nftables firewall with interface-specific exposure rules
- fail2ban jails protect SSH, Caddy auth failures, and Nextcloud-related login abuse rules that remain available if that service returns later

## License

Personal infrastructure repository shared as reference material.
