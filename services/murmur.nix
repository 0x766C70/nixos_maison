{ config
, ...
}:
{
  services.murmur = {
    enable = true;
    # Placeholder substituted at service start (envsubst over the generated
    # ini) from the agenix-provided environment file, so the password never
    # lands in the world-readable Nix store. It used to be baked in plaintext
    # into the generated murmurd.ini.
    password = "$MURMURD_PASSWORD";
    environmentFile = config.age.secrets.murmur.path;
    welcometext = "Bienvenido !";
    users = 16;
    extraConfig = "registerName=Home\nlistenersperchannel=0";
  };
}
