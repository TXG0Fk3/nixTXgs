{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.bedrock-on-linux;
  jsonFormat = pkgs.formats.json { };

  targetDataDir =
    if cfg.dataDir != null then cfg.dataDir else "${config.xdg.dataHome}/bedrock-on-linux";
  overrideFile = jsonFormat.generate "bedrock-on-linux-settings.json" cfg.settings;
in
{
  options.programs.bedrock-on-linux = {
    enable = lib.mkEnableOption "BedrockOnLinux, a Minecraft Bedrock (Windows GDK) launcher for Linux";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.bedrock-on-linux;
      defaultText = lib.literalExpression "inputs.nixTXgs.packages.\${pkgs.stdenv.hostPlatform.system}.bedrock-on-linux";
      description = "The BedrockOnLinux package to install.";
    };

    dataDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/mnt/games/bedrock-on-linux";
      description = "Custom data directory written to ~/.config/bedrock-on-linux/install_location for games, worlds, and prefixes.";
    };

    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          close_on_launch = true;
          confine_cursor = true;
          xbl_presence = true;
        }
      '';
      description = "Freeform JSON settings deep-merged into settings.json inside the data directory on Home Manager activation.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    xdg.configFile."bedrock-on-linux/install_location" = lib.mkIf (cfg.dataDir != null) {
      text = "${cfg.dataDir}\n";
    };

    # Keep settings.json as a writable regular file so the GUI can persist runtime state alongside declarative overrides.
    home.activation.bedrockOnLinuxSettings = lib.mkIf (cfg.settings != { }) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        data_dir="${targetDataDir}"
        settings_file="$data_dir/settings.json"
        run mkdir -p "$data_dir"
        if [ -f "$settings_file" ] && [ ! -L "$settings_file" ]; then
          tmp_file=$(mktemp)
          ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$settings_file" "${overrideFile}" > "$tmp_file"
          run install -Dm644 "$tmp_file" "$settings_file"
          rm -f "$tmp_file"
        else
          if [ -L "$settings_file" ]; then
            run rm -f "$settings_file"
          fi
          run install -Dm644 "${overrideFile}" "$settings_file"
        fi
      ''
    );
  };
}
