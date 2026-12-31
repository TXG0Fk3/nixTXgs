{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.rustgrid;
  jsonFormat = pkgs.formats.json { };

  overrideFile = jsonFormat.generate "rustgrid-settings.json" cfg.settings;

  defaultConfigDir = "${config.xdg.configHome}/rustgrid";
  targetConfigDir = if cfg.configDir != null then cfg.configDir else defaultConfigDir;

  installedPackage =
    if cfg.configDir != null then
      pkgs.symlinkJoin {
        name = "rustgrid-wrapped-${cfg.package.version or "custom"}";
        paths = [ cfg.package ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          for bin in RustGrid rustgrid; do
            if [ -e "$out/bin/$bin" ]; then
              rm -f "$out/bin/$bin"
              makeWrapper "${cfg.package}/bin/$bin" "$out/bin/$bin" \
                --set RUSTGRID_CONFIG_DIR ${lib.escapeShellArg cfg.configDir}
            fi
          done
        '';
      }
    else
      cfg.package;
in
{
  options.programs.rustgrid = {
    enable = lib.mkEnableOption "RustGrid, a native SQL, Redis, and MongoDB database GUI";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.rustgrid;
      defaultText = lib.literalExpression "inputs.nixTXgs.packages.\${pkgs.stdenv.hostPlatform.system}.rustgrid";
      description = "The RustGrid package to install.";
    };

    configDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/home/user/.config/rustgrid-work";
      description = "Custom configuration directory exported via RUSTGRID_CONFIG_DIR.";
    };

    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          theme = "dark";
          language = "en";
          editor_font_family = "JetBrains Mono";
          editor_font_size = 14;
          shortcuts = {
            "query.run" = [ "secondary-enter" ];
          };
        }
      '';
      description = "Freeform JSON settings deep-merged into settings.json on Home Manager activation while preserving GUI state.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ installedPackage ];

    # Keep settings.json as a writable regular file so RustGrid can persist UI state alongside declarative overrides.
    home.activation.rustgridSettings = lib.mkIf (cfg.settings != { }) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        config_dir="${targetConfigDir}"
        target_dir="$config_dir"
        pointer_file="$config_dir/data-dir.json"
        if [ -f "$pointer_file" ]; then
          custom_dir=$(${pkgs.jq}/bin/jq -r '.path // empty' "$pointer_file" 2>/dev/null || true)
          if [ -n "$custom_dir" ] && [ -d "$custom_dir" ]; then
            target_dir="$custom_dir"
          fi
        fi

        settings_file="$target_dir/settings.json"
        run mkdir -p "$target_dir"
        tmp_file=$(mktemp)
        if [ -f "$settings_file" ] && [ ! -L "$settings_file" ]; then
          ${pkgs.jq}/bin/jq -s '({ version: 23 } * .[0]) * .[1]' "$settings_file" "${overrideFile}" > "$tmp_file"
        else
          if [ -L "$settings_file" ]; then
            run rm -f "$settings_file"
          fi
          ${pkgs.jq}/bin/jq '. + { version: (.version // 23) }' "${overrideFile}" > "$tmp_file"
        fi
        run install -Dm644 "$tmp_file" "$settings_file"
        rm -f "$tmp_file"
      ''
    );
  };
}
