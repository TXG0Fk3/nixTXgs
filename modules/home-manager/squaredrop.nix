{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.squaredrop;
  jsonFormat = pkgs.formats.json { };

  configData = lib.recursiveUpdate cfg.settings (
    lib.optionalAttrs (cfg.colors != { }) { inherit (cfg) colors; }
    // {
      tools = {
        inherit (cfg.tools) annotate shrink share;
      };
    }
  );
in
{
  options.programs.squaredrop = {
    enable = lib.mkEnableOption "Squaredrop, a Monosquare floating drag-and-drop staging shelf for Wayland";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.squaredrop;
      defaultText = lib.literalExpression "inputs.nixTXgs.packages.\${pkgs.stdenv.hostPlatform.system}.squaredrop";
      description = "The Squaredrop package to install.";
    };

    colors = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = lib.literalExpression ''
        {
          bg = "#000000";
          fg = "#ffffff";
          dim = "#595959";
          accent = "#00feff";
          red = "#ff4560";
        }
      '';
      description = "Monosquare color token overrides written to ~/.config/squaredrop/config.json (bg, fg, dim, accent, mid, layer1, layer2, red, green, yellow).";
    };

    tools = {
      annotate = lib.mkOption {
        type = lib.types.str;
        default = "satty";
        description = "Command used to annotate staged images (resolved from PATH; button hidden if unavailable).";
      };

      shrink = lib.mkOption {
        type = lib.types.str;
        default = "clip-shrink";
        description = "Command used to compress staged videos (resolved from PATH; button hidden if unavailable).";
      };

      share = lib.mkOption {
        type = lib.types.str;
        default = "clip-qr";
        description = "Command used to share staged files via QR or link (resolved from PATH; button hidden if unavailable).";
      };
    };

    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = "Additional freeform settings merged into ~/.config/squaredrop/config.json.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    xdg.configFile."squaredrop/config.json".source =
      jsonFormat.generate "squaredrop-config.json" configData;
  };
}
