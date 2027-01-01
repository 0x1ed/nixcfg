{
  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
      };

      bobel = import ./lib/bobel.nix {
        inherit (inputs.nixpkgs) lib;
        inherit (inputs) nixpkgs;
      };

      hosts = {
        cray = {
          system = "x86_64-linux";
          tags = [
            "core"
            "boot"
            "secrets"
            "network"
            "network-env"
            "keyd"
            "btrfs"
            "home-vpn"
            "home-vpn-client"
            "syncthing"
            "syncthing-client"
            "desktop"
            "wayland"
            "dev"
            "docker"
            "foot"
            "preservation"
          ];
        };

        naitoh = {
          system = "x86_64-linux";
          tags = [
            "core"
            "boot"
            "secrets"
            "network"
            "keyd"
            "btrfs"
            "home-vpn"
            "syncthing"
            "docker"
            "preservation"
          ];
        };

        woz = {
          system = "aarch64-linux";
          tags = [
            "core"
            "boot"
            "secrets"
            "network"
            "network-env"
            "keyd"
            "btrfs"
            "home-vpn"
            "home-vpn-client"
            "syncthing"
            "syncthing-client"
            "desktop"
            "wayland"
            "dev"
            "docker"
            "foot"
            "laptop"
            "preservation"
          ];
        };

        # pearlman = {
        #   system = "x86_64-linux";
        #   tags = [
        #     "core"
        #     "boot"
        #     "secrets"
        #     "syncthing"
        #     "network"
        #   ];
        # };

        isoImg = {
          system = "x86_64-linux";
          tags = [
            "core"
            "keyd"
          ];
        };

        mach = {
          system = "aarch64-darwin";
          tags = [
            "core"
            "secrets"
            "desktop"
            "kitty"
            "network"
            "dev"
            "syncthing"
          ];
          modules = [
            inputs.nix-homebrew.darwinModules.nix-homebrew
          ];
        };
      };

      systems = bobel.mkHosts {
        inherit hosts;
        modules = [ ./modules ];
        specialArgs = {
          inherit inputs self;
          secrets = ./secrets;
        };
        nixosModules = [
          inputs.sops-nix.nixosModules.sops
          inputs.nix-index-database.nixosModules.nix-index
          inputs.hjem.nixosModules.default
          inputs.nixcord.nixosModules.nixcord
          inputs.disko.nixosModules.disko
          inputs.preservation.nixosModules.default
        ];
        darwinModules = [
          inputs.sops-nix.darwinModules.sops
          inputs.nix-index-database.darwinModules.nix-index
          inputs.hjem.darwinModules.default
          inputs.nixcord.darwinModules.nixcord
        ];
        inherit (inputs.nix-darwin.lib) darwinSystem;
      };

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = inputs.nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      inherit (systems) nixosConfigurations darwinConfigurations;

      packages = forAllSystems (
        system:
        bobel.mkPackages inputs.nixpkgs.legacyPackages.${system} [ ./modules ] {
          inherit inputs self;
        }
      );

      lib = import ./lib/lib.nix;
    };
}
