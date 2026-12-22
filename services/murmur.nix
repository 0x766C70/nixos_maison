{ config
, inputs
, ...
}:
{
  services.murmur = {
    enable = true;
    # 1.5.939 from nixpkgs-unstable (26.05 pin ships 1.5.857); patch
    # release. State under /var/lib/murmur is backed up by backup_local.
    # Drop the override when 26.05 catches up.
    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.murmur;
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
