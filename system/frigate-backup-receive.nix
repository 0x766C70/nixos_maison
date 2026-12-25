{ pkgs, ... }:
let
  root = "/mnt/cctv";
  pubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB4HpPu/Geae/PmiHnyA7xzc0K3dBNDjGt/OpM68WMxS frigate-backup@azul";
  wrapper = pkgs.writeShellScriptBin "frigate-backup-wrapper" ''
    case "$SSH_ORIGINAL_COMMAND" in
      "rsync --server --sender "*)
        echo "frigate-backup-wrapper: pull (--sender) not allowed" >&2; exit 1 ;;
      "rsync --server "*)
        dest="''${SSH_ORIGINAL_COMMAND##* }"
        case "$dest" in
          ${root}/*) exec $SSH_ORIGINAL_COMMAND ;;
          *) echo "frigate-backup-wrapper: refused destination '$dest'" >&2; exit 1 ;;
        esac
        ;;
      *) echo "frigate-backup-wrapper: only rsync push to ${root} is allowed" >&2; exit 1 ;;
    esac
  '';
in
{
  environment.systemPackages = [ wrapper ];

  users.users.vlp.openssh.authorizedKeys.keys = [
    "command=\"${wrapper}/bin/frigate-backup-wrapper\",no-pty,no-agent-forwarding,no-X11-forwarding,no-port-forwarding ${pubKey}"
  ];

  systemd.tmpfiles.rules = [
    "d ${root} 0750 vlp vlp - -"
    "d ${root}/clips 0750 vlp vlp - -"
    "d ${root}/recordings 0750 vlp vlp - -"
  ];

  systemd.services.frigate-backup-cleanup = {
    description = "Retention cleanup of frigate backups received from azul";
    path = [ pkgs.findutils ];
    script = ''
      find ${root}/clips -type f -mtime +30 -delete
      find ${root}/recordings -type f -mtime +7 -delete
    '';
    serviceConfig = {
      Type = "oneshot";
      ConditionPathIsMountPoint = root;
    };
  };
  systemd.timers.frigate-backup-cleanup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };
}
