# 🔒 NixOS Security Review

*Updated review - 2026-10-05 (rev 10)*

---

## 1. Global Grade + Executive Summary

**Grade: B**

The current configuration has multiple outstanding concerns: a guest-accessible Samba share, a weak Murmur server password stored in plaintext, and an OpenVPN configuration kept outside the declarative secret flow. The repository also contains identifying and infrastructure details to consider before public distribution.

---

## 2. Warning Points

### 1. Samba share permits unauthenticated access 📂

**Severity:** Medium  
**File:** `system/samba.nix:16-32`, `system/firewall.nix:20-24,26-42,59-64`

```nix
"hosts allow" = "192.168.1. 192.168.2. 100.64.0. 127.0.0.1 localhost";
"hosts deny" = "0.0.0.0/0";
...
"Share" = {
  "path" = "/mnt/share";
  "read only" = "no";
  "guest ok" = "yes";
};
```

The `Share` export permits guest connections without SMB credentials and is configured as writable. Port 445 is allowed on the LAN and Tailscale interfaces, so devices on those networks can access the share without a per-user authentication check. Underlying filesystem permissions may limit writes, but the SMB share itself does not require authentication.

**Recommended action:**

- Require authenticated SMB accounts for the share, or make guest access explicitly read-only if that is the intended use.

### 2. Murmur uses a weak password stored in plaintext 🔑

**Severity:** Medium  
**File:** `services/murmur.nix:3-8`, `system/firewall.nix:8-18,26-46`

```nix
services.murmur = {
  enable = true;
  password = "mellon";
};
```

The server password is weak and committed in plaintext. Murmur is reachable on both the OpenVPN and Tailscale interfaces, so anyone with access to either network can use the disclosed password to join.

**Recommended action:**

- Replace it with a strong, unique password and load it from an agenix-managed secret.

### 3. OpenVPN configuration is outside the declarative secret flow 📁

**Severity:** Medium  
**File:** `configuration.nix:167-170`

```nix
services.openvpn.servers = {
  officeVPN = { config = '' config /root/fdn.conf ''; };
};
```

The OpenVPN configuration depends on `/root/fdn.conf`, which is outside the repository and the existing secret-management flow. Its contents and availability are not reproducible from this configuration.

**Recommended action:**

- If the file contains secrets, manage it with agenix and reference it through `age.secrets`.
- Otherwise, declare the configuration in the repository and load it from there.

---

## 3. Privacy and public-repository evaluation

| Item | Status | Notes |
|------|--------|-------|
| Murmur password in plaintext | ⚠️ | The weak server password is committed in `services/murmur.nix` |
| User identity and email | ⚠️ | Username `vlp`, `vlp@fdn.fr`, and identifying SSH key comments appear in the configuration |
| Home location | ⚠️ | Home Assistant configuration includes latitude/longitude and identifies Paris |
| Hardware identifiers | ⚠️ | Stable disk and EFI UUIDs in `hardware-configuration.nix` can fingerprint the host |
| Internal network topology | ⚠️ | LAN, NAS, Tailscale addresses, and the OpenVPN configuration filename are disclosed |
| Public domains and contact addresses | ⚠️ | Domains and monitoring/contact email addresses link the configuration to its operator |

**Verdict:** *Review the identity, location, hardware, and network details before treating the repository as safe for public distribution. The plaintext Murmur password and unauthenticated Samba access are active security concerns.*

---

**Review Date:** 2026-10-05 (rev 10)  
**Reviewer:** botbot  
**Status:** B — three active security concerns; privacy disclosures to assess before public distribution
