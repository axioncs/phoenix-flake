# phoenix-flake

Unofficial Nix flake for Discord Phoenix on NixOS (`x86_64-linux`), repackaged from Discord's distro archive.

Tracks the **canary** channel. A daily GitHub Action bumps `version.json` after a successful build.

At build time, `patch-gate.js` patches the client access gate in the unwrapped binary (access read returns 2, `client_access::enforced` returns false), located by unique byte patterns with assertions — a pattern break fails the build instead of shipping a gated client. Verified on canary 2.0.101012 and 2.0.101172.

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
