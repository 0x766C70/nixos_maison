# nixos_maison

Declarative NixOS + Home Manager configuration for the `maison` home server (public reference repo).

## Topology

```text
Internet ──► proxy-766c70 (VPS edge, 83.228.242.159, tailnet 100.64.0.5)
                 │ forwards all public vhosts over the tailnet, Host/SNI preserved
                 ▼
maison (this host, tailnet 100.64.0.14, LAN 192.168.1.42)
   └── Caddy 80/443 on tailscale0 only ──► localhost services
azul (100.64.0.13): Home Assistant + Frigate + Vaultwarden failover
   └── pushes frigate cctv backups to maison /mnt/cctv
NAS (192.168.1.10): /mnt/media, /mnt/cctv, /mnt/pictures, /mnt/data via NFS automount
```

## The *arr media stack

```text
user ──request──► Seerr (:5055)
                     │ approved requests
                     ▼
        Radarr (:7878) movies ──┐
        Sonarr (:8989) series ──┼──search──► indexers ◄──synced by── Prowlarr (:9696)
        Lidarr (:8686) music  ──┘                      ▲
                                                       └── TRaSH profiles + custom formats ── Recyclarr
                     │ grab
        ┌────────────┴─────────────┐
        ▼                          ▼
  SABnzbd (:8085) usenet    Transmission (:9091) torrents, VPN kill-switch
        └──────────► /mnt/media/downloads (NAS) ◄──────────┘
                          │ import + organize
                          ▼
        /mnt/media/library/{movies,tv,music} (NAS)
                          │
                          ▼
              Jellyfin (:8096) ──► TV / phone / browser
                          │ watched state + tags
                          ▼
        Maintainerr (:6246): delete watched & >92d, or unwatched & >183d
        (tag `keep-forever` = protected) → ntfy alert on countdown

Sidecars: cross-seed (auto-seeding) · Cleanuparr (:11011, queue rules)
Backups: backup_servarr 02:00 → /var/backups/servarr, backup_local 02:05 → /var/backups/local
         → carried to LUKS disk (backup_data 04:00) and to azul (remote_backup_data 05:00)
```

## Services

| Service | Port | Notes |
|---|---|---|
| Jellyfin | 8096 | media streaming |
| Immich | 2283 | photos, data on /mnt/pictures |
| Home Assistant | 8123 | maison.766c70.com |
| Miniflux | 127.0.0.1:8080 | rss.766c70.com |
| ntfy | 127.0.0.1:2586 | ntfy.766c70.com, auth-gated |
| Etherpad | 127.0.0.1:3000 | pad.766c70.com, basic auth |
| Radicale | 5232 | dav.766c70.com |
| File Browser | 127.0.0.1:8097 | share.766c70.com, basic auth, read-only |
| Vaultwarden | 127.0.0.1:8222 | pass.766c70.com, daily backup 23:00 |
| Mosquitto | 1883 | frigate (azul) publishes here, ACL frigate/# |
| Murmur | 64738 tcp/udp | tailnet only |
| Syncthing | 8384 / 22000 | maison, pixel, laptop; data in /mnt/data |
| botbot-news | timer | LLM digests of Miniflux categories → ntfy |
| log-report | timer Mon 08:00 | analyzed weekly log report by mail |
| Prometheus + node-exporter | 9090 / 9000 | remote write to Grafana Cloud (keep-list filter at the remote write, see `system/prom.nix`) |
| Samba | 445 | Music (guest ro) + Share shares |
| OpenVPN / Tailscale / Incus | — | tun0 for transmission peers, tailscale0 for everything else |

## Network exposure

Per-interface only; the only global port is SSH `1337` (keys only, fail2ban):

- **All interfaces**: 1337 (SSH)
- **eno1 (LAN)**: 445 samba, 8096 jellyfin, 5055 seerr, 5357/3702 wsdd, 22000/21027 syncthing
- **tun0 (OpenVPN)**: 1883 mosquitto, 51413 transmission tcp/udp
- **tailscale0**: 80/443 caddy, 445 samba, 2283 immich, 1883 mosquitto, 2586 ntfy, 5055 seerr, 5232 radicale, 6246 maintainerr, 7878 radarr, 8085 sabnzbd, 8096 jellyfin, 8097 fileshare, 8123 home-assistant, 8222 vaultwarden, 8384 syncthing, 8686 lidarr, 8989 sonarr, 9091 transmission, 9696 prowlarr, 11011 cleanuparr, 22000 syncthing, 64738 murmur tcp/udp
- **localhost only**: etherpad 3000, filebrowser 8097, miniflux 8080, prometheus 9090, node-exporter 9000

Public DNS names point at proxy-766c70, which forwards to maison over the
tailnet — maison itself exposes no web port publicly. Certificates: ACME
DNS-01 wildcard via Infomaniak (`dns_infomaniak` agenix secret).

## Public vhosts (served by proxy-766c70 → maison caddy)

`start.` static startpage · `maison.` Home Assistant · `ntfy.` ntfy · `rss.` Miniflux ·
`pictures.` Immich · `pad.` Etherpad (basic auth) · `dav.` Radicale ·
`share.` File Browser (basic auth) · `pass.` Vaultwarden · `edp.` Ecole-Directe proxy (basic auth)

## Backups and timers

- `backup_servarr` daily 02:00 — crash-consistent snapshots (sqlite `.backup` + rsync) of all *arr config dirs → `/var/backups/servarr`
- `backup_local` daily 02:05 — same into `/var/backups/local` for ntfy (auth.db), filebrowser, etherpad, murmur, jellyfin
- `backup-vaultwarden` daily 23:00 → `/var/backups/vaultwarden`
- `backup_data` daily 04:00 → LUKS disk `/home/vlp/backup` (pictures, data, *arr snapshots, radicale, HA state, pg_dump miniflux/immich)
- `remote_backup_data` daily 05:00 → rsync to azul over tailscale
- `recyclarr-sync` every 6h · `log-report` Mon 08:00 · `ip_monitor` every 2h · botbot-news timers
- Failure of any of these → mail via msmtp (`monitoring@766c70.com`), OnFailure unit

Restore on a fresh host: stop service, rsync its snapshot back to its data dir, fix ownership, start service. Full runbook: `docs/disaster-recovery.md`.

## Secrets

agenix, declared in `secrets/agenix.nix` / `secrets/secrets.nix` (21 `.age` files).
Edit (requires the root age key):

```bash
sudo EDITOR=nano agenix -e secrets/<name>.age   # from the repo root
```

## Build and deploy

```bash
frd   # sudo nixos-rebuild dry-activate --flake /home/vlp/nixos_maison
fr    # sudo nixos-rebuild switch --flake /home/vlp/nixos_maison
```

Commit and push `flake.lock` + changes together so the public repo stays reproducible.

## Repository layout

```text
.
├── flake.nix / flake.lock      # inputs: nixpkgs 26.05 pin, nixpkgs-unstable (*arr), pinned commits (immich/etherpad/HA/maintainerr), agenix
├── configuration.nix           # module list
├── AGENTS.md                   # standing operator instructions (deferred comms go by mail)
├── apps.nix / home.nix / hardware-configuration.nix
├── services/                   # one module per service (servarr, jellyfin via servarr.nix, immich, ha, caddy users, ...)
├── system/                     # caddy, firewall, fail2ban, backups/timers, prom, samba, nfs, msmtp, log-report, pentest, ...
├── packages/                   # custom package builds (cleanuparr)
├── scripts/                    # scan.sh, pentest_fetch.py
├── vibe/agents/                # mistral-vibe agent profile (pentest-pr)
├── secrets/                    # agenix declarations + .age files
└── docs/                       # disaster-recovery runbook, memos
```

## License

Personal infrastructure repository shared as reference material.
