{ config, pkgs, lib, inputs, ... }:

{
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
      ./system/nfs-mounts.nix
      ./system/luks-sdb1.nix
      ./system/fail2ban.nix
      # service apps configuration
      ./services/nextcloud.nix
      ./services/servarr.nix
      ./services/mqtt.nix
    ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking = {
    hostName = "maison";
    networkmanager.enable = true;
    defaultGateway = "192.168.1.1";
    nameservers = [ "1.1.1.1" ];
    interfaces = {
      eno1.ipv4.addresses = [{
        address = "192.168.1.42";
        prefixLength = 24;
      }];
    };
  };

  hardware.sane.enable = true;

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
      "nextcloud"
      "caddy"
      "video"
      "render" 
    ];
    packages = with pkgs; [ ];
    openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMlXpy4JAK6MQ6JOz/nGRblIYU6CO1PapIgL0SsFRk1C cardno:11_514_955" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPLkYoFiIkOdrM5xyeBPXTm7rctXY6OIfj72HV0M9B3v vlp@laptop" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZkKbJKyVDNdbwNiVC9mb87ACxWJrm5ZxLjysdiLVEo vlp@vlaptop" ];
    linger = true;
  };

  
  # Owner of the /mnt/media folder sync with NAS gid
  users.users."servarr" = {
    group = "users";
    isSystemUser = true;
    description = "media stack user";
  };
   
  users.groups.servarr = {
    gid = lib.mkForce 102;
  };

  users.users.jellyfin = {
    extraGroups = [ "video" "render" "servarr"];
  };

  # Group define here bc no nixos prolar option
  users.users.prowlar = {
    group = "users";
    isSystemUser = true;
    extraGroups = [ "servarr"];
  };

  users.users.seerr = {
  # Group define here bc no nixos prolar option
    group = "users";
    isSystemUser = true;
    extraGroups = [ "servarr"];
  };

  users.users.nextcloud.extraGroups = [ "video" ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Flakes setup
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  hardware.sane.extraBackends = [ pkgs.epkowa ];

  # Service configurations
  services.openssh = {
    enable = true;
    ports = [ 1337 ];
    settings = {
      PasswordAuthentication = false;
      AllowUsers = [ "vlp" ];
      UseDns = true;
      X11Forwarding = false;
      PermitRootLogin = "prohibit-password";
      # Required so azul can maintain a reverse SSH tunnel to expose its port 22
      # on maison's localhost:2222 for the remote backup job.
      # AllowTcpForwarding = "yes";
    };
  };

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  # Openvpn static conf
  services.openvpn.servers = {
    officeVPN = { config = '' config /root/fdn.conf ''; };
  };

  # Incus configuration
  virtualisation.incus.enable = true;

  # Containers configuration
  boot.enableContainers = true;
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
      libvdpau-va-gl     # VDPAU backend that delegates to VA-API
    ];
  };

  services.samba = {
    enable = true;
    securityType = "user";
    openFirewall = true;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "smbnix";
        "netbios name" = "smbnix";
        "security" = "user";
        "hosts allow" = "192.168.1. 127.0.0.1 localhost";
        "hosts deny" = "0.0.0.0/0";
        "guest account" = "nobody";
        "map to guest" = "bad user";
      };
      "public" = {
        "path" = "/mnt/media/library/audio/";
        "browseable" = "yes";
        "read only" = "yes";
        "guest ok" = "yes";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "username";
        "force group" = "groupname";
      };
    };
  };

  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };

  # Global
  system.stateVersion = "24.11";
}
