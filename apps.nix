{ config
, pkgs
, ...
}:
{
  environment.systemPackages = with pkgs; [

    eza
    fzf
    git
    nnn
    ripgrep
    tig

    jq
    p7zip
    unzip
    xz
    yq-go
    zip
    zstd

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

    file
    gawk
    gnupg
    gnused
    gnutar
    glow
    pass
    tree
    which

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

    ethtool
    incus
    lm_sensors
    nfs-utils
    pciutils
    usbutils
    bluez
    bluez-tools

    exiftool
    ffmpeg
    imagemagick

    caddy
    mosquitto
    immich-cli
  ];
}
