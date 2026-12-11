{
  description = "Mike Splain's macOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

    git-hooks-nix = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nur.url = "github:nix-community/NUR";

    hashicorp-tap = {
      url = "github:hashicorp/homebrew-tap";
      flake = false;
    };
    mikesplain-homebrew-omlx = {
      url = "github:mikesplain/homebrew-omlx";
      flake = false;
    };
    modem-homebrew-tap = {
      url = "github:modem-dev/homebrew-tap";
      flake = false;
    };
    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
    };
    homebrew-brew = {
      url = "github:Homebrew/brew";
      flake = false;
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    # Machine-local modules and settings. `switch` overrides this with the
    # untracked ~/.dotfiles/local.d; the tracked example keeps CI and fresh
    # clones building.
    local = {
      url = "path:./local.d.example";
      flake = false;
    };
    xykong-tap = {
      url = "github:xykong/homebrew-tap";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      git-hooks-nix,
      nix-darwin,
      home-manager,
      nur,
      ...
    }:
    let
      # Import forAllSystems from devshell.nix
      inherit (import ./devshell.nix { inherit inputs; }) forAllSystems;

      # Helper function to create user
      mkUser = username: { name = username; };

      # local.d/{darwin,home}/*.nix are ordinary modules, loaded in name order
      # (10-machine.nix before 20-work.nix), like an nginx conf.d directory.
      localModules =
        kind:
        let
          dir = "${inputs.local}/${kind}";
        in
        if builtins.pathExists dir then
          map (name: "${dir}/${name}") (
            builtins.sort builtins.lessThan (
              builtins.filter (nixpkgs.lib.hasSuffix ".nix") (builtins.attrNames (builtins.readDir dir))
            )
          )
        else
          [ ];

      # local.d/machine.nix describes this machine for the `local` target.
      localMachine = import "${inputs.local}/machine.nix";

      # Creates a Darwin configuration with the given parameters
      mkDarwinSystem =
        {
          system,
          osVersion,
          username,
          hostname ? null,
        }:
        let
          user = mkUser username;
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [ nur.overlays.default ];
          };

          # Platform detection
          platform = {
            isDarwin = nixpkgs.lib.strings.hasInfix "darwin" system;
            isLinux = nixpkgs.lib.strings.hasInfix "linux" system;
            isx86_64 = nixpkgs.lib.strings.hasInfix "x86_64" system;
            isArm = nixpkgs.lib.strings.hasInfix "aarch64" system;
          };
        in
        nix-darwin.lib.darwinSystem {
          inherit system;
          specialArgs = {
            inherit
              inputs
              osVersion
              platform
              system
              user
              pkgs
              ;
          };
          modules = [
            # Core system config
            ./darwin
          ]
          ++ localModules "darwin"
          ++ nixpkgs.lib.optional (hostname != null) {
            networking = {
              hostName = hostname;
              computerName = hostname;
              localHostName = hostname;
            };
          }
          ++ [

            # Home Manager module
            home-manager.darwinModules.home-manager
            {
              nixpkgs.pkgs = pkgs;

              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "backup";
                extraSpecialArgs = {
                  inherit
                    inputs
                    platform
                    ;
                  user = user;
                };
                users.${username} = {
                  imports = [ ./home ] ++ localModules "home";
                };
              };

              # Set home directory correctly for macOS
              users.users.${user.name}.home = "/Users/${user.name}";
            }
          ];
        };

      publicDarwinConfigurations = {
        personal-darwin-arm64 = mkDarwinSystem {
          system = "aarch64-darwin";
          osVersion = "26";
          username = "mike";
        };
        darwin-arm64 = mkDarwinSystem {
          system = "aarch64-darwin";
          osVersion = "26";
          username = "mike";
        };

        # This machine, as described by local.d/machine.nix.
        local = mkDarwinSystem {
          inherit (localMachine) system username;
          osVersion = localMachine.osVersion or "26";
          hostname = localMachine.hostname or null;
        };

        darwin-x86_64 = mkDarwinSystem {
          system = "x86_64-darwin";
          osVersion = "26";
          username = "mike";
        };

        # For CI and testing
        ci = mkDarwinSystem {
          system = "defaultSystem";
          osVersion = "defaultVersion";
          username = "runner";
        };
      };
    in
    {
      darwinConfigurations = publicDarwinConfigurations;

      # Import devShells from devshell.nix
      inherit (import ./devshell.nix { inherit inputs; }) devShells;
    };
}
