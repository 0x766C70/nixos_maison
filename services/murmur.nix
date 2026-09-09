{ ... }:
{
  services.murmur = {
    enable = true;
    password = "REDACTED";
    welcometext = "Bienvenido !";
    users = 16;
    extraConfig = "registerName=Home\nlistenersperchannel=0";
  };
}
