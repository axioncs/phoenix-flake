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

## Sunbird home-manager module

`homeModules.phoenix` installs Discord Phoenix with the [Sunbird](https://github.com/sunbird-tools/sunbird) loader preloaded (`LD_PRELOAD`, pinned release in `sunbird.nix`) and declares its plugins like nixcord: every catalog plugin (see `plugins-list.json`) gets an `enable`/`settings` option, written to the loader's `plugins.json` with plugin bundles linked alongside.

```nix
imports = [ inputs.discord-phoenix.homeModules.phoenix ];

programs.phoenix = {
  enable = true;
  plugins = {
    clear-urls.enable = true;
    questify.enable = true;
    fakenitro.enable = false;
    translate.settings = {
      service = "google";
      target = "en";
    };
  };
};
```

Notes:

- Settings values are freeform JSON (bool, number, string, list of strings) — there is no per-setting typed schema yet. Secret settings land in the store in plaintext, same as the runtime's own `plugins.json`.
- The runtime rewrites `plugins.json` when settings change in its UI and may replace linked plugin files with downloaded updates; the next activation restores the declared state.
- Sunbird's own auto-update is off by default (`programs.phoenix.autoUpdate`, writes `launcher.conf`): the pinned release in `sunbird.json` is the update channel. The 6-hour workflow bumps it like `version.json` — `update-sunbird.sh` tracks the latest Sunbird GitHub release (loader + site tarball + regenerated plugin list), CI builds the plain package and the module check, and only then commits.
- The plain package (no loader) is still `packages.discord-phoenix`. There is no standalone sunbird package: the loader-wrapped build only materializes when the module is enabled (`programs.phoenix.enable`, off by default).

## License

Packaging code is MIT (see `LICENSE`). Discord is proprietary and not affiliated with this repo.
