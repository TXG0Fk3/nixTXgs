{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.mocktail;
  yamlFormat = pkgs.formats.yaml { };

  joinSettings =
    lib.optionalAttrs (cfg.discordRpc.join.enable != null) {
      enabled = cfg.discordRpc.join.enable;
    }
    // lib.optionalAttrs (cfg.discordRpc.join.publicServersOnly != null) {
      public_servers_only = cfg.discordRpc.join.publicServersOnly;
    };

  discordRpcSettings =
    lib.optionalAttrs cfg.discordRpc.enable {
      enabled = true;
    }
    // lib.optionalAttrs (cfg.discordRpc.showPlaceName != null) {
      show_place_name = cfg.discordRpc.showPlaceName;
    }
    // lib.optionalAttrs (cfg.discordRpc.showElapsedTime != null) {
      show_elapsed_time = cfg.discordRpc.showElapsedTime;
    }
    // lib.optionalAttrs (joinSettings != { }) {
      join = joinSettings;
    };

  hasManagedConfig = cfg.settings != { } || discordRpcSettings != { };

  configData = lib.recursiveUpdate (lib.recursiveUpdate { version = 1; } cfg.settings) (
    lib.optionalAttrs (discordRpcSettings != { }) {
      integrations.discord_rpc = discordRpcSettings;
    }
  );

  configFile = yamlFormat.generate "mocktail-config.yaml" configData;
in
{
  options.programs.mocktail = {
    enable = lib.mkEnableOption "Mocktail, an Android x86-64 Roblox compatibility runtime for Linux";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.mocktail;
      defaultText = lib.literalExpression "inputs.nixTXgs.packages.\${pkgs.stdenv.hostPlatform.system}.mocktail";
      description = "The Mocktail package to install.";
    };

    discordRpc = {
      enable = lib.mkEnableOption "Discord Rich Presence integration in Mocktail";

      showPlaceName = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "Show the active Roblox experience name in Discord Rich Presence.";
      };

      showElapsedTime = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "Show elapsed session time in Discord Rich Presence.";
      };

      join = {
        enable = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "Enable the Discord Rich Presence join button.";
        };

        publicServersOnly = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "Restrict the Discord join button to public servers.";
        };
      };
    };

    settings = lib.mkOption {
      inherit (yamlFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          appearance.theme = "dark";
          graphics = {
            frame_rate_limit = 144;
          };
          performance = {
            gamemode = true;
          };
        }
      '';
      description = "Freeform YAML settings merged into ~/.config/mocktail/config.yaml.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    # Mocktail opens config.yaml with O_NOFOLLOW, so install a regular file instead of a Home Manager symlink.
    home.activation.mocktailConfig = lib.mkIf hasManagedConfig (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        config_dir="${config.xdg.configHome}/mocktail"
        config_file="$config_dir/config.yaml"
        run mkdir -p "$config_dir"
        if [ -L "$config_file" ]; then
          run rm -f "$config_file"
        fi
        run install -Dm644 "${configFile}" "$config_file"
      ''
    );
  };
}
