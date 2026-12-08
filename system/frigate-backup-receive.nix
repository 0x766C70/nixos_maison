# Receiving end of the off-site Frigate backup pushed by azul (see
# nixos_azul system/frigate-backup.nix and config-maison-frigate.md there):
# azul rsyncs over SSH (port 1337, via Tailscale) as vlp to
#   /mnt/cctv/clips/      every 5 min
#   /mnt/cctv/recordings/ every 30 min
# The dedicated frigate-backup@azul key is restricted (command=) to
# push-only rsync under /mnt/cctv (see wrapper below): even if azul were
# compromised, this key can only push files under /mnt/cctv, nothing else.
# Retention on maison, independent of frigate's local 3-day retention on
# azul: clips (events) 30d, recordings (continuous segments) 7d - events
# must survive a total loss of azul.
{ pkgs, ... }:
let
  root = "/mnt/cctv";
  pubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB4HpPu/Geae/PmiHnyA7xzc0K3dBNDjGt/OpM68WMxS frigate-backup@azul";
  # Push-only rsync (annexe A of nixos_azul config-maison-frigate.md):
  # in a push (rsync src/ vlp@maison:/mnt/cctv/...), rsync 3.x sends the
  # server "rsync --server <opts> . <dest>" WITHOUT --sender. --sender only
  # appears in a pull (exfiltration) and is refused. Dest = last word of
  # SSH_ORIGINAL_COMMAND, must be under root.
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

  # Merged with the other keys by nix - never remove the existing entries.
  users.users.vlp.openssh.authorizedKeys.keys = [
    "command=\"${wrapper}/bin/frigate-backup-wrapper\",no-pty,no-agent-forwarding,no-X11-forwarding,no-port-forwarding ${pubKey}"
  ];

  # Mountpoint + subdirs. The NFS export itself lives in
  # system/nfs-mounts.nix; this module owns the local dir layout.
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
      # Skip when the CCTV mount is not there (automount: the 15s
      # mount-timeout in nfs-mounts.nix bounds the NAS-down case).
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
