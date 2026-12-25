{ config, inputs, ... }:
{
  services.vaultwarden = {
    enable = true;

    package = inputs.nixpkgs-unstable.legacyPackages.x86_64-linux.vaultwarden;

    config = {
      domain = "https://pass.766c70.com";

      rocketAddress = "0.0.0.0";
      rocketPort = 8222;

      signupsAllowed = false;
    };

    backupDir = "/var/backups/vaultwarden";

    environmentFile = config.age.secrets.vaultwarden.path;
  };
}
