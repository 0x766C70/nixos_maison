# 🔒 NixOS Security Review

*Updated review - 2026-06-12 (rev 3)*

---

## Executive Summary

**Overall status:** ⚠️ **Meaningful progress — MQTT secrets migrated, one credential cluster remains**

This revision captures the hardening applied since rev 2. The MQTT credential cluster — all three sets of plaintext credentials in `services/mqtt.nix` — has been moved to agenix-managed `.age` files. The fail2ban config is clean: stale jails referencing defunct Caddy vhosts are gone. Firewall port comments are now correct. Caddy gained security headers on the Nextcloud vhost and picks up two additional vhosts.

What remains: **cross-seed API keys** embedded in `services/servarr.nix` are still committed in plaintext. That's five keys across Prowlarr, Radarr, and Sonarr. Rotate those and move them to agenix, and this config is in genuinely good shape.

---

## Current Security Grade

**Grade: B**

Previous grade was B-. The upgrade reflects:

- ✅ MQTT credentials fully migrated to agenix (all three secret sets)
- ✅ Stale fail2ban jails removed — config now matches active Caddy vhosts
- ✅ Firewall port numbers corrected (`8096` Jellyfin, `5055` Seerr)
- ✅ Caddy security headers added on `nuage.vlp.fdn.fr`

Why not higher:

1. **Cross-seed API keys still committed in plaintext** in `services/servarr.nix`.
2. **OpenVPN config still lives outside the Nix store / agenix flow.**

Rotate the remaining credentials and this reaches **A-** territory.

---

## Critical Findings

### 1. Plaintext cross-seed API keys committed to the repository 🚨

**Severity:** Critical — **not yet resolved**
**File:** `services/servarr.nix:56-62`

```nix
torznab = [
  "http://maison.vlpnet.hs.766c70.com:9696/3/api?apikey=574de5b24a63bffea617e6f32a30c59cf04d37623f34b1e032637cc025616b7f"
  "http://maison.vlpnet.hs.766c70.com:9696/5/api?apikey=94b7a2efcf01b7d90788bdea9caef7a1"
  "http://maison.vlpnet.hs.766c70.com:9696/7/api?apikey=tr4k_e50c2eedac21f9193ccc8a447c1d7c0dc72de5fe9eedaa7a76639fa274e9b719"
];
radarr = [ "http://maison.vlpnet.hs.766c70.com:7878?apikey=a190080beecd41078b306dabd32f6e95" ];
sonarr = [ "http://maison.vlpnet.hs.766c70.com:8989?apikey=ac2fa9c6aa3a444a852555c562c0243f" ];
```

### What is exposed

Five API keys committed in plaintext: three Prowlarr indexer keys and one each for Radarr and Sonarr.

### Why this matters

Same principle as before — if this repo is ever shared, mirrored, or made public, all five keys are compromised. These are service API keys with full read/write access to their respective applications.

### Required fix

1. **Rotate all five keys immediately.**
2. Add an `age.secrets.cross_seed` entry in `secrets/agenix.nix`.
3. Switch `services.cross-seed.settings` to reference a `settingsFile` or `environmentFile` pointed at the decrypted secret, rather than inlining URLs.

---

## Resolved Findings

### ✅ 2. MQTT credentials were committed in plaintext — FIXED

**Previous severity:** Critical
**Files addressed:**
- `services/mqtt.nix`
- `secrets/agenix.nix`
- `secrets/mqtt.age`, `secrets/meshmap.age`, `secrets/liammap.age` (new)

### What was fixed

All three credential sets that were hardcoded in `mqtt.nix` are now agenix-managed:

| Credential | Before | After |
|---|---|---|
| Local Mosquitto listener password (`vlp123`) | hardcoded string | `config.age.secrets.mqtt.path` |
| Remote bridge password (`mqtt.meshtastic.org`) | hardcoded string | `config.age.secrets.meshmap.path` |
| Remote bridge password (`mqtt.meshtastic.liamcottle.net`) | hardcoded string | `config.age.secrets.liammap.path` |

Three new `.age` files added to `secrets/`. Ownership is set to `mosquitto:mosquitto` with mode `0400`. This is exactly the right pattern.

---

### ✅ 3. Admin services were exposed more broadly than intended — FIXED

**Previous severity:** High
*(First resolved in rev 2 — remains resolved.)*

Media and admin services (Transmission, SABnzbd, Prowlarr, Radarr, Sonarr, Seerr, Jellyfin) are bound to Tailscale addresses and firewall allowances are scoped to `interfaces."tailscale0"` only.

---

### ✅ 4. Fail2ban jails referenced Caddy vhosts that no longer exist — FIXED

**Previous severity:** Medium
**Files addressed:** `system/fail2ban.nix`

The stale jails monitoring `/var/log/caddy/access-dl.vlp.fdn.fr.log` and `/var/log/caddy/access-laptop.vlp.fdn.fr.log` are gone. The current fail2ban config monitors only `sshd` (systemd backend) and Nextcloud login failures — both pointing at real, active log sources.

---

### ✅ 5. Firewall comment typos — FIXED

**Previous severity:** Nice to have
**File:** `system/firewall.nix`

Port numbers in the `tailscaleTCPPorts` block now match the actual services: `8096` for Jellyfin and `5055` for Seerr.

---

## Medium Priority Findings

### 6. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — **not yet resolved**
**File:** `configuration.nix:126-128`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

### Why this matters

Still the odd one out: not reproducible, not versioned, not protected through the same secret-management path as the rest of the system. "Trust me, bro" is not a security control.

### Recommended fix

- If the file contains sensitive material: store it through **agenix**.
- If it is not sensitive: import it from the repository with `builtins.readFile`.

---

## Security Strengths

1. **SSH hardening**
   - `PasswordAuthentication = false`
   - `PermitRootLogin = "prohibit-password"`
   - `AllowUsers = [ "vlp" ]`
   - Custom port (`1337`) monitored by fail2ban

2. **Secrets managed by agenix**
   - Nextcloud admin password
   - Prometheus remote write password
   - Mail password
   - LUKS unlock material
   - Mosquitto local listener password *(new)*
   - MQTT bridge credentials for meshtastic.org *(new)*
   - MQTT bridge credentials for liamcottle.net *(new)*

3. **Network controls**
   - `networking.nftables.enable = true`
   - Firewall is explicitly enabled
   - Media/admin ports scoped to `tailscale0`
   - Public TCP allow-list is small (80, 443, 1337, 1883)
   - BitTorrent port scoped to `tun0` only

4. **Nextcloud placement**
   - Nginx listens on `127.0.0.1:8080`
   - Caddy fronts it with security headers (`HSTS`, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`) *(new)*

5. **Encrypted backup disk**
   - Dedicated LUKS service
   - Secret file mode set to `0400`
   - `nofail` avoids boot deadlocks

---

## Priority Remediation Order

### Do now

1. Rotate all five API keys currently committed in `services/servarr.nix` (cross-seed torznab/radarr/sonarr keys).
2. Move those keys to agenix-managed secrets and reference them via a secrets file.

### Do next

3. Move `/root/fdn.conf` into agenix or the repository.

---

## Bottom Line

The MQTT migration is the real win here — three secret sets moved to agenix with correct ownership and permissions. That's the right pattern applied correctly. The fail2ban cleanup and firewall corrections are smaller but real.

The last plaintext cluster is the cross-seed API keys in `servarr.nix`. Five keys, one file, same fix as everything else that's been done so far. Rotate, encrypt, reference. That's it.

Do that and the config earns its **A-**.

---

**Review Date:** 2026-06-12 (rev 3)
**Reviewer:** botbot
**Config Baseline:** `flake.nix` tracks `nixos-26.05`
**Status:** ⚠️ **MQTT secrets resolved — cross-seed API keys still require rotation**

*"Three down, one to go. You're basically defusing a bomb here — don't celebrate until the last wire is cut."*
