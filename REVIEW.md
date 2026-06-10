# 🔒 NixOS Security Review

*Updated review - 2026-06-04 (rev 2)*

---

## Executive Summary

**Overall status:** ⚠️ **Improving — service exposure fixed, credentials still open**

This review reflects a round of security hardening that has been applied since the previous pass. The service-exposure finding (previously High) has been fully addressed: media and admin services are now bound to Tailscale addresses and their firewall allowances are scoped to the `tailscale0` interface only. That is real progress and worth acknowledging.

What remains: **committed credentials** in tracked Nix files are still the top risk. Until those are rotated and moved to agenix, the skeleton is solid but the doors are unlocked.

---

## Current Security Grade

**Grade: B-**

Previous grade was C+. The upgrade reflects:

- ✅ Service bind addresses tightened to Tailscale IP range (`100.64.x.x`)
- ✅ `openFirewall` / `openRPCPort` removed from media services
- ✅ Admin port allowances explicitly scoped to `tailscale0` in `firewall.nix`

Why not higher:

1. **Secrets are still committed in plaintext** in tracked Nix files.
2. **One VPN config still lives outside the Nix store / agenix flow.**
3. **Fail2ban jails reference vhosts that no longer exist in the Caddy config.**

Rotate the credentials and move them to agenix, and this reaches **A-** territory.

---

## Critical Findings

### 1. Plaintext credentials committed to the repository 🚨

**Severity:** Critical — **not yet resolved**
**Files:**
- `services/transmission.nix:51-56` — cross-seed API keys for Prowlarr, Radarr, Sonarr
- `services/mqtt.nix:15` — local Mosquitto listener password
- `services/mqtt.nix:29` — remote MQTT bridge credentials (`mqtt.meshtastic.org`)
- `services/mqtt.nix:50-51` — remote MQTT bridge credentials (`mqtt.meshtastic.liamcottle.net`)

### What is exposed

- Multiple API keys embedded directly in `cross-seed` URLs for Prowlarr, Radarr, and Sonarr.
- The local Mosquitto listener password (`vlp123`) is hardcoded.
- Remote MQTT bridge credentials (`large4cats`, `uplink`/`uplink`) are hardcoded.

### Why this matters

If this repository is shared, mirrored, or ever becomes public, those credentials are compromised. Hardcoding secrets in Nix files is the infrastructure equivalent of leaving your house key under a doormat labeled "house key".

### Required fix

1. **Rotate every exposed credential immediately.**
2. Move them to **agenix** (or another encrypted secret source).
3. Reference them via `passwordFile`, `environmentFile`, or generated config fragments instead of inline strings.

---

## Resolved Findings

### ✅ 2. Admin services were exposed more broadly than intended — FIXED

**Previous severity:** High
**Files addressed:**
- `services/transmission.nix`
- `services/firewall.nix`

### What was fixed

The following changes were applied and the exposure is now properly scoped to Tailscale:

| Setting | Before | After |
|---|---|---|
| `rpc-bind-address` (Transmission) | `"0.0.0.0"` | `"100.64.0.*"` |
| `settings.misc.host` (SABnzbd) | `"0.0.0.0"` | `"100.64.*.*"` |
| `openFirewall` / `openRPCPort` | present | removed |
| Admin port allowances | global | `interfaces."tailscale0"` only |

Media and admin services (Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Seerr) are now only reachable over Tailscale. This matches the intended topology described in the README.

One minor note: the firewall comment block has a typo — it says `# 8086 Jellyfin` but the Jellyfin port in the allow-list is `8096`, and `# 5054 Seerr` should be `5055`. Cosmetic, but worth a quick fix to avoid future confusion.

---

## Medium Priority Findings

### 3. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — **not yet resolved**
**File:** `configuration.nix:124-126`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

### Why this matters

Still the odd one out: not reproducible, not versioned, not protected through the same secret-management path as the rest of the system. "Trust me, bro" is not a security control.

### Recommended fix

- If it is sensitive: store it through **agenix**.
- If it is not sensitive: import it from the repository with `builtins.readFile`.

---

### 4. Fail2ban jails still reference Caddy vhosts that no longer exist 🧱

**Severity:** Medium — **not yet resolved**
**Files:**
- `services/fail2ban.nix:39-88`
- `services/caddy.nix:7-16`

### What is wrong

The fail2ban config defines jails pointing to:

- `/var/log/caddy/access-dl.vlp.fdn.fr.log`
- `/var/log/caddy/access-laptop.vlp.fdn.fr.log`

The active Caddy config only defines `nuage.vlp.fdn.fr`. Those log files do not exist, so those jails are monitoring nothing.

### Recommended fix

- Remove stale jails if those vhosts are gone for good.
- Or reintroduce matching Caddy vhosts with logging and basic auth if the protection is still intended.

---

## Security Strengths That Are Still Real

1. **SSH hardening**
   - `PasswordAuthentication = false`
   - `PermitRootLogin = "prohibit-password"`
   - `AllowUsers = [ "vlp" ]`

2. **Secrets already using agenix**
   - Nextcloud admin password
   - Prometheus remote write password
   - Mail password
   - LUKS unlock material

3. **Network controls**
   - `networking.nftables.enable = true`
   - Firewall is explicitly enabled
   - Media/admin ports are now correctly scoped to `tailscale0`
   - Public TCP allow-list is small (80, 443, 1337, 1883)

4. **Nextcloud placement**
   - Nginx listens on `127.0.0.1:8080`
   - Caddy fronts it instead of exposing the app stack directly

5. **Encrypted backup disk**
   - Dedicated LUKS service
   - Secret file mode set to `0400`
   - `nofail` avoids boot deadlocks

---

## Priority Remediation Order

### Do now

1. Rotate all credentials currently committed in:
   - `services/transmission.nix` (cross-seed API keys)
   - `services/mqtt.nix` (Mosquitto password, bridge credentials)
2. Move those credentials to agenix-managed secrets.

### Do next

3. Move `/root/fdn.conf` into agenix or the repository.
4. Reconcile fail2ban jails with the actual active Caddy vhosts.

### Nice to have

5. Fix firewall comment typos (`8086` → `8096` for Jellyfin, `5054` → `5055` for Seerr).
6. Re-run a security review after the secret rotation so the document reflects reality.

---

## Bottom Line

The service-exposure cleanup is meaningful and should be acknowledged — the Tailscale-only model is now actually enforced, not just aspirational. That moves the needle.

But committed credentials are not optional polish. Until those are rotated and moved to agenix, the exposure risk from a potential repo leak remains real. That's the one remaining item that genuinely matters.

Fix the secrets, and this config earns its A-.

---

**Review Date:** 2026-06-04 (rev 2)
**Reviewer:** botbot
**Config Baseline:** `flake.nix` tracks `nixos-26.05`
**Status:** ⚠️ **Service exposure resolved — credential rotation still required**

*"You've sealed the exhaust port. Now stop leaving the reactor plans in the break room."*
