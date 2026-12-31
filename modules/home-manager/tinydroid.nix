{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.tinydroid;

  defaultArgs =
    lib.optionals (cfg.dataDir != null) [
      "--data"
      cfg.dataDir
    ]
    ++ lib.optionals (cfg.shareDir != null) [
      "--share"
      cfg.shareDir
    ]
    ++ lib.optional cfg.disableTelemetry "--no-stats"
    ++ lib.optionals cfg.adb.enable [
      "--adb"
      (toString cfg.adb.port)
    ]
    ++ lib.optionals (cfg.gl != "auto") [
      "--gl"
      cfg.gl
    ]
    ++ lib.optionals (cfg.fps != null) [
      "--fps"
      (toString cfg.fps)
    ]
    ++ lib.optionals (cfg.budgetMb != null) [
      "--budget"
      (toString cfg.budgetMb)
    ]
    ++ cfg.extraArgs;

  needsWrapper = defaultArgs != [ ] || cfg.browser != null;

  wrappedPackage =
    if needsWrapper then
      pkgs.writeShellScriptBin "tinydroid" ''
        ${lib.optionalString (
          cfg.browser != null
        ) "export TINYDROID_BROWSER=${lib.escapeShellArg cfg.browser}"}
        for arg in "$@"; do
          case "$arg" in
            --help|-h)
              exec ${cfg.package}/bin/tinydroid "$@"
              ;;
          esac
        done
        exec ${cfg.package}/bin/tinydroid ${lib.escapeShellArgs defaultArgs} "$@"
      ''
    else
      cfg.package;
in
{
  options.programs.tinydroid = {
    enable = lib.mkEnableOption "Tinydroid, a lightweight Android 11 compatibility layer";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.tinydroid;
      defaultText = lib.literalExpression "inputs.nixTXgs.packages.\${pkgs.stdenv.hostPlatform.system}.tinydroid";
      description = "The Tinydroid package to install.";
    };

    dataDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/mnt/data/tinydroid";
      description = "Custom data directory passed via --data for Android apps and storage.";
    };

    shareDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/home/user/Documents";
      description = "Host directory exposed inside Tinydroid at /sdcard/Computer via --share.";
    };

    disableTelemetry = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Pass --no-stats by default to disable upstream PostHog telemetry.";
    };

    adb = {
      enable = lib.mkEnableOption "ADB server on localhost";

      port = lib.mkOption {
        type = lib.types.port;
        default = 5555;
        description = "TCP port for ADB connections.";
      };
    };

    gl = lib.mkOption {
      type = lib.types.enum [
        "auto"
        "gpu"
        "cpu"
      ];
      default = "auto";
      description = "OpenGL renderer mode passed via --gl.";
    };

    fps = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.ints.positive (lib.types.enum [ "dynamic" ]));
      default = null;
      example = 60;
      description = "Target frame rate passed via --fps (number or \"dynamic\").";
    };

    budgetMb = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      example = 50;
      description = "Memory packing budget in MiB passed via --budget.";
    };

    browser = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "chromium";
      description = "Browser executable set via TINYDROID_BROWSER for in-app WebViews.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional CLI flags passed to tinydroid.";
    };

    serve = {
      enable = lib.mkEnableOption "systemd user service running Tinydroid web UI";

      port = lib.mkOption {
        type = lib.types.port;
        default = 8080;
        description = "Port for --serve.";
      };

      net = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Allow network access for apps in --serve mode (--net).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ wrappedPackage ];

    systemd.user.services.tinydroid = lib.mkIf cfg.serve.enable {
      Unit = {
        Description = "Tinydroid Android 11 compatibility layer (web UI)";
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${wrappedPackage}/bin/tinydroid --serve ${toString cfg.serve.port}${lib.optionalString cfg.serve.net " --net"}";
        Restart = "on-failure";
      };
      Install = {
        WantedBy = [ "default.target" ];
      };
    };
  };
}
