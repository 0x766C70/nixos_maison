{ config
, pkgs
, ...
}:
{
  # Package definition
  environment.systemPackages = with pkgs; [

    # Core CLI tools kept for interactive admin work.
    eza
    fzf
    git
    neovim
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
    ldns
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

    # Hardware, storage, and virtualization admin tools.
    epsonscan2
    ethtool
    incus
    lm_sensors
    nfs-utils
    pciutils
    usbutils

    # Runtime helpers used by configured services.
    exiftool     # Nextcloud Memories metadata extraction.
    ffmpeg       # Media previews/transcoding helpers.
    imagemagick  # Nextcloud preview generation.

    # Local development runtime.
    go

    # Service administration CLIs.
    caddy
    mosquitto
  ];
}
