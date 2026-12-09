{
  lib,
  stdenvNoCC,
  fetchurl,
  brotli,
  nodejs,
  buildFHSEnv,
  makeDesktopItem,
}:

let
  info = builtins.fromJSON (builtins.readFile ./version.json);

  unwrapped = stdenvNoCC.mkDerivation {
    pname = "discord-phoenix-unwrapped";
    inherit (info) version;

    src = fetchurl { inherit (info) url hash; };

    nativeBuildInputs = [ brotli nodejs ];

    unpackPhase = ''
      runHook preUnpack
      mkdir source
      brotli -dc "$src" | tar -x -C source --strip-components=1 files
      runHook postUnpack
    '';

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/opt" "$out/bin"
      cp -r source "$out/opt/discord-phoenix"

      app=
      for name in discord-phoenix Discord DiscordCanary DiscordDevelopment; do
        candidate="$out/opt/discord-phoenix/bin/$name"
        if [ -f "$candidate" ]; then
          app="$candidate"
          break
        fi
      done
      if [ -z "$app" ]; then
        echo "no known executable; package contents:"
        find source -maxdepth 3
        exit 1
      fi
      chmod +x "$app"
      ln -s "$app" "$out/bin/discord-phoenix"
      chmod +w "$app"
      node ${./patch-gate.js} "$app"
      runHook postInstall
    '';
  };

  desktopItem = makeDesktopItem {
    name = "com.discord.libdiscord";
    desktopName = "Discord Phoenix";
    exec = "discord-phoenix %U";
    icon = "com.discord.libdiscord";
    startupWMClass = "com.discord.libdiscord";
    categories = [
      "Network"
      "InstantMessaging"
    ];
    mimeTypes = [ "x-scheme-handler/discord" ];
  };
in
# FHS env: provides standard library paths without patching the binaries.
buildFHSEnv {
  pname = "discord-phoenix";
  inherit (info) version;

  targetPkgs =
    pkgs: with pkgs; [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      atk
      cairo
      cups
      dbus
      expat
      fontconfig
      freetype
      gdk-pixbuf
      glib
      gst_all_1.gst-libav
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gstreamer.out
      gtk3
      libappindicator-gtk3
      libdrm
      libgbm
      libglvnd
      libnotify
      libpulseaudio
      libsecret
      libuuid
      libva
      libx11
      libxcb
      libxcomposite
      libxcursor
      libxdamage
      libxext
      libxfixes
      libxi
      libxkbcommon
      libxrandr
      libxrender
      libxscrnsaver
      libxshmfence
      libxtst
      mesa
      nspr
      nss
      pango
      pipewire
      stdenv.cc.cc.lib
      udev
      vulkan-loader
      wayland
      xdg-utils
      zlib
    ];

  profile = ''
    export GST_PLUGIN_SYSTEM_PATH_1_0=/usr/lib/gstreamer-1.0
  '';

  runScript = "${unwrapped}/bin/discord-phoenix";

  extraInstallCommands = ''
    mkdir -p "$out/share"
    cp -r ${desktopItem}/share/applications "$out/share/"
    mkdir -p "$out/share/icons/hicolor/256x256/apps"
    cp ${./com.discord.libdiscord.png} "$out/share/icons/hicolor/256x256/apps/com.discord.libdiscord.png"
  '';

  meta = {
    description = "Discord Phoenix, repackaged from Discord's distro archive";
    homepage = "https://discord.com";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "discord-phoenix";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
