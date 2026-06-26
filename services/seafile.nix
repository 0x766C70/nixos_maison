{ config
, pkgs
, ...
}:
{
  services.seafile = {
    enable = true;

    adminEmail = "thomas@criscione.fr";
    initialAdminPassword = "REDACTED";

    ccnetSettings.General.SERVICE_URL = "https://files.vlp.fdn.fr";

    seahubAddress = "localhost:8083";

    seafileSettings = {
      fileserver = {
        host = "unix:/run/seafile/server.sock";
      };
    };
  };

}
