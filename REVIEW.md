# 🔒 NixOS Security Review

*Updated review - 2026-07-07 (rev 5)*

---

## Executive Summary

**Overall status:** ✅ **Defence-in-depth tightened — Syncthing and Radicale no longer accept connections from anywhere**

Finding #8 is closed: both Syncthing (port 8384) and Radicale (port 5232) now bind to the Tailscale IP instead of `0.0.0.0`. The change introduces a `tailscaleIP` let-binding in `configuration.nix`, threaded via `_module.args`, with an `assertions` guard that blocks `nixos-rebuild switch` until the real IP replaces the `TODO_TAILSCALE_IP` placeholder. Architecture is correct; fill in the actual IP before the next deploy.

What remains: **one medium finding** (OpenVPN config outside the declarative secret flow), plus two minor housekeeping items. No critical or high findings are open.

---

## Current Security Grade

**Grade: A-**

Unchanged from rev 4. The latest fix (finding #8) was a nice-to-have that adds a real second layer of defence, but it doesn't move the grade needle — the medium OpenVPN finding is still the blocker.

Grade reflects:

- ✅ Cross-seed API keys fully migrated to agenix — plaintext cluster eliminated
- ✅ Syncthing added with GUI password managed by agenix (`syncthing.age`)
- ✅ Radicale added with user database managed by agenix (`radicale_users.age`, bcrypt)
- ✅ Nextcloud removed — attack surface reduced, associated Caddy vhost and fail2ban jail gone
- ✅ Syncthing and Radicale now bind to Tailscale IP — firewall no longer the sole enforcement layer *(new in rev 5)*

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

### ✅ 6. Syncthing and Radicale bind to `0.0.0.0` — FIXED

**Previous severity:** Nice to have
**Files addressed:** `services/syncthing.nix:10`, `services/radicale.nix:10`, `configuration.nix:4-13`

Both services now bind to the Tailscale IP instead of every interface:

```nix
guiAddress = "${tailscaleIP}:8384";       # syncthing
server.hosts = [ "${tailscaleIP}:5232" ]; # radicale
```

`tailscaleIP` is a let-binding in `configuration.nix`, threaded to all modules via `_module.args`. An `assertions` entry blocks `nixos-rebuild switch` until the `"TODO_TAILSCALE_IP"` placeholder is replaced with the output of `tailscale ip --4`. Defence-in-depth achieved: access control is now enforced at both the bind address and the nftables firewall.

---

## Medium Priority Findings

### 7. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — **not yet resolved**
**File:** `configuration.nix:163-165`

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

### 8. `luks_sda1.age` exists in `secrets/` but has no agenix consumer 🔍

**Severity:** Nice to have
**Files:** `secrets/secrets.nix:10`, `secrets/luks_sda1.age`

`luks_sda1.age` is defined in `secrets.nix` (public keys assigned, file present), but there is no `age.secrets.luks_sda1` entry in `secrets/agenix.nix`. The secret is encrypted and inert — the system never decrypts or uses it. Either wire it up or remove it.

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
   - Syncthing and Radicale bind to Tailscale IP directly — dual-layer enforcement *(new in rev 5)*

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

1. Fill in `tailscaleIP` in `configuration.nix:6` (run `tailscale ip --4`, replace `TODO_TAILSCALE_IP`).
2. Move `/root/fdn.conf` into agenix or the repository (`configuration.nix:163`).

### Do next

3. Wire `luks_sda1.age` into `agenix.nix` (or delete the orphaned file).
4. Remove stale Nextcloud packages (`exiftool`, `imagemagick`) from `apps.nix`.

---

## Bottom Line

The cross-seed migration closed the last critical gap. Syncthing and Radicale are now properly bound to the Tailscale IP — defence-in-depth actually means something when both the firewall *and* the bind address enforce the boundary.

The only genuine concern is the OpenVPN config sitting in `/root`. Everything else on the list is housekeeping. Get that file into agenix and this config is properly done.

---

**Review Date:** 2026-07-07 (rev 5)
**Reviewer:** botbot
**Config Baseline:** `flake.nix` tracks `nixos-26.05`
**Status:** ✅ **No critical or high findings open — one medium finding remains**

*"Nicely done. But don't forget to swap out that `TODO_TAILSCALE_IP` placeholder before the next deploy — an assertion that never fires is just decorative."*
