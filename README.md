# nixos_maison

Declarative NixOS + Home Manager configuration for the `maison` home server.

## Overview

This repository defines a flake-based NixOS host with modular configuration for:

- Media automation and streaming: Jellyfin, Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Lidarr, Seerr, and cross-seed
- Photo management with Immich
- File sync with Syncthing (maison, pixel, laptop)
- Calendar and contacts sync with Radicale
- Mosquitto MQTT with Meshtastic bridges
- Push notifications with ntfy (self-hosted, auth-gated)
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
│   ├── mqtt.nix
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
- Tailscale only: Immich (`2283`), ntfy (`2586`), Seerr (`5055`), Radicale (`5232`), Radarr (`7878`), SABnzbd (`8085`), Jellyfin (`8096`), Syncthing (`8384`), Lidarr (`8686`), Sonarr (`8989`), Transmission UI (`9091`), Prowlarr (`9696`)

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
echo -n "vlp:hash_with_\_before_$" | agenix -e secrets/<name>.age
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

## Reverse-proxied endpoints

Caddy currently handles:

- `start.766c70.com` → static start page
- `ntfy.766c70.com` → ntfy push notification service (auth-gated, `127.0.0.1:2586`)
- `radicale.766c70.com` → Radicale calendar/contact sync service (host Tailscale address on `5232`)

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

### Security

- SSH key-based auth only
- nftables firewall with interface-specific exposure rules
- fail2ban jails protect SSH, Caddy auth failures, and Nextcloud-related login abuse rules that remain available if that service returns later

## Privacy and public-repository checklist

Before making this repository public, verify the following:

| Item | Status | Notes |
|------|--------|-------|
| No secrets committed in plain text | ✅ | All sensitive values live in `secrets/*.age` (agenix-encrypted) |
| No hostnames or IPs that reveal your physical location or ISP | ✅ | Internal hostnames (`maison`, `azul`, `pixel`, `laptop`) are generic and non-identifying |
| No usernames that could be correlated to real-world identity | ⚠️ | `vlp` appears in paths and shell aliases; assess acceptable exposure |
| No personal email addresses in clear text | ⚠️ | SMTP credentials are in agenix, but confirm no bare email appears in `msmtp.nix` or `timers.nix` |
| No hardware serials or LUKS UUIDs in `hardware-configuration.nix` | ⚠️ | Review generated UUIDs — they are not secrets, but can fingerprint your hardware |
| No third-party API tokens (Grafana Cloud, etc.) | ✅ | Covered by agenix secrets |
| No private domain names or VPN configs that leak network topology | ⚠️ | `fdn.conf` path referenced in `configuration.nix:157-159` — confirm the file name alone does not reveal your VPN provider or topology |
| Public-facing domain names (`766c70.com`) are intentionally disclosed | ℹ️ | These are reverse-proxy entry points already visible in DNS; making them public in the repo is a deliberate choice, not a leak |
| fail2ban rules referencing Nextcloud | ℹ️ | Left in place as future-proof; no information leakage risk |

**Verdict:** *Conditionally safe to publish.* Resolve the ⚠️ items above — primarily the `vlp` username exposure, bare email risk, and the `fdn.conf` OpenVPN reference — before flipping the repo to public. Everything else is either encrypted or intentionally disclosed.

## License

Personal infrastructure repository shared as reference material.
