{ pkgs
, lib
, inputs
, ...
}:
let
  settings = {
    ip = "127.0.0.1";
    port = 3000;
    trustProxy = true;
    dbType = "sqlite";
    dbSettings = {
      filename = "__STATE_DIRECTORY__/db.sqlite";
    };
  };
  prepareSettingsScript = pkgs.writeText "prepare-etherpad-settings.py" ''
    import json
    import os
    import secrets
    import sys
    from pathlib import Path

    state_dir = sys.argv[1]
    settings = json.loads(os.environ["ETHERPAD_SETTINGS_JSON"])
    settings["dbSettings"]["filename"] = settings["dbSettings"]["filename"].replace("__STATE_DIRECTORY__", state_dir)

    settings_path = Path(state_dir, "nixos-settings.json")
    session_key = None
    if settings_path.exists():
      try:
        session_key = json.loads(settings_path.read_text(encoding="utf-8")).get("sessionKey")
      except Exception:
        session_key = None

    settings["sessionKey"] = session_key or secrets.token_hex(32)
    settings_path.write_text(json.dumps(settings), encoding="utf-8")
    settings_path.chmod(0o600)
  '';
in
{
  users.groups.etherpad-lite = { };
  users.users.etherpad-lite = {
    isSystemUser = true;
    group = "etherpad-lite";
    home = "/var/lib/etherpad-lite";
  };

  systemd.services.etherpad-lite = {
    description = "Etherpad Lite collaborative editor";
    documentation = [ "https://github.com/ether/etherpad-lite" ];
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    preStart = ''
      export ETHERPAD_SETTINGS_JSON=${lib.escapeShellArg (builtins.toJSON settings)}
      ${pkgs.python3}/bin/python3 ${prepareSettingsScript} "/var/lib/etherpad-lite"
    '';
    script = ''
      cd "/var/lib/etherpad-lite"
      # 3.3.25 from the dedicated nixpkgs-etherpad input pinned in
      # flake.nix (26.05 ships 2.7.2, nixos-unstable 3.3.20). Major
      # release: settings.json keys used here (ip/port/trustProxy/
      # dbType/sessionKey) are unchanged per upstream v3.0 notes, and
      # the sqlite DB under /var/lib/etherpad-lite is backed up by
      # backup_local. Drop the override when an input catches up.
      exec ${inputs.nixpkgs-etherpad.legacyPackages.x86_64-linux.etherpad-lite}/bin/etherpad-lite --settings "/var/lib/etherpad-lite/nixos-settings.json"
    '';

    serviceConfig = {
      Type = "simple";
      User = "etherpad-lite";
      Group = "etherpad-lite";
      StateDirectory = "etherpad-lite";
      StateDirectoryMode = "0700";
      Environment = "NODE_ENV=production";
      Restart = "on-failure";
      RestartSec = "5s";

      # Sandbox, modelled on the cryptpad NixOS module (an equivalent
      # Node.js collaborative editor). Protector set intentionally omits
      # MemoryDenyWriteExecute and SystemCallFilter: Node's JIT and
      # syscall profile need careful tuning for those (cryptpad needs
      # extra @pkey etc.), not worth the breakage risk untested.
      CapabilityBoundingSet = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateTmp = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      ProtectSystem = "strict";
      RemoveIPC = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SocketBindAllow = [ "tcp:3000" ];
      SocketBindDeny = "any";
      SystemCallArchitectures = "native";
      UMask = "0077";
    };
  };
}
