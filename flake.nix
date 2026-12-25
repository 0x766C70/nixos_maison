{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-maintainerr.url = "github:NixOS/nixpkgs/bd5822a63326e1cdd226cca7836fec2627d1372e";
    nixpkgs-immich.url = "github:NixOS/nixpkgs/586c689e275448a0fe49299a480a32900f77a0a1";
    nixpkgs-etherpad.url = "github:NixOS/nixpkgs/586c689e275448a0fe49299a480a32900f77a0a1";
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
      pkgsUnstable = import inputs.nixpkgs-unstable.outPath {
        inherit system;
        config.allowUnfree = true;
      };

      botbotNewsPkg = pkgs.writeShellApplication {
        name = "botbot-news";
        runtimeInputs = with pkgs; [ curl jq ];
        checkPhase = "";
        text = builtins.readFile "${inputs.botbotNews}/botbot.sh";
      };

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
                  mistral-vibe = mistral-vibe.packages.${prev.stdenv.hostPlatform.system}.default;
                })
                (_: prev: {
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
