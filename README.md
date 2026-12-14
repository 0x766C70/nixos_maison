# nixos_maison

Declarative NixOS + Home Manager configuration for the `maison` home server.

## Overview

This repository defines a flake-based NixOS host with modular configuration for:

- Media automation and streaming: Jellyfin, Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Lidarr, Seerr, cross-seed, Cleanuparr, Recyclarr, and Maintainerr — see the schema below
- Photo management with Immich
- Home automation with Home Assistant (LAN and Tailscale)
- RSS reading with Miniflux (`rss.766c70.com`)
- File sync with Syncthing (maison, pixel, laptop)
- Calendar and contacts sync with Radicale (`dav.766c70.com`)
- Collaborative editing with Etherpad Lite
- Mosquitto MQTT with Meshtastic bridges
- Murmur voice server
- Push notifications with ntfy (self-hosted, auth-gated)
- Password management with Vaultwarden (Bitwarden-compatible, `pass.766c70.com`, loopback-only behind Caddy, snapshot-backed daily)
- Read-only direct media sharing with File Browser behind Caddy basic auth
- News digests with botbot_news: Miniflux categories summarized by an LLM and pushed to ntfy on a schedule
- An automated pentest loop: recon reports from the agentlab agent are fetched from the monitoring mailbox, analyzed by a mistral-vibe one-shot run, and turned into an assigned remediation PR — silently skipped when there is nothing to fix
- Prometheus node monitoring with Grafana Cloud remote write
- Local and remote backup timers with email failure notifications
- Samba file sharing, OpenVPN, Tailscale, and Incus
- Caddy reverse proxying for public web entry points
- Firewall hardening, fail2ban, LUKS mount automation, and agenix-managed secrets
- Epson scan integration via a declarative `scan` wrapper script

## The *arr media stack at a glance

```text
user ──request──► Seerr (:5055)
                     │ approved requests
                     ▼
        Radarr (:7878) movies ──┐
        Sonarr (:8989) series ──┼──search──► indexers ◄──synced by── Prowlarr (:9696)
        Lidarr (:8686) music  ──┘                      ▲
                                                       └── TRaSH quality profiles + unwanted
                                                           custom formats ── Recyclarr (config in this repo)
                     │ grab
        ┌────────────┴─────────────┐
        ▼                          ▼
  SABnzbd (:8085) usenet    Transmission (:9091) torrents, VPN-only kill-switch
        └──────────► /mnt/media/downloads (NAS) ◄──────────┘
                          │ import + organize
                          ▼
        /mnt/media/library/{movies,tv,music} (NAS)
                          │
                          ▼
              Jellyfin (:8096) ──► watch on TV / phone / browser
                          │
                          │ watched state + tags
                          ▼
        Maintainerr (:6246) — cleanup rules: watched & downloaded > 92d,
        or never watched & downloaded > 183d (tag `keep-forever` = protected)
        → 7-day Jellyfin collection → delete via Radarr/Sonarr (files land
        in the recycle bin) → ntfy alert when the countdown starts

Sidecars:  cross-seed (auto-seeding) · Cleanuparr (:11011, download-queue rules)
Backups:   backup_servarr (daily 2 AM) snapshots every config dir → /var/backups/servarr
           → carried to the LUKS disk and to azul by backup_data / remote_backup_data
```

All ports above are Tailscale-only (see "Network exposure" below). Media and
downloads live on the NAS under `/mnt/media` (NFS); only configs are local,
and they are what `backup_servarr` snapshots.

## Repository layout

```text
.
├── flake.nix
├── configuration.nix
├── hardware-configuration.nix
├── home.nix
├── apps.nix
├── services/
│   ├── botbot.nix
│   ├── cleanuparr.nix
│   ├── etherpad-lite.nix
│   ├── filebrowser.nix
│   ├── ha.nix
│   ├── immich.nix
│   ├── miniflux.nix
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
│   ├── pentest.nix
│   ├── prom.nix
│   ├── samba.nix
│   ├── scan.nix
│   ├── timers.nix
│   └── vim.nix
├── scripts/        # scan.sh, pentest_fetch.py — sourced by their NixOS modules
├── vibe/agents/    # mistral-vibe agent profiles (pentest-pr), deployed by home-manager
└── secrets/
```

## Host and access model

- Hostname: `maison`
- SSH listens on port `1337`
- Tailscale is enabled for private admin and media access
- OpenVPN (`tun0`) is used for the public reverse-proxied entry points

### Network exposure

No port is opened globally except SSH (`1337`, keys only, fail2ban). Everything else is scoped per interface:

- Public interfaces: SSH (`1337`) only
- Local LAN (`eno1`) only: Samba (`445`), Home Assistant (`8123`), Jellyfin (`8096`) for tablets and consoles, Seerr (`5055`), Syncthing direct sync (`22000`), wsdd discovery (`5357`)
- OpenVPN only: Transmission peer traffic (`51413`), Murmur (`64738`) — web entry is now proxy-766c70 (all vhosts forward over the tailnet, so maison keeps `80`/`443` on `tailscale0` only, not on `tun0`)
- Tailscale only: Caddy (`80`, `443` — public vhosts arrive via proxy-766c70), Home Assistant (`8123` — maison.766c70.com forwarded by the proxy), Immich (`2283`), ntfy (`2586`), Seerr (`5055`), Radicale (`5232`, also reverse proxied as `dav.766c70.com`), Radarr (`7878`), SABnzbd (`8085`), Jellyfin (`8096`), Syncthing (`8384`), Lidarr (`8686`), Sonarr (`8989`), Transmission UI (`9091`), Prowlarr (`9696`), Cleanuparr (`11011`), Maintainerr (`6246`), Mosquitto (`1883`, for frigate on azul — user `frigate`, ACL `frigate/#`), Syncthing direct sync (`22000`)
- OpenVPN and Tailscale: Mosquitto (`1883`)
- Localhost only: Etherpad Lite (`127.0.0.1:3000`), File Browser (`127.0.0.1:8097`), Miniflux (`127.0.0.1:8080`), Prometheus and its node exporter — all reached through Caddy or an ssh tunnel

That split is deliberate. Exposing everything to the open internet would be a bit too Death Star exhaust port for my taste.

## Disaster recovery

`docs/disaster-recovery.md` is the runbook for rebuilding `maison` from
scratch (host loss): what survives (the repo, the NAS, the LUKS backup disk,
azul), the single point of failure (the root SSH key doubles as the age
key for every agenix secret), and the phase-by-phase restore procedure with
a verification checklist. Keep it in sync with the configuration.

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
- SMTP/IMAP credentials for the monitoring mailbox (msmtp notifications and the pentest report fetcher)
- LUKS unlock material
- The OpenVPN client configuration (certificates and credentials inline)
- Mosquitto credentials
- Meshtastic bridge configuration
- cross-seed settings
- Radicale htpasswd users
- Syncthing GUI credentials
- Caddy basic-auth users (shared `ami` account for pad, share and edp)
- Murmur server password
- Miniflux admin credentials
- botbot_news LLM/Miniflux/ntfy configuration
- The host's ntfy notification identity (`maison`, one topic per alert type) — consumed by `pentest-analyze.service` through a systemd credential, never through the Nix store

## Reverse-proxied endpoints

Caddy currently handles:

- `start.766c70.com` → static start page
- `maison.766c70.com` → Home Assistant on this host
- `ntfy.766c70.com` → ntfy push notification service (auth-gated, `127.0.0.1:2586`)
- `rss.766c70.com` → Miniflux (`127.0.0.1:8080`)
- `pictures.766c70.com` → Immich (`2283`, also reachable directly over Tailscale)
- `pad.766c70.com` → Etherpad Lite collaborative editor (`127.0.0.1:3000`, basic-auth protected)
- `dav.766c70.com` → Radicale calendar/contact sync service
- `share.766c70.com` → File Browser read-only sharing UI (`127.0.0.1:8097`, basic-auth protected)
- `pass.766c70.com` → Vaultwarden password vault (`127.0.0.1:8222`, the app authenticates its users)
- `edp.766c70.com` → EcoleDirecte proxy for the kids' homework app (basic-auth protected)

Certificates are issued via ACME **DNS-01** against Infomaniak (the `766c70.com` zone is hosted there), using an API token from the agenix secret `dns_infomaniak` — this keeps renewal working for names whose DNS no longer points at this host (e.g. `share`/`start`, fronted by proxy-766c70 over the tailnet).

Caddy is also the security-policy owner of every vhost, a lesson from the pentest rounds: security headers use the replace modifier (`>`), so an upstream that already sets `X-Frame-Options` cannot stack a contradictory value on top of ours; every vhost answers `/robots.txt` (fixed disallow-all) and `/.well-known/security.txt` (RFC 9116, contact = the monitoring mailbox served into the pentest loop) itself, before any auth or proxying; and HTTP/3 is not advertised since the firewall deliberately keeps UDP 443 closed — no phantom QUIC surface for scanners or clients to waste time on.

## Operational notes

### Backups

- `backup_data`: daily local backup to the LUKS-encrypted `/home/vlp/backup` — `/mnt/pictures/`, `/mnt/data/`, Radicale collections, Home Assistant state, the *arr configs (`/var/backups/servarr`), plus `pg_dump`s of the Miniflux and Immich databases
- `backup_servarr`: daily at 2 AM (not 23:30 — the media stack is still busy then), crash-consistent snapshot of the *arr stack's data dirs into `/var/backups/servarr` — `sqlite3 .backup` on the live sqlite DBs plus rsync of the remaining config files, for radarr, sonarr, lidarr, prowlarr, seerr, sabnzbd, cross-seed, cleanuparr, recyclarr and maintainerr
- `backup_local`: daily at 2:05 AM, same snapshot mechanism into `/var/backups/local` for the other stateful services — ntfy (`auth.db`; the message `cache.db` is excluded as rebuildable), filebrowser, etherpad-lite and murmur
- both snapshot dirs are carried to the LUKS disk by `backup_data` and to azul by `remote_backup_data`. Restore per service on a fresh host: `systemctl stop <svc>`, rsync its folder back to its data dir, fix ownership, `systemctl start <svc>`
- Vaultwarden (the password vault) has its own crash-consistency layer: `backup-vaultwarden` snapshots the sqlite database with `sqlite3 .backup` every day at 23:00 plus attachments/sends/keys into `/var/backups/vaultwarden`, which `backup_data` then carries to the LUKS disk — restore procedure documented in `services/vaultwarden.nix`
- `remote_backup_data`: daily rsync copy of the local backup set to `azul` over Tailscale
- `backup-failure-notification@.service`: sends failure alerts via `msmtp` (authenticated, STARTTLS on 587 with certificate verification)
- `luks-sdb1-unlock` must succeed before writing to `/home/vlp/backup`; a present-but-unopenable disk fails the unit and triggers the mail alert rather than silently passing

### Monitoring and alerts

- Prometheus scrapes the local node exporter on port `9000`
- Metrics are forwarded to Grafana Cloud via `remoteWrite`
- `ip_monitor` checks the public IP at boot and every two hours, and pings the ntfy `ip_monitor` topic on change (unprivileged service user, same design as azul; state is persisted only after a successful notification)

### News digests

`botbot-news@.service` + timer pairs (one per Miniflux category) fetch unread entries, summarize them with an LLM and push a digest to the `botbot_talk` ntfy topic. Tech runs every two hours from 8:00 to 22:00, News every two hours from 9:00 to 19:00, each with a systemd-side randomized delay so arrivées feel less metronomic on the phone. A failed digest sends the usual failure mail.

### Pentest reconnaissance loop

The [agentlab](https://github.com/0x766C70/agentlab) recon agent mails its reports to `monitoring@766c70.com` with the host name in the subject; the full chain runs without a human:

```text
recon (agentlab) ──► mail ──► pentest-fetch (daily 9h ±30m, IMAPS to Infomaniak)
                                    │  reports land in /var/lib/pentest-fetch/reports/
                                    ▼
                     pentest-report.path (PathChanged on the reports dir)
                                    ▼
                     pentest-analyze.service — one-shot mistral-vibe run
                       (vibe -p --agent pentest-pr)
                                    ▼
           fixable findings ──► fix/* branch + assigned PR + ntfy ping
           nothing to fix  ──► silence (verdict in the service journal)
```

- The fetcher deduplicates by `Message-ID` (marked processed only after the body is on disk), opens the mailbox read-only, and derives its topic filter from `networking.hostName`
- The agent profile (`vibe/agents/pentest-pr.toml`, deployed by home-manager) carries the whole audit discipline — live verification over diffs, build validation before commit, the commit conventions — plus hard rules: no sudo, no `nixos-rebuild`, no push to main, no force-push; its permissions are allowlists, not a blanket bypass
- Policy: the phone is pinged and a PR is opened only when the report actually requires a remediation; a run that ends without anything to do leaves no trace outside the journal
- Every PR is assigned to the owner (GitHub notification), and an analysis crash sends the standard failure mail — nothing fails silently

### Storage and sharing

- Samba exports `/mnt/media/library/audio/` as the `Music` share (guest-readable for the Sonos speakers, read-only) and `/mnt/share` as `Share` (authenticated write, guest read)
- Several media services bind `/mnt/media/` into their service sandboxes
- Immich stores data under `/mnt/pictures/` — `exiftool`, `ffmpeg`, and `imagemagick` are installed globally as system packages to support its metadata extraction, video transcoding, and preview generation pipelines
- Syncthing uses `/mnt/data/` as its data directory and syncs the `Documents` and `Documents_mifa` folders across three peers: `maison`, `pixel`, and `laptop`
- File Browser serves `/mnt/data/` for share links and is bound read-only by systemd
- NFS exports from the NAS are mounted on demand (automount, pinned NFSv3, 15s mount timeout with the NAS down)

### Voice chat

- Murmur (Mumble server) is reachable only on the VPN and Tailscale (`64738` TCP/UDP); its password lives in an agenix secret

### Security

- SSH key-based auth only, fail2ban on top
- nftables firewall with interface-specific exposure rules — the doctrine is written into `system/firewall.nix`
- fail2ban covers SSH, every Caddy vhost that answers 401/403 (the three basic-auth vhosts and the self-authenticating apps), and Mosquitto auth failures on the VPN-exposed port 1883 — with the home networks whitelisted and incremental ban times; each jail ships its `filter.d` file through the NixOS module (a jail without its filter file is silently skipped at startup)
- Transmission is VPN-only by design: a nftables kill-switch drops all its traffic that does not leave through the OpenVPN tunnel, so a VPN outage fails closed instead of leaking through the ISP
- Service uid/gid are pinned where identity must survive a reinstall (NFSv3 `sec=sys` checks numbers, the NAS ACLs reference them)
- Secrets stay out of the store: agenix everywhere, including the OpenVPN client configuration
- The Home Assistant coordinates are rounded on purpose; the box has no other identifying data worth scrubbing — the git history was filtered before the repository went public

## License

Personal infrastructure repository shared as reference material.
