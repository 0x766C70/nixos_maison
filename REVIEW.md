# 🔒 NixOS Security Review

*Updated review - 2026-08-20 (rev 8)*

---

## 1. Global Grade + Executive Summary

**Grade: A-**

The remaining concerns are limited but still worth fixing: one medium warning preventing a clean **A**.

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

**Review Date:** 2026-08-20 (rev 8)  
**Reviewer:** botbot  
**Status:** A- — one medium warning and one minor warning remain
