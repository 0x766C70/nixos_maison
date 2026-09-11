{ ... }:
{
  services.hedgedoc = {
    enable = true;
    settings = {
      host = "127.0.0.1";
      port = 3000;
      allowOrigin = [ "https://pad.766c70.com" ];
    };
  };
}
