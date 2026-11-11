{ config
, pkgs
, ...
}:
{
  # Interactive admin tooling for root and vlp. Service dependencies
  # do not belong here: each service module pulls what it needs itself
  # (sane/epkowa for the scanner, caddy, cryptsetup, ...). Anything
  # added to this list should be a tool you actually type by hand.
  environment.systemPackages = with pkgs; [

    # Core CLI tools kept for interactive admin work.
    eza
    fzf
    git
    nnn
    ripgrep
    tig

    # Archives and structured data helpers.
    jq
    p7zip
    unzip
    xz
    yq-go
    zip
    zstd

    # Network and remote access tools.
    aria2
    curl
    dnsutils
    ipcalc
    iperf3
    lynx
    mtr
    nmap
    openvpn
    socat
    wget

    # Shell helpers and secrets tooling.
    file
    gawk
    gnupg
    gnused
    gnutar
    glow
    pass
    tree
    which

    # Monitoring and debugging tools.
    btop
    iftop
    iotop
    lsof
    ltrace
    ncdu
    speedtest-go
    strace
    sysstat
    dmidecode

    # Hardware, storage, and virtualization admin tools.
    ethtool
    incus
    lm_sensors
    nfs-utils
    pciutils
    usbutils
    bluez
    bluez-tools

    # Runtime helpers used by Immich (metadata extraction, transcoding, preview generation).
    exiftool # EXIF metadata extraction for photo indexing.
    ffmpeg # Video transcoding and thumbnail generation.
    imagemagick # Image processing and preview generation.

    # Service administration CLIs.
    caddy
    mosquitto
    immich-cli
  ];
}
