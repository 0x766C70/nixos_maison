{ ... }:
{
  services.hedgedoc = {
    enable = true;
    settings = {
      domain = "pad.766c70.com";
      host = "127.0.0.1";
      port = 3000;
      protocolUseSSL = true;
      allowOrigin = [ "https://pad.766c70.com" ];
    };
  };
}
