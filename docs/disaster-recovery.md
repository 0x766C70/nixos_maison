# Disaster recovery — rebuilding `maison` from scratch

Runbook for a full loss of the `maison` host (disk failure, theft, fire).
`chat-context.md` is the standing context; this file is the emergency
procedure. It must stay in sync with the configuration: when a service, a
secret or a backup changes, update this file in the same commit.

## What survives a host loss

- The git repository (public on GitHub): the ENTIRE machine configuration.
  The *arr runtime tuning (indexers synced from Prowlarr, TRaSH settings)
  is applied declaratively by `recyclarr-sync.timer` from
  `services/recyclarr.nix`; the *arr API keys it needs come from the
  agenix secret `recyclarr-env.age` (decrypted at boot from the root SSH
  key), so no *arr UI configuration step is needed beyond the admin
  account.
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
| *arr stack + cleanuparr + maintainerr configs | `servarr/` (snapshot by `backup_servarr`, 2 AM) | per service: `systemctl stop <svc>`, `rsync -a servarr/<svc>/ <dataDir>/`, `chown -R <user>:<group> <dataDir>`, `systemctl start <svc>` |
| ntfy `auth.db`, filebrowser, etherpad-lite, murmur, jellyfin | `local/` (snapshot by `backup_local`, 2:05 AM) | same procedure with `local/<svc>/` |

Jellyfin's snapshot covers `config/` + `data/` (incl. `jellyfin.db` with
users, watch state and API keys — among them the dedicated `radarr` key
that the Radarr MediaBrowser connector uses to trigger a library update on
every movie import) but not `transcodes/`/`cache/` (rebuilt by a library
scan; the media lives on the NAS). The Radarr connector itself lives in
Radarr's DB under `servarr/radarr`, so the scan-on-import survives a
restore as long as both snapshots are restored.
| Home Assistant | `hass/` | `rsync -a hass/ /var/lib/hass/` then `chown -R vlp:users /var/lib/hass` |
| Radicale | `radicale/` | `rsync -a radicale/ /var/lib/radicale/` then `chown -R vlp:radicale /var/lib/radicale` |
| Miniflux DB | `miniflux/miniflux.sql.gz` | `runuser -u postgres -- psql miniflux < miniflux.sql.gz` |
| Immich DB | `immich/immich.sql.gz` | same, database `immich` (photos are on the NAS) |
| Vaultwarden | `vaultwarden/` | procedure in `services/vaultwarden.nix` (stop, rsync, chown, start) |

The *arr data directories are not hardcoded anywhere — read them from the
evaluated config, e.g. `nix eval .#nixosConfigurations.maison.config.services.sonarr.dataDir`
(sonarr lives in `/var/lib/sonarr/.config/NzbDrone`, seerr in
`/var/lib/jellyseerr`, ...). `system/timers.nix` has the same mappings in
`servarrState` (→ `servarr/`) and `miscState` (→ `local/`).

## Phase 4 — the steps that cannot be declarative

- `tailscale up` — interactive login against the self-hosted headscale
  (no `authKey` is declared in `configuration.nix`). Until this runs there
  is no Tailscale access to the machine.
- NFS mounts come up on first access (automount); the NAS must be
  reachable. Services that bind `/mnt/media` wait for it.
- Caddy regenerates its ACME account and certificates on first request
  (`/var/lib/caddy` is not backed up) — expect a few minutes of
  certificate issuance, and watch Let's Encrypt rate limits if this
  happens repeatedly. Certs are issued via DNS-01 at Infomaniak
  (`acme_dns` in `system/caddy.nix`), which needs the `dns_infomaniak`
  agenix secret — it is decrypted from the root key like every secret,
  so it is present after step 4 of phase 1.
- If no `servarr` backup exists: first-run setup in the Prowlarr and
  Seerr UIs (admin account, API keys), then point Radarr/Sonarr/Lidarr at
  Prowlarr and the download clients at SABnzbd/Transmission. Same for
  Maintainerr (admin account, Jellyfin + Radarr/Sonarr keys, then the
  cleanup rules) - its UI lives on port 6246 (tailscale0 only). The UI
  login is the app's API key, stored in `secrets/maintainerr-apikey.age`
  (readable at runtime by vlp at `/run/agenix/maintainerr-apikey`).
- Home Assistant network settings are UI-managed since 2026.12 (the `http:`
  YAML block is deprecated and stops working in 2027.2, and is no longer in
  `services/ha.nix`). On a fresh install, set once under Settings > System >
  Network: `use_x_forwarded_for` ON and trusted proxies `127.0.0.1`, `::1`,
  `100.64.0.0/10` (tailnet range - proxy-766c70 forwards maison.766c70.com
  over the tailnet; without it HA returns 400 to proxied requests). The
  values normally live in `.storage`, which is part of the HA config dir
  restored from backup; only a no-backup rebuild needs the manual step.
- Redacted for the public repo: `system/fail2ban.nix` ships WITHOUT the
  host's own public IPv6 /64 in `ignoreIP` (see the placeholder comment
  there) — re-add it after a from-scratch install, or fail2ban may ban
  the host's own hairpin traffic coming through the FDN tunnel.
  `docs/chat-context.md` likewise keeps `<PUBLIC_IPV4>` /
  `<PUBLIC_IPV6_PREFIX>` placeholders for the server's public addresses.

## Known gaps — local state that is NOT backed up

- caddy: `/var/lib/caddy` — ACME account/certs, auto-regenerated on first
  request (watch Let's Encrypt rate limits on repeated rebuilds).
- ntfy `cache.db` — message cache only, rebuilt on demand; `auth.db` (the
  access tokens) IS backed up via `servarr/ntfy`.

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
