{
  lib,
  stdenvNoCC,
  fetchurl,
  writeShellScriptBin,
  discord-phoenix,
}:

let
  # Bump together: loader version, site tarball, and plugins-list.json
  # (plugins/index.json from the site tarball) come from the same release.
  version = "0.8.0";

  loader = fetchurl {
    url = "https://github.com/sunbird-tools/sunbird/releases/download/v${version}/libphoenix-linux-x86_64.so";
    hash = "sha256-oATc3veZGv+tT30+uqU2FXZuZ3Tm5eCVXvt7J48EuLA=";
  };

  site = fetchurl {
    url = "https://github.com/sunbird-tools/sunbird/releases/download/v${version}/site.tar.gz";
    hash = "sha256-aCJgeBFKYbQClWjSZNtDOwjdQzTLHWqt303ETGdjBV8=";
  };

  # Every bundled plugin file (<name>.wasm / <name>.js) from the site tarball.
  plugins = stdenvNoCC.mkDerivation {
    pname = "sunbird-plugins";
    inherit version;

    src = site;
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      tar -xzf $src -C $out --strip-components=1 --wildcards 'plugins/*.wasm' 'plugins/*.js'
      runHook postInstall
    '';
  };

  # discord-phoenix with the Sunbird loader preloaded. The loader patches
  # the access gate itself and loads plugins from PHOENIX_HOME (default:
  # ${XDG_DATA_HOME:-~/.local/share}/discord-phoenix/sunbird), which the
  # home-manager module in module.nix populates declaratively.
  wrapped = stdenvNoCC.mkDerivation {
    pname = "discord-phoenix-sunbird";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      cp -r ${discord-phoenix}/share $out/share
      ln -s ${wrapper}/bin/discord-phoenix $out/bin/discord-phoenix
      runHook postInstall
    '';

    passthru = { inherit loader plugins version; };

    meta = discord-phoenix.meta // {
      description = "Discord Phoenix with the Sunbird loader preloaded";
      mainProgram = "discord-phoenix";
    };
  };

  wrapper = writeShellScriptBin "discord-phoenix" ''
    export LD_PRELOAD="${loader}''${LD_PRELOAD:+:$LD_PRELOAD}"
    export PHOENIX_HOME="''${PHOENIX_HOME:-''${XDG_DATA_HOME:-$HOME/.local/share}/discord-phoenix/sunbird}"
    exec ${discord-phoenix}/bin/discord-phoenix "$@"
  '';
in
{
  inherit loader plugins version;
  package = wrapped;
}
