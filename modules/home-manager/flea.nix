{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.flea;
  tomlFormat = pkgs.formats.toml { };
in
{
  options.programs.flea = {
    enable = lib.mkEnableOption "Flea, a fast, keyboard-first GUI and TUI file manager for Linux";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.flea.override {
        installDesktopServices = false;
      };
      defaultText = lib.literalExpression ''
        inputs.nixTXgs.packages.''${pkgs.stdenv.hostPlatform.system}.flea.override {
          installDesktopServices = false;
        }
      '';
      description = "The Flea package to install.";
    };

    portalEnable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install Flea's user-scoped XDG file chooser portal files.";
    };

    fileManager1Enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install Flea's user-scoped org.freedesktop.FileManager1 D-Bus service.";
    };

    colors = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = lib.literalExpression ''
        {
          background = "#000000";
          foreground = "#ffffff";
          accent = "#00feff";
          dark_background = "#0a0a0a";
          muted = "#999999";
          red = "#ff5555";
        }
      '';
      description = "Palette overrides written to ~/.config/flea/colors.toml in Omarchy palette format.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    xdg.dataFile = {
      "xdg-desktop-portal/portals/flea.portal" = lib.mkIf cfg.portalEnable {
        source = "${cfg.package}/share/flea/services/flea.portal";
      };
      "dbus-1/services/org.freedesktop.impl.portal.desktop.flea.service" = lib.mkIf cfg.portalEnable {
        source = "${cfg.package}/share/flea/services/org.freedesktop.impl.portal.desktop.flea.service";
      };
      "dbus-1/services/com.thisisgm.flea.FileManager1.service" = lib.mkIf cfg.fileManager1Enable {
        source = "${cfg.package}/share/flea/services/com.thisisgm.flea.FileManager1.service";
      };
    };

    xdg.configFile."flea/colors.toml" = lib.mkIf (cfg.colors != { }) {
      source = tomlFormat.generate "flea-colors.toml" cfg.colors;
    };
  };
}
