{ config, pkgs, lib, inputs, ... }:

let
  tailscaleIP = "100.64.0.14";
in
{
  _module.args.tailscaleIP = tailscaleIP;

  imports =
    [
      # basic configuration
      ./hardware-configuration.nix
      ./apps.nix
      ./secrets/agenix.nix
      # system apps configuration
      ./system/firewall.nix
      ./system/vim.nix
      ./system/msmtp.nix
      ./system/caddy.nix
      ./system/prom.nix
      ./system/timers.nix
      ./system/log-report.nix
      ./system/nfs-mounts.nix
      ./system/frigate-backup-receive.nix
      ./system/luks-sdb1.nix
      ./system/fail2ban.nix
      ./system/samba.nix
      ./system/scan.nix
      ./system/pentest.nix
      # service apps configuration
      ./services/ha.nix
      ./services/syncthing.nix
      ./services/servarr.nix
      ./services/cleanuparr.nix
      ./services/recyclarr.nix
      ./services/maintainerr.nix
      ./services/mqtt.nix
      ./services/radicale.nix
      ./services/immich.nix
      ./services/ntfy.nix
      ./services/miniflux.nix
      ./services/filebrowser.nix
      ./services/etherpad-lite.nix
      ./services/murmur.nix
      ./services/botbot.nix
      ./services/vaultwarden.nix
    ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.editor = false;
  # Forwarding moved here from hardware-configuration.nix (a generated
  # file that nixos-generate-config may overwrite at any time): the
  # Incus bridge NAT depends on it (networking.nat is off; incus
  # manages its own iptables-nft rules) and dropping it silently would
  # break container connectivity.
  boot.kernel.sysctl = {
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.conf.all.forwarding" = true;
    "net.ipv6.conf.all.forwarding" = true;
  };
  networking = {
    hostName = "maison";
    networkmanager.enable = true;
    # The wired uplink is configured by the scripted static block below
    # (network-addresses-eno1.service), NOT by NetworkManager: declare
    # it unmanaged so no stray profile (like the dormant DHCP "Wired
    # connection 1") can ever stack a second address on it. NM stays in
    # charge of the wifi interface only.
    networkmanager.unmanaged = [ "eno1" ];
    defaultGateway = "192.168.1.1";
    # DNS: everything goes to the FDN resolvers, encrypted with
    # DNS-over-TLS (https://www.fdn.fr/actions/dns/). The "ip#name"
    # form is what makes the certificate validatable: resolved checks
    # the TLS certificate against that name (ns0 = 80.67.169.12 /
    # 2001:910:800::12, ns1 = 80.67.169.40 / 2001:910:800::40 - both
    # reached, certificate-verified and query-tested from this host).
    # This list feeds services.resolved (below) through its DNS
    # default; the old bare "1.1.1.1" entry silently bypassed DoT.
    nameservers = [
      "80.67.169.12#ns0.fdn.fr"
      "80.67.169.40#ns1.fdn.fr"
      "2001:910:800::12#ns0.fdn.fr"
      "2001:910:800::40#ns1.fdn.fr"
    ];
    interfaces = {
      eno1.ipv4.addresses = [{
        address = "192.168.1.42";
        prefixLength = 24;
      }];
    };
  };

  services.resolved = {
    enable = true;
    settings.Resolve = {
      # "opportunistic" rather than "strict": if DoT ever fails - FDN
      # outage on 853 from a freshly rebuilt machine, captive network,
      # anything - resolution degrades to plain DNS to the SAME FDN
      # servers instead of hard-failing. That is the from-scratch
      # guarantee: a redeployed host can always resolve github.com and
      # cache.nixos.org to fix itself. Flip to "strict" if you prefer
      # fail-closed over availability.
      DNSOverTLS = "opportunistic";
      # Explicit last-resort fallback to Cloudflare. The FDN resolvers
      # only answer from FDN IPs, and this host reaches them through
      # the FDN VPN - which is NOT up during the first minutes of a
      # fresh reinstall, precisely when DNS is first needed. On such
      # a machine the chain degrades: DoT to FDN fails, plain 53 to
      # FDN fails, and this fallback (reachable from any network,
      # DoT-capable since it carries a #name) keeps resolution alive
      # until the tunnel is up. Deliberately replacing the compiled-in
      # systemd fallback with these same explicit servers.
      FallbackDNS = [
        "1.1.1.1#cloudflare-dns.com"
        "1.0.0.1#cloudflare-dns.com"
      ];
    };
  };

  hardware.sane.enable = true;

  hardware.bluetooth.enable = true;

  # Local settings.
  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };
  services.xserver.xkb = {
    layout = "us";
    variant = "intl";
  };
  console.keyMap = "us-acentos";

  # User definition vlp
  users.users.vlp = {
    isNormalUser = true;
    description = "vlp";
    extraGroups = [
      "networkmanager"
      "wheel"
      "incus-admin"
      "mlc"
      "scanner"
      "transmission"
      "syncthing"
      "caddy"
      "video"
      "render"
      "immich"
    ];
    packages = with pkgs; [ ];
    # vlp@vlaptop-mldsa44: hybrid post-quantum user key (ML-DSA-44 + Ed25519).
    # Accepted only by sshd >= 10.6 (services.openssh.package below); older sshd
    # rejects it with 'unsupported public key algorithm' and falls back to ED25519.
    openssh.authorizedKeys.keys = [ "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA1FiUDT1Hooydi7nGYSwSNGfB0/7kL6aM0kymXdgZNb1WePKC0E9o4d3m3UCHJBNVmmoZ8BYnHgtg0JQ2YMsuq7leR299uOhdEJIkbNHvpSelplMbauFp0f6Hv9COXNS4G/WFjXbOlpRW43kapw+fUVGjVJPEzZyFasw2DUZIJCwzItHn3X3Gvu1HP7BycDTsT30rSWd1ZgskWLP0g0r8wIpkqGm+CwGHNEqkwR0UkGrrsZOwp5QkGlDIY0Sx2M2ayV65tcfoF9pZu3pI/t88J0lHjLiEE5nhWAOYaEEWISo6n75HNLNM4zXzYeR1iOK/lso3SrtEn3Brkr6XTADVtjMri6ewVaANQL4z5k4W+usatmr8FjEAIgOr+UA+U1LDMdUW8IUaTq9O/WEM6rlSIGc8+DjxP6kjegubLhfwB0G9stE0I724/hHrlJtWNnTCzzboWwfr/Y5f+D4qf7zOMWsLBE7IlYh9rVINi0XJT1qNY/1IHwBOrD9Q5160H5DgnV+spZ1gqNPq1J90fWQhD4eNQ/7GD/h3GD/tzyIOZD4yzGNIj4GCN36v/8YUiQByT2OqcSNhlBOU2b1g/EJmU/QfGfHZA+8A+r7uXRCYP7jKYHD25nC7z2HvgTJdYyn8fNVNslhe13u5PxwfFbaqNsRJiJd3eJmDFRzrr7IY5lvbv8rpipUEB1rj/TEeAmPLp/eMeHawulSKpUBO9955PHkOJsi8PJPNrEmM24wVpk/9xvBy1+sz/dnonvyDE4md3wdEIr+koZt7e7qEjMQzGpcwWTYpUtUmmhpDoXYFrgB7XdJRNGb5diLZAMjDuLy9Zb+fqIEjg6Bz51hj0hvWctCBQUqSrr1vW2Lt7kr1mTzpHsLJBdm9ymyEBvhEts5cUQUUug3oBbPsg16YMWTOYnPvLYpe/3lumXFCAXo5S7aaiXnBB9X5q08l1aGhFKru+L4r+1OaOSI4apwDKibV/RXWdj5XicBUC1pgiAqkqVdnDMJ1j40X6+RTkly6xRrCqi00Sgyr5T0KfaFpzT034s/qGi/DX+FIKHzbD5AcJjOiWM0/65Ce/XEcAWMJrq0IeIffVCU1lyx09DccmnawNIp4SEfiskjNOUzW6hrN5yQjJrntiBIwzhda2fwZiytUJLzgIDb7xc1R4tgYKCgK8xjp3pQgubsxhcSa5hkTfmQhxmSZT8LO7TY1o50fz8n+F1rT0QHWgO68wMGVjSnC8kO+Yd64OrGXdcnSNP8y5hSLVeiOjMR1TpYV/t1Bym11NCE4I4yezts1IHsqjyq8dssjbsE4Lrx1108ITH9s/LavDWMO4ak9TvyGGyesEU5QSj6xOnee63YvKrZq7kGLseJNMGX07nhPm1S6p21gu5aoK3sJPDV4VbfztNUCWzOEDvHodZ27N8mtFoGsyiXlgbVmQD5u2jagxt1Wvu4n+ESLdk6RImE8m9yUbQK9O4PpDW5UOQbrndwO0lag88VmsomyXYeP/FepAegTjINMxBwqMo+lSmoLxkk6gWRutLy7D0fLn5t2OevpCsxuUaCuiUM5xEuGnOA+XvOLDS2hQX+yrQtsXJB0CORTak61o52zrRdRgsRruuYpECCwWiN+X/ZSzUd9qJvMDJ2gSus9ywH1zhtTNs8XPz5PEfs/UfZ6kYEmn/rx2bt7akswgddMRp76rDWtB7tKoA0PAm5zUXJjUcpqhGKVrPiDAEIJpQLb8G9ygM9zEQ/c36B7u0Slqv9EQ0O5mf3BR6wEFBvSnnDl02v3FBTeQBNcTf+WVqL4 vlp@vlaptop-mldsa44" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMlXpy4JAK6MQ6JOz/nGRblIYU6CO1PapIgL0SsFRk1C cardno:11_514_955" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPLkYoFiIkOdrM5xyeBPXTm7rctXY6OIfj72HV0M9B3v vlp@laptop" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZkKbJKyVDNdbwNiVC9mb87ACxWJrm5ZxLjysdiLVEo vlp@vlaptop" ];
    linger = true;
  };

  # configuration.nix
  nix.settings.allowed-users = [ "root" "@wheel" ];

  users.users.immich.extraGroups = [ "video" "render" ];

  # Legacy bulk account from the pre-per-service-user era: no process
  # runs as this user anymore (each stack member has its own user below
  # and the servarr GROUP is what services use as primary group). Keep
  # it declared so uid 985 stays pinned and cannot be silently reused
  # by a future nixpkgs reservation.
  users.users."servarr" = {
    group = "users";
    isSystemUser = true;
    description = "media stack user";
  };

  users.groups.servarr = {
    gid = lib.mkForce 102;
  };

  users.users.jellyfin = {
    extraGroups = [ "video" "render" "servarr" ];
  };

  users.users.seerr = {
    # Group define here bc no nixos prolar option
    group = "users";
    isSystemUser = true;
    extraGroups = [ "servarr" ];
  };

  users.users.cleanuparr = {
    # Hand-rolled unit in services/cleanuparr.nix (no nixpkgs module).
    # Primary group servarr (gid 102) like the other *arr members, so
    # /mnt/media access comes from the group itself.
    isSystemUser = true;
    group = "servarr";
    description = "Cleanuparr download cleanup";
  };

  users.users.filebrowser = {
    extraGroups = [ "servarr" ];
  };

  users.groups.recyclarr = { };

  users.users.recyclarr = {
    # Hand-rolled unit in services/recyclarr.nix. Talks to the *arrs over
    # localhost HTTP only: no media access, so no servarr group needed.
    isSystemUser = true;
    group = "recyclarr";
    description = "Recyclarr *arr config sync";
  };

  users.groups.maintainerr = { };

  users.users.maintainerr = {
    # Hand-rolled unit in services/maintainerr.nix. Deletes media through
    # the *arr HTTP APIs only (files go to Radarr's recycle bin), so no
    # /mnt/media access and no servarr group needed.
    isSystemUser = true;
    group = "maintainerr";
    description = "Maintainerr media library maintenance";
  };

  # Fixed uid/gid for services whose identity must survive a reinstall:
  # the NAS (192.168.1.10) checks uid/gid numbers in sec=sys NFSv3, and
  # per-uid ACLs on the media tree reference them (see
  # services/filebrowser.nix). These are dynamically allocated by default
  # and would differ on a fresh machine, silently breaking NAS access
  # and ownership of migrated /var/lib state. Values are the ones this
  # deployment already uses; radarr/sonarr/lidarr/transmission already
  # have reserved upstream ids (275/274/306/70) and need no pin.
  users.users.jellyfin.uid = 990;
  users.groups.jellyfin.gid = 984;
  users.users.immich.uid = 983;
  users.groups.immich.gid = 979;
  users.users.filebrowser.uid = 978;
  users.groups.filebrowser.gid = 976;
  users.users.sabnzbd.uid = 987;
  users.users.cross-seed.uid = 988;
  users.users.seerr.uid = 982;
  users.users.servarr.uid = 985;
  users.users.cleanuparr.uid = 986;
  # 989 was already taken by wpa_supplicant on the running host (the
  # collision only surfaced at runtime: the state dir showed up owned by
  # wpa_supplicant) - 991 is free for both uid and gid.
  users.users.recyclarr.uid = 991;
  users.groups.recyclarr.gid = 991;
  users.users.maintainerr.uid = 1001;
  users.groups.maintainerr.gid = 1001;
  # Local state only (calendars/contacts in /var/lib/radicale), pinned so
  # restored backups keep coherent ownership.
  users.users.radicale.uid = 981;
  users.groups.radicale.gid = 980;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Flakes setup
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # Hardlink-identical store paths as they are added: pure disk space
  # win on a long-lived machine, no effect on correctness.
  nix.settings.auto-optimise-store = true;

  hardware.sane.extraBackends = [ pkgs.epkowa ];

  # Service configurations
  services.openssh = {
    enable = true;
    ports = [ 1337 ];
    # The locked 26.05 pin ships openssh 10.3p1; pull sshd from
    # nixpkgs-unstable (10.6p2) instead - same narrow-input pattern as
    # vaultwarden/maintainerr (see flake.nix), never the whole system.
    package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.openssh;
    settings = {
      PasswordAuthentication = false;
      AllowUsers = [ "vlp" ];
      X11Forwarding = false;
      PermitRootLogin = "no";
      # Default AllowTcpForwarding=yes is what azul's reverse tunnel (and
      # any ad-hoc -L/-R port forward) relies on; keep it spelled out so
      # it does not drift with a future default change. The remote backup
      # itself goes azul directly over tailscale (remote_backup_data).
      AllowTcpForwarding = "yes";
      KbdInteractiveAuthentication = false;
    };
  };

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  # Openvpn static conf: the full FDN client configuration (certificates
  # and credentials included) lives in the agenix secret fdn_vpn - the
  # old plaintext /root/fdn.conf was invisible to the flake and would
  # be missing on a fresh machine.
  services.openvpn.servers = {
    officeVPN.config = "config ${config.age.secrets.fdn_vpn.path}";
  };

  # Incus configuration
  virtualisation.incus.enable = true;
  virtualisation.containers.enable = true;

  # gpg
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  # Intel Iris Plus 655 (CoffeeLake, Gen 9.5) — use iHD driver (intel-media-driver).
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver # iHD — VA-API / QSV for CoffeeLake+
      libva-vdpau-driver # VDPAU-over-VA-API bridge (covers VDPAU consumers)
      libvdpau-va-gl # VDPAU backend that delegates to VA-API
    ];
  };

  # Global
  system.stateVersion = "24.11";
}
