# 🔒 NixOS Security Review

*Updated review - 2026-06-04*

---

## Executive Summary

**Overall status:** ⚠️ **Good foundations, but not yet security-clean**

This repository has several strong controls in place: SSH is key-only, nftables is enabled, some secrets are already handled through agenix, Nextcloud stays behind a local reverse-proxy chain, and the backup disk uses LUKS.

That said, the previous review was too optimistic. The current tree still contains **committed credentials** and **service exposure mismatches** that materially change the security picture. In other words: this setup has a solid skeleton, but a couple of loose thermal exhaust ports. Very Death Star.

---

## Current Security Grade

**Grade: C+**

Why not higher:

1. **Secrets are committed in plaintext** in tracked Nix files.
2. **Several admin/media services are more exposed than the repository documentation claims.**
3. **One VPN config still lives outside the Nix store / agenix flow.**

If the committed credentials are rotated and moved to agenix, and the firewall exposure is tightened to match the intended Tailscale-only model, this can climb back into **A-/A** territory pretty quickly.

---

## Critical Findings

### 1. Plaintext credentials committed to the repository 🚨

**Severity:** Critical  
**Files:**  
- `/tmp/workspace/0x766C70/nixos_maison/services/transmission.nix:58-63`  
- `/tmp/workspace/0x766C70/nixos_maison/services/mqtt.nix:10-15`  
- `/tmp/workspace/0x766C70/nixos_maison/services/mqtt.nix:27-29`  
- `/tmp/workspace/0x766C70/nixos_maison/services/mqtt.nix:49-51`

### What is exposed

- Multiple API keys are embedded directly in `cross-seed` URLs for Prowlarr, Radarr, and Sonarr.
- The local Mosquitto listener password is hardcoded.
- Remote MQTT bridge credentials are hardcoded as well.

### Why this matters

If this repository is shared, mirrored, or ever becomes public, those credentials should be treated as compromised already. Hardcoding secrets in Nix files is the infrastructure equivalent of leaving your house key under a doormat labeled “house key”.

### Required fix

1. **Rotate every exposed credential immediately.**
2. Move them to **agenix** (or another encrypted secret source).
3. Reference them via `passwordFile`, `environmentFile`, or generated config fragments instead of inline strings.

---

## High Priority Findings

### 2. Admin services are likely exposed more broadly than intended 🌐

**Severity:** High  
**Files:**  
- `/tmp/workspace/0x766C70/nixos_maison/services/transmission.nix:7-49`  
- `/tmp/workspace/0x766C70/nixos_maison/services/firewall.nix:8-24`  
- `/tmp/workspace/0x766C70/nixos_maison/README.md:48`

### What is happening

The README says most media/admin services are exposed on **Tailscale only**, and `firewall.nix` also defines interface-specific rules for `tailscale0`.

But several services still use:

- `openFirewall = true`
- `openRPCPort = true`
- `rpc-bind-address = "0.0.0.0"`
- `settings.misc.host = "0.0.0.0"`

That combination can open ports beyond the Tailscale interface, depending on how the generated firewall rules land. The review should not pretend these services are neatly Tailscale-scoped when the modules themselves are asking NixOS to punch holes automatically.

### Likely affected services

- Transmission RPC
- SABnzbd
- Prowlarr
- Radarr
- Sonarr
- Seerr

### Required fix

1. Disable `openFirewall` / `openRPCPort` for services that are meant to stay private.
2. Keep exposure explicit in `networking.firewall`, ideally limited to `tailscale0`.
3. Where possible, bind services to localhost or a Tailscale address instead of `0.0.0.0`.

---

## Medium Priority Findings

### 3. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium  
**File:** `/tmp/workspace/0x766C70/nixos_maison/configuration.nix:123-126`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

### Why this matters

This is still the odd one out: not reproducible, not versioned, and not clearly protected through the same secret-management path as the rest of the system. Maybe it is handled carefully on the machine. Maybe. But “trust me, bro” is not a security control.

### Recommended fix

- If it is sensitive: store it through **agenix**.
- If it is not sensitive: import it from the repository with `builtins.readFile`.

---

### 4. Fail2ban assumptions no longer match the current Caddy config 🧱

**Severity:** Medium  
**Files:**  
- `/tmp/workspace/0x766C70/nixos_maison/services/fail2ban.nix:39-88`  
- `/tmp/workspace/0x766C70/nixos_maison/services/caddy.nix:7-16`

### What changed

The fail2ban config still references Caddy auth logs for:

- `access-dl.vlp.fdn.fr.log`
- `access-laptop.vlp.fdn.fr.log`

But the active Caddy config now only defines `nuage.vlp.fdn.fr`.

### Why this matters

This is not catastrophic, but it creates a false sense of coverage. The previous review praised Caddy basic-auth protections that do not exist in the current config. That’s the sort of sloppiness that gets people pwned while feeling smug about it.

### Recommended fix

- Remove stale jails if those vhosts are gone.
- Or reintroduce matching logging / auth rules if those protections are still intended.

---

## Security Strengths That Are Still Real

These parts are good and worth keeping:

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
   - firewall is explicitly enabled  
   - public TCP allow-list is relatively small

4. **Nextcloud placement**  
   - Nginx listens on `127.0.0.1:8080`  
   - Caddy fronts it instead of exposing the app stack directly

5. **Encrypted backup disk**  
   - dedicated LUKS service  
   - secret file mode set to `0400`  
   - `nofail` avoids boot deadlocks

---

## Priority Remediation Order

### Do now

1. Rotate all credentials currently committed in:
   - `services/transmission.nix`
   - `services/mqtt.nix`
2. Move those credentials to agenix-managed secrets.
3. Remove `openFirewall` / `openRPCPort` from services that should be private.

### Do next

4. Move `/root/fdn.conf` into agenix or the repository.
5. Reconcile fail2ban with the actual Caddy topology.

### Nice to have

6. Re-run a security review after the secret rotation and firewall cleanup so the document reflects reality instead of wishful thinking.

---

## Bottom Line

This repository is **not** in the “all critical issues resolved, production-ready excellence” state claimed by the previous review.

The good news: the problems are fixable, and the underlying structure is decent. The bad news: committed credentials and overexposed admin services are not “optional polish”. They are the kind of thing that turns a neat homelab into an incident report.

Fix those two areas first, and the rest becomes ordinary hardening work instead of damage control.

---

**Review Date:** 2026-06-04  
**Reviewer:** botbot  
**Config Baseline:** `flake.nix` tracks `nixos-26.05`  
**Status:** ⚠️ **Needs remediation before an A-grade security claim**

*“Right now this config is more Rogue One than Return of the Jedi: brave, competent, and one bad secret away from a bad ending.”*
