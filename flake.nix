{
  description = "Discord Phoenix (stable) for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    in
    {
      packages.${system} = rec {
        discord-phoenix = pkgs.callPackage ./package.nix { };
        default = discord-phoenix;
      };

      # Exercises the module end to end (loader-wrapped package, plugin
      # links, plugins.json) without installing anything. Sunbird only
      # ever materializes through programs.phoenix.enable; there is no
      # standalone sunbird package.
      checks.${system}.sunbird = (home-manager.lib.homeManagerConfiguration {
        pkgs = pkgs;
        modules = [
          ./module.nix
          {
            programs.phoenix = {
              enable = true;
              plugins = {
                clear-urls.enable = true;
                fakenitro.enable = false;
                translate = {
                  enable = true;
                  settings.service = "google";
                };
              };
            };
            home.username = "ci";
            home.homeDirectory = "/home/ci";
            home.stateVersion = "26.05";
          }
        ];
      }).activationPackage;

      homeModules.phoenix = ./module.nix;
      homeManagerModules.phoenix = ./module.nix;

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/discord-phoenix";
      };
    };
}
