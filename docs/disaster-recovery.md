# Disaster recovery — rebuilding `maison` from scratch

Runbook for a full loss of the `maison` host (disk failure, theft, fire).
`chat-context.md` is the standing context; this file is the emergency
procedure. It must stay in sync with the configuration: when a service, a
secret or a backup changes, update this file in the same commit.

## What survives a host loss

- The git repository (public on GitHub): the ENTIRE machine configuration.
- The NAS (192.168.1.10): all media, data and pictures. `/mnt/media`,
  `/mnt/data`, `/mnt/pictures` (and Syncthing's dataDir, which is
  `/mnt/data`) are NFS mounts — nothing user-owned lives on the local disk.
- The LUKS backup disk (sdb1, referenced by partition UUID
  `d00a2a82-1f57-4f4b-8819-97af0734638c` in `system/luks-sdb1.nix`), if the
  disk itself survives: it holds the local backup set under
  `/home/vlp/backup`.
- `azul` (100.64.0.13): the remote copy, `/home/vlp/backup_maison/`,
  rsynced over Tailscale.

## The single point of failure: the root SSH key doubles as the age key

Every agenix secret (`secrets/*.age`) is encrypted to
`/root/.ssh/id_ed25519` (`age.identityPaths` in `secrets/agenix.nix`).
That one key decrypts: the OpenVPN FDN client config, the LUKS sdb1
passphrase, all MQTT credentials, the Miniflux admin, the Syncthing GUI
password, the ntfy host identity, the Vaultwarden ADMIN_TOKEN, the
cross-seed settings, and more.

**If this key is lost, every secret is lost.** It is backed up manually
outside this repository (confirmed by the owner, dec. 2026) — password
manager, USB key, laptop `~/.ssh`, wherever. Two corollaries: the backup
location itself must be written down somewhere that survives the host
loss (a note stored only on `maison` is useless in a DR scenario), and the
backup must be refreshed whenever the root key is rotated.
Losing the key does not block the rebuild — `nixos-rebuild` works without
it — but every service that needs a secret then has to be reconfigured by
hand.

## Phase 1 — reinstall the OS and the configuration

1. Install NixOS 26.05 on the new disk with a minimal configuration
   (`hostName = "maison"`).
2. Hardware: if the machine is identical, the committed
   `hardware-configuration.nix` works as-is. Otherwise run
   `nixos-generate-config` and merge what differs (disk UUIDs, interface
   name).
3. Clone the repository (HTTPS works, the repo is public):
   `git clone https://github.com/0x766C70/nixos_maison.git /home/vlp/nixos_maison`
4. Restore the root SSH private key to `/root/.ssh/id_ed25519`
   (`chmod 600`) from the manual off-repo backup (see the SPOF section
   above). This is also the age identity: agenix decrypts all secrets
   into `/run/agenix/` during activation.
5. Deploy: `nixos-rebuild switch --flake /home/vlp/nixos_maison#maison`
   Everything declarative comes up: network, firewall, all services, users
   with pinned uid/gid (so NFSv3 `sec=sys` and the NAS per-uid ACLs keep
   working — this is why the pins exist in `configuration.nix`).

## Phase 2 — unlock the local backup disk

Plug sdb1 in. `luks-sdb1-unlock.service` opens it at boot (by-uuid, so
SATA port changes do not matter) using the agenix secret, and
`/home/vlp/backup` mounts. If the disk is absent the unit exits 0 and
`backup_data` fails loudly (mail alert) instead of writing to the local
disk — by design.

## Phase 3 — restore service state from the backup

Sources: `/home/vlp/backup` (LUKS disk) or, if that disk is gone,
`azul:/home/vlp/backup_maison/` (rsync over Tailscale, SSH port 1337).

| State | Backup location | Restore |
| --- | --- | --- |
| *arr + cleanuparr configs | `servarr/` (snapshot by `backup_servarr`, 2 AM) | per service: `systemctl stop <svc>`, `rsync -a servarr/<svc>/ <dataDir>/`, `chown -R <user>:<group> <dataDir>`, `systemctl start <svc>` |
| Home Assistant | `hass/` | `rsync -a hass/ /var/lib/hass/` then `chown -R vlp:users /var/lib/hass` |
| Radicale | `radicale/` | `rsync -a radicale/ /var/lib/radicale/` then `chown -R vlp:radicale /var/lib/radicale` |
| Miniflux DB | `miniflux/miniflux.sql.gz` | `runuser -u postgres -- psql miniflux < miniflux.sql.gz` |
| Immich DB | `immich/immich.sql.gz` | same, database `immich` (photos are on the NAS) |
| Vaultwarden | `vaultwarden/` | procedure in `services/vaultwarden.nix` (stop, rsync, chown, start) |

The *arr data directories are not hardcoded anywhere — read them from the
evaluated config, e.g. `nix eval .#nixosConfigurations.maison.config.services.sonarr.dataDir`
(sonarr lives in `/var/lib/sonarr/.config/NzbDrone`, seerr in
`/var/lib/jellyseerr`, ...). `system/timers.nix` has the same mapping in
`servarrState`.

## Phase 4 — the steps that cannot be declarative

- `tailscale up` — interactive login against the self-hosted headscale
  (no `authKey` is declared in `configuration.nix`). Until this runs there
  is no Tailscale access to the machine.
- NFS mounts come up on first access (automount); the NAS must be
  reachable. Services that bind `/mnt/media` wait for it.
- Caddy regenerates its ACME account and certificates on first request
  (`/var/lib/caddy` is not backed up) — expect a few minutes of
  certificate issuance, and watch Let's Encrypt rate limits if this
  happens repeatedly.
- If no `servarr` backup exists: first-run setup in the Prowlarr and
  Seerr UIs (admin account, API keys), then point Radarr/Sonarr/Lidarr at
  Prowlarr and the download clients at SABnzbd/Transmission.

## Known gaps — local state that is NOT backed up

Recreating these is possible but manual:

- ntfy: `auth.db` (access tokens) and `cache.db` in `/var/lib/ntfy-sh` —
  users/tokens are re-created with the `ntfy` CLI, but every consumer
  token changes.
- filebrowser: `database.db` in `/var/lib/filebrowser` — share links and
  users.
- etherpad-lite: database in `/var/lib/etherpad-lite` — pads' content.
- murmur: sqlite db under `/var/lib/murmur` — users and channels.
- caddy: `/var/lib/caddy` — ACME account/certs, auto-regenerated.

Syncthing needs nothing: its dataDir is `/mnt/data` on the NAS and the
peers' device IDs are pinned in `services/syncthing.nix`.

## Phase 5 — verification checklist

- `systemctl --failed` → empty.
- `systemctl list-timers backup_servarr backup_data remote_backup_data` →
  all scheduled.
- `mount | grep /mnt` → NAS mounts present (they automount on access).
- `systemctl status openvpn-officeVPN` → tun0 up (public IP = FDN VPN).
- `tailscale status` → maison registered on headscale.
- Spot-check the media stack on the Tailscale IP: Prowlarr `9696`,
  Radarr `7878`, Sonarr `8989`, Lidarr `8686`, SABnzbd `8085`,
  Transmission `9091`, Cleanuparr `11011` (`curl -s
  http://127.0.0.1:11011/health` locally) — all should answer.
- ntfy: publish one test message to an existing topic.
- End-to-end: add one movie in Radarr and watch it grab → import → appear
  in Jellyfin. That exercises Prowlarr → Radarr → SABnzbd/Transmission →
  /mnt/media → Jellyfin in one shot.
