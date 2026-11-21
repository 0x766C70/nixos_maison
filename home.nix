{ self, config, pkgs, ... }:

{
  home.username = "vlp";
  home.homeDirectory = "/home/vlp";

  home.packages = with pkgs; [
    # home package list
    mistral-vibe
  ];

  home.file.gpgSshKeys = {
    target = ".gnupg/sshcontrol";
    text = ''
      5A3BF9A2FFE564CE02AE8DBB7721B2B766C4D83B 600
    '';
  };

  # Mistral-vibe agent profile for the automated pentest-report
  # workflow (see system/pentest.nix: pentest-analyze.service). The
  # file lives in the repo so the workflow stays reproducible with
  # the rest of the host - edit vibe/agents/pentest-pr.toml, never
  # ~/.vibe/agents (force makes a switch overwrite local edits).
  home.file.pentestPrAgent = {
    target = ".vibe/agents/pentest-pr.toml";
    source = ./vibe/agents/pentest-pr.toml;
    force = true;
  };

  programs.git = {
    enable = true;
    signing = {
      key = "11E97E99EFF47CD9EA7445D4AB8B02134A7467D2";
      signByDefault = true;
    };
    settings = {
      user = {
        name = "vlp";
        email = "vlp@fdn.fr";
      };
      core = {
        editor = "vim";
      };
    };
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      aws.disabled = true;
      gcloud.disabled = true;
      line_break.disabled = true;
    };
  };

  programs.alacritty = {
    enable = true;
    settings = {
      env.TERM = "xterm-256color";
      font = {
        size = 12;
        draw_bold_text_with_bright_colors = true;
      };
      scrolling.multiplier = 5;
      selection.save_to_clipboard = true;
    };
  };

  programs.bash = {
    enable = true;
    enableCompletion = true;
    bashrcExtra = ''
      export PATH="$PATH:$HOME/bin:$HOME/.local/bin:$HOME/go/bin"
      export SSH_AUTH_SOCK=$(gpgconf --list-dirs agent-ssh-socket)
      gpgconf --launch gpg-agent
    '';
    shellAliases = {
      fr = "sudo nixos-rebuild switch --flake /home/vlp/nixos_maison";
      frd = "sudo nixos-rebuild dry-activate --flake /home/vlp/nixos_maison";
      scan = "sudo scan";
    };
  };

  home.stateVersion = "24.11";
  programs.home-manager.enable = true;
}
