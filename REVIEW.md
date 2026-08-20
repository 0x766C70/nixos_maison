# 🔒 NixOS Security Review

*Updated review - 2026-08-20 (rev 8)*

---

## 1. Global Grade + Executive Summary

**Grade: A-**

The remaining concerns are limited but still worth fixing: one medium warning and one minor warning remain open. The medium item is the only blocker preventing a clean **A**, while the minor item is mostly housekeeping.

---

## 2. Warning Points

### 1. OpenVPN configuration is still outside the declarative secret flow 📁

**Severity:** Medium — *sole blocker for grade A*  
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

### 2. Nextcloud-related packages still remain after service removal 🔍

**Severity:** Nice to have — *blocker for grade A+*  
**File:** `apps.nix:74-76`

```nix
exiftool    # Nextcloud Memories metadata extraction.
ffmpeg      # Media previews/transcoding helpers.
imagemagick # Nextcloud preview generation.
```

Some package comments still tie these entries to Nextcloud even though that service is no longer part of the configuration. At minimum, `exiftool` and `imagemagick` should be re-evaluated, and the `ffmpeg` comment should reflect its actual current purpose.

---

**Review Date:** 2026-08-20 (rev 8)  
**Reviewer:** botbot  
**Status:** A- — one medium warning and one minor warning remain
