{ pkgs, ... }:
let
  scanScript = pkgs.writeScriptBin "scan" (builtins.readFile ../scripts/scan.sh);
in
{
  environment.systemPackages = [ scanScript ];

  security.sudo.extraRules = [
    {
      users = [ "vlp" ];
      runAs = "root";
      commands = [
        {
          command = "${scanScript}/bin/scan";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];
}
