# phoenix-flake

Unofficial Nix flake for Discord Phoenix on NixOS (`x86_64-linux`), repackaged from Discord's distro archive.

Tracks the **canary** channel. A daily GitHub Action bumps `version.json` after a successful build.

## Usage

```nix
inputs.discord-phoenix = {
  url = "github:axioncs/phoenix-flake";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

```nix
environment.systemPackages = [
  inputs.discord-phoenix.packages.${pkgs.stdenv.hostPlatform.system}.default
];
```

Or run it directly: `nix run github:axioncs/phoenix-flake`

## License

Packaging code is MIT (see `LICENSE`). Discord is proprietary and not affiliated with this repo.
