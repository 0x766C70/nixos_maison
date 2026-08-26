# 🔒 NixOS Security Review

*Updated review - 2026-08-26 (rev 9)*

---

## 1. Global Grade + Executive Summary

**Grade: A**

<<<<<<< HEAD
The remaining concerns are limited but still worth fixing: one medium warning preventing a clean **A**.
=======
Warning #2 (stale Nextcloud package comments) has been resolved: `exiftool`, `ffmpeg`, and `imagemagick` are now correctly attributed to Immich with per-package comments. The sole remaining concern is the medium-severity OpenVPN item, which is the only blocker for **A+**.
>>>>>>> 18e00fdb48322bfcfc729055eaca77fdebae4368

---

## 2. Warning Points

### 1. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — *sole blocker for grade A+*  
**File:** `configuration.nix:157-159`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

The OpenVPN configuration still depends on `/root/fdn.conf`, which sits outside the repository and outside the existing secret-management flow. That makes it less reproducible and easier to lose or misconfigure during rebuilds or migrations.

**Recommended action:**

- If the file contains secrets, move it to agenix and reference it through `age.secrets`.
- If it does not contain secrets, store it declaratively in the repository and load it from there.

---

<<<<<<< HEAD
**Review Date:** 2026-08-20 (rev 8)  
=======
## 3. Privacy and public-repository evaluation

| Item | Status | Notes |
|------|--------|-------|
| No secrets in plain text | ✅ | All sensitive values live in `secrets/*.age` (agenix-encrypted) |
| No identifying hostnames / IPs | ✅ | Internal hostnames (`maison`, `azul`, `pixel`, `laptop`) are generic |
| Username exposure (`vlp`) | ⚠️ | Appears in paths, aliases, and script comments — assess acceptable exposure before publishing |
| Bare email addresses | ⚠️ | SMTP creds are agenix-protected; confirm no bare address appears in `msmtp.nix` or `timers.nix` |
| Hardware UUIDs in `hardware-configuration.nix` | ⚠️ | Not a secret, but can fingerprint hardware; review before publishing |
| Third-party API tokens (Grafana Cloud, etc.) | ✅ | Fully covered by agenix |
| VPN topology leakage (`fdn.conf` path) | ⚠️ | Filename alone may reveal VPN provider; resolve the medium OpenVPN warning first |
| Public domains (`766c70.com`) intentionally disclosed | ℹ️ | Already visible in DNS — publishing them in the repo is deliberate, not a leak |
| Nextcloud fail2ban rules retained | ℹ️ | Future-proof housekeeping; no information leakage risk |

**Verdict:** *Conditionally safe to publish.* Resolve the four ⚠️ items — username exposure, bare-email risk, hardware-UUID comfort level, and the OpenVPN `fdn.conf` reference — before flipping the repository to public. Everything else is either encrypted or intentionally disclosed.

---

**Review Date:** 2026-08-26 (rev 9)  
>>>>>>> 18e00fdb48322bfcfc729055eaca77fdebae4368
**Reviewer:** botbot  
**Status:** A — one medium warning remains; four privacy items to resolve before going public
