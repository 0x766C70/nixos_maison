{ pkgs, ... }:
let
  scanScript = pkgs.writeScriptBin "scan" (builtins.readFile ../scripts/scan.sh);
in
{
  environment.systemPackages = [ scanScript ];

  # Allow vlp to run the scan command as root without a password prompt.
  # The rule is pinned to the immutable store path of the wrapper, so
  # editing scripts/scan.sh alone does not change what this rule allows:
  # only a nixos-rebuild can produce a new command path, and runAs spells
  # out that root is the only target user.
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
