{ config
, inputs
, ...
}:
{
  services.murmur = {
    enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.murmur;
    password = "$MURMURD_PASSWORD";
    environmentFile = config.age.secrets.murmur.path;
    welcometext = "Bienvenido !";
    users = 16;
    extraConfig = "registerName=Home\nlistenersperchannel=0";
  };
}
