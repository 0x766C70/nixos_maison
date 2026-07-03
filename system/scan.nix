{ pkgs, ... }:
let
  scanScript = pkgs.writeScriptBin "scan" (builtins.readFile ../scripts/scan.sh);
in
{
  environment.systemPackages = [ scanScript ];

  # Allow vlp to run the scan command as root without a password prompt
  security.sudo.extraRules = [
    {
      users = [ "vlp" ];
      commands = [
        {
          command = "${scanScript}/bin/scan";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];
}
