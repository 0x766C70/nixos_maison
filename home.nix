{ self, config, pkgs, ... }:

{
  home.username = "vlp";
  home.homeDirectory = "/home/vlp";

  home.packages = with pkgs; [
    mistral-vibe
  ];
