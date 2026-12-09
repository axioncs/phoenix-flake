{
  description = "Discord Phoenix (stable) for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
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

        # discord-phoenix with the Sunbird loader preloaded (see sunbird.nix).
        # The plugin bundles and loader are also exposed via passthru for
        # the home-manager module.
        sunbird = (import ./sunbird.nix {
          inherit (pkgs) lib stdenvNoCC fetchurl writeShellScriptBin;
          inherit discord-phoenix;
        }).package;

        default = discord-phoenix;
      };

      homeModules.phoenix = ./module.nix;
      homeManagerModules.phoenix = ./module.nix;

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/discord-phoenix";
      };
    };
}
