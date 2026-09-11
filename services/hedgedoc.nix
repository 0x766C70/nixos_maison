{ tailscaleIP, ... }:
{
  services.hedgedoc = {
    enable = true;
    settings = {
      domain = "pad.766c70.com";
      host = "0.0.0.0";
      port = 3000;
      protocolUseSSL = true;
      allowOrigin = [
        "127.0.0.1"
        "localhost"
        "pad.766c70.com"
        tailscaleIP
      ];
    };
  };
}
