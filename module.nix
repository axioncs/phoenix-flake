{ config, lib, pkgs, ... }:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  cfg = config.programs.phoenix;

  # name/description/format/platform per plugin, from the pinned Sunbird
  # release's plugins/index.json (see sunbird.nix for the version lock).
  pluginsList = lib.importJSON ./plugins-list.json;
  pluginNames = map (p: p.name) pluginsList;

  discord-phoenix = pkgs.callPackage ./package.nix { };
  sunbird = import ./sunbird.nix {
    inherit (pkgs) lib stdenvNoCC fetchurl writeShellScriptBin;
    inherit discord-phoenix;
  };

  pluginSubmodule = lib.types.submodule {
    options = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Enable this plugin. Plugins are off unless enabled here.";
      };

      settings = mkOption {
        type = types.attrsOf types.raw;
        default = { };
        description = ''
          Settings for this plugin, written to plugins.json as-is.
          Values must be JSON (bool, number, string, or list of strings).
          Secret-typed settings (e.g. translate's kagiToken) land in the
          Nix store in plaintext, same as the runtime's own plugins.json.
        '';
      };
    };
  };
in
{
  options.programs.phoenix = {
    enable = mkEnableOption "Discord Phoenix with Sunbird";

    package = mkOption {
      type = types.package;
      default = sunbird.package;
      description = "The discord-phoenix package with the Sunbird loader preloaded.";
    };

    autoUpdate = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Let Sunbird download a newer loader/plugins itself at launch
        (launcher.conf auto_update). Off by default: the pinned release in
        this flake (sunbird.json, bumped by CI) is the update channel.
      '';
    };

    plugins = mkOption {
      type = types.submodule {
        options = lib.genAttrs pluginNames (name:
          mkOption {
            description = (lib.findFirst (p: p.name == name) { description = ""; } pluginsList).description;
            type = pluginSubmodule;
            default = { };
          }
        );
      };
      default = { };
      description = ''
        Sunbird plugins by name (off unless enabled). Enabled plugins'
        bundles are linked into the loader's plugin directory; enable/
        settings choices are written to its plugins.json. The runtime
        rewrites plugins.json and may replace linked plugin files with
        downloaded updates at runtime — the next home-manager activation
        restores the declared state.
      '';
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ cfg.package ];

    xdg.dataFile =
      let
        enabled = lib.filter (n: cfg.plugins.${n}.enable) pluginNames;
        disabled = lib.filter (n: !cfg.plugins.${n}.enable) pluginNames;
        settings = lib.filterAttrs (_: s: s != { }) (
          lib.genAttrs enabled (n: cfg.plugins.${n}.settings)
        );

        pluginFiles = lib.genAttrs (
          map (p: "discord-phoenix/sunbird/plugins/${p.name}.${p.format}") (
            lib.filter (p: cfg.plugins.${p.name}.enable) pluginsList
          )
        ) (path: {
            source = "${sunbird.plugins}/${lib.removePrefix "discord-phoenix/sunbird/plugins/" path}";
          }
        );
      in
      pluginFiles
      // {
        "discord-phoenix/sunbird/plugins.json".text = builtins.toJSON {
          inherit enabled disabled settings;
        };
        "discord-phoenix/sunbird/launcher.conf".text = "auto_update=${lib.boolToString cfg.autoUpdate}\n";
      };
  };
}
