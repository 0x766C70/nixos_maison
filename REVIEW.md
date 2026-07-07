# 🔒 NixOS Security Review

*Updated review - 2026-07-07 (rev 4)*

---

## Executive Summary

**Overall status:** ✅ **Target reached — cross-seed secrets migrated, two new services added cleanly**

The critical finding from rev 3 is closed: the five plaintext cross-seed API keys are gone from `services/servarr.nix`. They are now in an agenix-managed `.age` file referenced via `settingsFile`. Two new services arrived — Syncthing and Radicale — both wired to agenix secrets from the start. Nextcloud has been removed from the active configuration entirely.

What remains: **one medium finding** (OpenVPN config outside the declarative secret flow), plus two minor housekeeping items. No critical or high findings are open.

---

## Current Security Grade

**Grade: A-**

Previous grade was B. The upgrade reflects:

- ✅ Cross-seed API keys fully migrated to agenix — plaintext cluster eliminated
- ✅ Syncthing added with GUI password managed by agenix (`syncthing.age`)
- ✅ Radicale added with user database managed by agenix (`radicale_users.age`, bcrypt)
- ✅ Nextcloud removed — attack surface reduced, associated Caddy vhost and fail2ban jail gone

Why not higher:

1. **OpenVPN `/root/fdn.conf` still lives outside the declarative secret flow.**
2. Two minor items (see below) hold back the last half-grade.

---

## Resolved Findings

### ✅ 1. Plaintext cross-seed API keys committed to the repository — FIXED

**Previous severity:** Critical
**Files addressed:** `services/servarr.nix`, `secrets/agenix.nix`, `secrets/cross_seed.age` (new)

The five inline API keys (three Prowlarr indexer URLs, one Radarr, one Sonarr) are gone. `services.cross-seed` now reads:

```nix
settingsFile = config.age.secrets.cross_seed.path;
```

The secret is owned by `servarr:servarr`, mode `0400`. Correct pattern, correctly applied.

---

### ✅ 2. MQTT credentials were committed in plaintext — FIXED

**Previous severity:** Critical
*(First resolved in rev 3 — remains resolved.)*

All three Mosquitto credential sets managed via `secrets/mqtt.age`, `secrets/meshmap.age`, `secrets/liammap.age`. Ownership `mosquitto:mosquitto`, mode `0400`.

---

### ✅ 3. Admin services were exposed more broadly than intended — FIXED

**Previous severity:** High
*(First resolved in rev 2 — remains resolved.)*

Media and admin services bound behind Tailscale, firewall allowances scoped to `interfaces."tailscale0"` only.

---

### ✅ 4. Fail2ban jails referenced Caddy vhosts that no longer exist — FIXED

**Previous severity:** Medium
*(First resolved in rev 3 — remains resolved.)*

With Nextcloud now fully removed, the fail2ban config monitors only `sshd` (systemd backend). Clean.

---

### ✅ 5. Firewall port comment typos — FIXED

**Previous severity:** Nice to have
*(First resolved in rev 3 — remains resolved.)*

---

## Medium Priority Findings

### 6. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — **not yet resolved**
**File:** `configuration.nix:152-154`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

Still the odd one out — not reproducible, not versioned, not protected through the same secret-management path as the rest of the system. "Trust me, it's in `/root`" is not a deployment strategy.

### Recommended fix

- If the file contains sensitive material (it almost certainly does): store it through **agenix**.
- If it is not sensitive: import it from the repository with `builtins.readFile`.

---

## Minor Findings

### 7. `luks_sda1.age` exists in `secrets/` but has no agenix consumer 🔍

**Severity:** Nice to have
**Files:** `secrets/secrets.nix:10`, `secrets/luks_sda1.age`

`luks_sda1.age` is defined in `secrets.nix` (public keys assigned, file present), but there is no `age.secrets.luks_sda1` entry in `secrets/agenix.nix`. The secret is encrypted and inert — the system never decrypts or uses it. Either wire it up or remove it.

---

### 8. Syncthing and Radicale bind to `0.0.0.0` 🔍

**Severity:** Nice to have
**Files:** `services/syncthing.nix:9`, `services/radicale.nix:9`

```nix
guiAddress = "0.0.0.0:8384";       # syncthing
server.hosts = [ "0.0.0.0:5232" ]; # radicale
```

Both ports (8384, 5232) are correctly restricted to `tailscale0` in the firewall. The firewall is the only layer enforcing access control here; the services themselves accept connections from anywhere. A defence-in-depth approach would bind them to the Tailscale IP (`100.x.x.x`) directly. Low risk given the firewall is nftables-backed, but easy to harden.

---

### 9. Nextcloud-related packages still present after service removal 🔍

**Severity:** Nice to have
**File:** `apps.nix:74-76`

```nix
exiftool   # Nextcloud Memories metadata extraction.
ffmpeg     # Media previews/transcoding helpers.
imagemagick # Nextcloud preview generation.
```

`exiftool` and `imagemagick` are in `apps.nix` with comments explicitly tying them to Nextcloud, which no longer exists in the config. `ffmpeg` may still be useful for other media work. Clean up the dead weight.

---

## Security Strengths

1. **SSH hardening**
   - `PasswordAuthentication = false`
   - `PermitRootLogin = "prohibit-password"`
   - `AllowUsers = [ "vlp" ]`
   - Custom port (`1337`) monitored by fail2ban

2. **Secrets managed by agenix** (nine secrets, all correctly owned and mode `0400`)
   - Prometheus remote write password
   - Mail password (`vlp`-owned)
   - LUKS backup disk unlock material
   - Mosquitto local listener password
   - MQTT bridge credentials for meshtastic.org
   - MQTT bridge credentials for liamcottle.net
   - Cross-seed settings file (API keys) *(new in rev 4)*
   - Radicale user database *(new in rev 4)*
   - Syncthing GUI password *(new in rev 4)*

3. **Network controls**
   - `networking.nftables.enable = true`
   - Firewall explicitly enabled
   - Admin/media ports (Jellyfin, Sonarr, Radarr, Lidarr, Prowlarr, SABnzbd, Transmission, Seerr, Immich, ntfy, Radicale, Syncthing) scoped to `tailscale0`
   - Public TCP allow-list is one port (`1337`)
   - Caddy HTTP/HTTPS and MQTT/BitTorrent scoped to `tun0` (OpenVPN) only

4. **Caddy security headers**
   - `start.766c70.com` and `ntfy.766c70.com` both carry `HSTS`, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`
   - ntfy uses `X-Frame-Options: DENY` (appropriate for a notification service)

5. **ntfy authentication**
   - `auth-default-access = "deny-all"`
   - Per-user bcrypt credentials
   - Only accessible behind Caddy reverse proxy (listens on `127.0.0.1:2586`)

6. **Encrypted backup disk**
   - Dedicated LUKS service
   - Secret file mode `0400`, `nofail` avoids boot deadlocks

---

## Priority Remediation Order

### Do now

1. Move `/root/fdn.conf` into agenix or the repository (`configuration.nix:152`).

### Do next

2. Wire `luks_sda1.age` into `agenix.nix` (or delete the orphaned file).
3. Bind Syncthing and Radicale to the Tailscale IP instead of `0.0.0.0`.
4. Remove stale Nextcloud packages (`exiftool`, `imagemagick`) from `apps.nix`.

---

## Bottom Line

The cross-seed migration closes the last critical gap. Nine secrets are now in agenix, all with correct ownership and restrictive permissions. Two new services (Syncthing, Radicale) arrived already wired to agenix — that's the right instinct and the right execution.

The only genuine concern is the OpenVPN config sitting in `/root`. Everything else on the list is housekeeping. Get that file into agenix and this config is properly done.

---

**Review Date:** 2026-07-07 (rev 4)
**Reviewer:** botbot
**Config Baseline:** `flake.nix` tracks `nixos-26.05`
**Status:** ✅ **No critical or high findings open — one medium finding remains**

*"The bomb is defused. Last wire cut. Go ahead and celebrate — but don't push that OpenVPN config to `/root/fdn.conf` on the new machine too, or we're back to square one."*
