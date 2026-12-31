{
  lib,
  stdenv,
  fetchurl,
  upx,
  autoPatchelfHook,
  copyDesktopItems,
  makeDesktopItem,
  libxkbcommon,
  libxcb,
  libGL,
  vulkan-loader,
  wayland,
  dbus,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  unixodbc,
}:

let
  icon = fetchurl {
    url = "https://raw.githubusercontent.com/yisier/rustgrid/v0.1.33/crates/rustgrid-app/assets/logo.svg";
    hash = "sha256-OYGgDAty3Zw0ESa5rSbD/qkMoY8hI8kJQYuOeOdZTnk=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "rustgrid";
  version = "0.1.33";

  src = fetchurl {
    url = "https://github.com/yisier/rustgrid/releases/download/v${finalAttrs.version}/RustGrid-${finalAttrs.version}-linux-x64.tar.gz";
    hash = "sha256-x5gq00Q0T/wCWV8XeuYsAAbOTP8xUHG8lXoM7RwewuI=";
  };

  sourceRoot = ".";
  dontStrip = true;

  nativeBuildInputs = [
    upx
    autoPatchelfHook
    copyDesktopItems
  ];

  appendRunpaths = [ "/run/opengl-driver/lib" ];

  buildInputs = [
    stdenv.cc.cc.lib
    libxkbcommon
    libxcb
  ];

  runtimeDependencies = [
    libGL
    vulkan-loader
    wayland
    dbus
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    libxkbcommon
    unixodbc
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "RustGrid";
      desktopName = "RustGrid";
      genericName = "Database Client";
      comment = "Native SQL, Redis, and MongoDB database GUI";
      exec = "rustgrid %U";
      icon = "rustgrid";
      startupWMClass = "RustGrid";
      categories = [
        "Development"
        "Database"
      ];
      mimeTypes = [
        "application/sql"
        "application/x-sqlite3"
        "application/vnd.sqlite3"
      ];
    })
  ];

  installPhase = ''
    runHook preInstall

    # Upstream packs the Linux release binary with UPX, which must be unpacked before autoPatchelfHook can patch the ELF.
    upx -d RustGrid
    install -Dm755 RustGrid "$out/bin/RustGrid"
    ln -s RustGrid "$out/bin/rustgrid"
    install -Dm644 ${icon} "$out/share/icons/hicolor/scalable/apps/rustgrid.svg"

    runHook postInstall
  '';

  meta = {
    description = "Native Navicat-style SQL, Redis, and MongoDB database GUI built with Rust and GPUI";
    homepage = "https://rustgrid.dev/";
    changelog = "https://github.com/yisier/rustgrid/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "rustgrid";
  };
})
