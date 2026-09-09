{ ... }:
{
  services.murmur = {
    enable = true;
    password = "mellon";
    welcometext = "Bienvenido !";
    users = 16;
    extraConfig = "registerName=Home\nlistenersperchannel=0";
  };
}
