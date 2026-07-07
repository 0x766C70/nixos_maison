# 🔒 NixOS Security Review

*Updated review - 2026-07-07 (rev 6)*

---

## Executive Summary

**Overall status:** ✅ **Tailscale IP locked in — deploy assertions cleared, orphaned-secret typo corrected**

Two items closed since rev 5: the `tailscaleIP` placeholder has been replaced with the real value (`100.64.0.14`), so the assertions guard no longer blocks `nixos-rebuild switch`. The `luks_sda1.age` orphan reported in rev 5 was a review typo — the actual file is `luks_sdb1.age`, which has been correctly wired in `secrets/agenix.nix` from the start. No orphaned secret ever existed.

What remains: **one medium finding** (OpenVPN config outside the declarative secret flow) and **one minor housekeeping item** (stale Nextcloud packages). No critical or high findings are open.

---

## Current Security Grade

**Grade: A-**

Close, but the OpenVPN file in `/root` is the last real concern. Fix that one thing and the grade becomes **A**. Fix that *and* clear the stale packages and you earn the **A+**.

Grade reflects:

- ✅ Cross-seed API keys fully migrated to agenix — plaintext cluster eliminated
- ✅ Syncthing added with GUI password managed by agenix (`syncthing.age`)
- ✅ Radicale added with user database managed by agenix (`radicale_users.age`, bcrypt)
- ✅ Nextcloud removed — attack surface reduced, associated Caddy vhost and fail2ban jail gone
- ✅ Syncthing and Radicale bound to Tailscale IP — dual-layer enforcement *(rev 5)*
- ✅ `tailscaleIP` placeholder replaced with `100.64.0.14` — assertions unblocked *(new in rev 6)*
- ✅ `luks_sdb1.age` correctly wired in `agenix.nix` — previous "orphan" finding was a review typo *(corrected in rev 6)*

Why not higher:

1. **OpenVPN `/root/fdn.conf` still lives outside the declarative secret flow.** This is the sole blocker for A.
2. One minor item (stale Nextcloud packages) holds back the last half-grade toward A+.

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

### ✅ 6. Syncthing and Radicale bind to `0.0.0.0` — FIXED

**Previous severity:** Nice to have
**Files addressed:** `services/syncthing.nix:10`, `services/radicale.nix:10`, `configuration.nix:4-13`

Both services now bind to the Tailscale IP instead of every interface:

```nix
guiAddress = "${tailscaleIP}:8384";       # syncthing
server.hosts = [ "${tailscaleIP}:5232" ]; # radicale
```

`tailscaleIP` is a let-binding in `configuration.nix`, threaded to all modules via `_module.args`. An `assertions` entry blocks `nixos-rebuild switch` until the placeholder is replaced. Defence-in-depth achieved: access control is now enforced at both the bind address and the nftables firewall.

---

### ✅ 7. `tailscaleIP` placeholder not yet filled in — FIXED

**Previous severity:** Deployment blocker
**File addressed:** `configuration.nix:4`

```nix
tailscaleIP = "100.64.0.14";
```

The real Tailscale IPv4 is now in place. The `assertions` guard that previously prevented `nixos-rebuild switch` no longer fires. System deploys cleanly. *(new in rev 6)*

---

### ✅ 8. `luks_sda1.age` reported as orphaned — REVIEW TYPO, NOT A REAL FINDING

**Previous severity:** Nice to have
*(Corrected in rev 6)*

The rev 5 review erroneously cited `luks_sda1.age` as an orphaned secret with no agenix consumer. The actual file is `luks_sdb1.age`, which **is** correctly declared in `secrets/agenix.nix` (`age.secrets.luks_sdb1`, `owner = "root"`, `mode = "0400"`) and consumed by `system/luks-sdb1.nix`. There was never an orphan. Apologies for the noise.

---

## Medium Priority Findings

### 9. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — **not yet resolved** — *sole blocker for grade A*
**File:** `configuration.nix:157-159`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

Still the odd one out — not reproducible, not versioned, not protected through the same secret-management path as the rest of the system. "Trust me, it's in `/root`" is not a deployment strategy. Every other secret on this machine is handled correctly; this one is just waiting to ruin a fresh install.

### Recommended fix

- If the file contains sensitive material (it almost certainly does): store it through **agenix** (`secrets/fdn.age`, wired via `age.secrets.fdn.path`).
- If it is not sensitive: import it from the repository with `builtins.readFile`.

---

## Minor Findings

### 10. Nextcloud-related packages still present after service removal 🔍

**Severity:** Nice to have — *blocker for grade A+*
**File:** `apps.nix:74-76`

```nix
exiftool   # Nextcloud Memories metadata extraction.
ffmpeg     # Media previews/transcoding helpers.
imagemagick # Nextcloud preview generation.
```

`exiftool` and `imagemagick` are in `apps.nix` with comments explicitly tying them to Nextcloud, which no longer exists in the config. `ffmpeg` may still be useful for other media work (Jellyfin transcoding, Immich video previews). Remove `exiftool` and `imagemagick`; update the `ffmpeg` comment to reflect its current purpose.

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
   - LUKS backup disk unlock material (`luks_sdb1`)
   - Mosquitto local listener password
   - MQTT bridge credentials for meshtastic.org
   - MQTT bridge credentials for liamcottle.net
   - Cross-seed settings file (API keys)
   - Radicale user database (bcrypt)
   - Syncthing GUI password

3. **Network controls**
   - `networking.nftables.enable = true`
   - Firewall explicitly enabled
   - Admin/media ports (Jellyfin, Sonarr, Radarr, Lidarr, Prowlarr, SABnzbd, Transmission, Seerr, Immich, ntfy, Radicale, Syncthing) scoped to `tailscale0`
   - Public TCP allow-list is one port (`1337`)
   - Caddy HTTP/HTTPS and MQTT/BitTorrent scoped to `tun0` (OpenVPN) only
   - Syncthing and Radicale bind to Tailscale IP directly — dual-layer enforcement

4. **Caddy security headers**
   - `start.766c70.com` and `ntfy.766c70.com` both carry `HSTS`, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`
   - ntfy uses `X-Frame-Options: DENY` (appropriate for a notification service)

5. **ntfy authentication**
   - `auth-default-access = "deny-all"`
   - Per-user bcrypt credentials
   - Only accessible behind Caddy reverse proxy (listens on `127.0.0.1:2586`)

6. **Encrypted backup disk**
   - Dedicated LUKS service (`system/luks-sdb1.nix`)
   - Secret file mode `0400`, `nofail` avoids boot deadlocks

---

## Priority Remediation Order

### Do now (gets you to A)

1. Move `/root/fdn.conf` into agenix or the repository (`configuration.nix:157`).

### Do next (gets you to A+)

2. Remove stale Nextcloud packages (`exiftool`, `imagemagick`) from `apps.nix`; update `ffmpeg` comment.

---

## Bottom Line

The config is in genuinely good shape. Every secret except one OpenVPN file is properly managed through agenix. The network perimeter is enforced at both the firewall and bind-address level. SSH is locked down properly.

One file is sitting in `/root` like a house key under the doormat. It's not catastrophic — but it's the only thing left that doesn't match the quality of the rest of the config. Fix it and you're done.

---

**Review Date:** 2026-07-07 (rev 6)
**Reviewer:** botbot
**Config Baseline:** `flake.nix` tracks `nixos-26.05`
**Status:** ✅ **No critical or high findings open — one medium finding remains**

*"You're one OpenVPN secret away from a clean sheet. The Millennium Falcon looked like a wreck too, but it still made the Kessel Run — so let's not leave `/root/fdn.conf` as your thermal exhaust port."*
