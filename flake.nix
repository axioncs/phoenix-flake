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
        default = discord-phoenix;
      };

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/discord-phoenix";
      };
    };
}
