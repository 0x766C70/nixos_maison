{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    # Second nixpkgs, only used to pull packages newer than the 26.05
    # stable pin (vaultwarden, the *arr stack, immich, transmission,
    # recyclarr - see services/*.nix): Bitwarden mobile/desktop clients
    # 2026.x need server responses that vaultwarden only learned in
    # 1.37.0 (dani-garcia/vaultwarden#7361), and 26.05 ships 1.36.0.
    # Keep this input as narrow as possible: never switch the whole
    # system to it.
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    # Third nixpkgs pinned to one master commit, used ONLY for
    # maintainerr 3.34.0: nixos-unstable still ships 3.32.0, and 3.34.0
    # restores the Radarr "unmonitor and delete" action needed with
    # Radarr 7 (see services/maintainerr.nix). Same rule: never use it
    # for anything else.
    nixpkgs-maintainerr.url = "github:NixOS/nixpkgs/bd5822a63326e1cdd226cca7836fec2627d1372e";
    # Fourth nixpkgs pinned to one master commit, used ONLY for immich
    # 4.0.1 (see services/immich.nix): the Android app auto-updated to
    # 4.0.1 on 2026-12-21 and its timeline API no longer matches the
    # 3.4.2 server (nixos-unstable still ships 3.4.2), so mobile photos
    # don't render while the web UI (served by the server itself) works.
    # Same rule: never use it for anything else.
    nixpkgs-immich.url = "github:NixOS/nixpkgs/586c689e275448a0fe49299a480a32900f77a0a1";
    # Fifth nixpkgs pinned to one master commit, used ONLY for
    # etherpad-lite 3.3.25 (see services/etherpad-lite.nix): 26.05 and
    # nixos-unstable ship 2.7.2 / 3.3.20. Same rule: never use it for
    # anything else.
    nixpkgs-etherpad.url = "github:NixOS/nixpkgs/586c689e275448a0fe49299a480a32900f77a0a1";
    # Sixth nixpkgs pinned to one master commit, used ONLY for
    # home-assistant 2026.12.3 + the matching frigate custom component
    # (see services/ha.nix): 26.05 ships 2026.5.4, nixos-unstable 2026.11.2.
    # Same rule: never use it for anything else.
    nixpkgs-ha.url = "github:NixOS/nixpkgs/586c689e275448a0fe49299a480a32900f77a0a1";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix.url = "github:ryantm/agenix";
    mistral-vibe = {
      url = "github:mistralai/mistral-vibe";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    edp = {
      url = "github:Magic-Fish-Labs/Ecole-Directe-Plus";
      flake = false;
    };
    botbotNews = {
      url = "github:0x766C70/botbot_news";
      flake = false;
    };
  };

  outputs =
    inputs@{ nixpkgs
    , home-manager
    , agenix
    , mistral-vibe
    , ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # Same nixpkgs-unstable rev, but imported with allowUnfree: sabnzbd
      # wraps unrar (unfreeRedistributable), which the input's default
      # legacyPackages refuses to evaluate. Mirrors the blanket
      # allowUnfree of the main nixpkgs config (configuration.nix).
      # Only sabnzbd is taken from this instance - everything else keeps
      # using inputs.nixpkgs-unstable.legacyPackages directly.
      pkgsUnstable = import inputs.nixpkgs-unstable.outPath {
        inherit system;
        config.allowUnfree = true;
      };

      # Ecole Directe Plus web client, built with Vite from the pinned
      # upstream source. API calls to api.ecoledirecte.com are rewritten to
      # the local /edp-proxy endpoint served by Caddy, because the official
      # EDP Unblock browser extension only works on ecole-directe.plus.
      # botbot_news digest script (see services/botbot.nix): fetches
      # unread Miniflux categories, summarizes them with an
      # OpenAI-compatible API and pushes the digest to ntfy. The script
      # is verbatim from the pinned input; credentials come from the
      # agenix secret, the script itself embeds none.
      botbotNewsPkg = pkgs.writeShellApplication {
        name = "botbot-news";
        runtimeInputs = with pkgs; [ curl jq ];
        # The upstream repo is the source of truth, already curated by
        # hand; do not gate every deploy on shellcheck and shfmt.
        checkPhase = "";
        text = builtins.readFile "${inputs.botbotNews}/botbot.sh";
      };

      # Cleanuparr has no nixpkgs package: we package the official
      # self-contained linux-amd64 release zip (see packages/cleanuparr.nix)
      # and consume it from services/cleanuparr.nix.
      cleanuparr = pkgs.callPackage ./packages/cleanuparr.nix { };

      edp = pkgs.buildNpmPackage {
        pname = "ecole-directe-plus";
        version = "0.5.0";
        src = inputs.edp;
        patches = [ ./patches/edp-selfhost.patch ];
        nodejs = pkgs.nodejs_22;
        npmDepsHash = "sha256-TE7FMkGxI1GaCv8aUpUgK6ZEUu6P113+5LiM49/rcOE=";
        postBuild = ''
          find dist/assets -type f -name "*.js" -exec sed -i \
            -e 's#https://api\.ecoledirecte\.com#/edp-proxy#g' \
            -e 's#https://dev\.ecole-directe\.plus/?verifiedOrigin=true#/?verifiedOrigin=true#g' \
            -e 's#https://ecole-directe\.plus/?verifiedOrigin=true#/?verifiedOrigin=true#g' \
            {} +
        '';
        installPhase = ''
          runHook preInstall
          cp -r dist $out
          runHook postInstall
        '';
      };
    in
    {
      packages.${system} = {
        edp = edp;
        botbot-news = botbotNewsPkg;
        inherit cleanuparr;
      };

      nixosConfigurations = {
        maison = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit inputs edp botbotNewsPkg cleanuparr pkgsUnstable;
          };
          modules = [
            ./configuration.nix
            {
              # Use the nixpkgs-ha module for home-assistant instead of
              # the 26.05 one: the pin module still injects a default
              # `http:` block (server_host/server_port) into
              # configuration.yaml, which HA 2026.12 reports as
              # deprecated ("ignored after migration", removal in
              # 2027.2). The master module dropped the http option
              # entirely - http is UI-managed since 2026.12.
              disabledModules = [ "services/home-automation/home-assistant.nix" ];
              imports = [ "${inputs.nixpkgs-ha}/nixos/modules/services/home-automation/home-assistant.nix" ];
            }
            agenix.nixosModules.default
            {
              environment.systemPackages = [ agenix.packages.${system}.default ];
            }
            home-manager.nixosModules.home-manager
            {
              nixpkgs.overlays = [
                (_: prev: {
                  # pkgs.system is a deprecated alias in nixpkgs 26.05;
                  # stdenv.hostPlatform.system is the supported spelling.
                  mistral-vibe = mistral-vibe.packages.${prev.stdenv.hostPlatform.system}.default;
                })
                (_: prev: {
                  # The 26.05 prometheus node-exporter module has no
                  # `package` option (ExecStart hardcodes
                  # pkgs.prometheus-node-exporter), so swap just this one
                  # package for the nixpkgs-unstable build (1.11.1 ->
                  # 1.12.1, patch release). Nothing else is taken from
                  # that input here.
                  prometheus-node-exporter = inputs.nixpkgs-unstable.legacyPackages.${prev.stdenv.hostPlatform.system}.prometheus-node-exporter;
                })
              ];
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.vlp = import ./home.nix;
            }
          ];
        };
      };
    };
}
