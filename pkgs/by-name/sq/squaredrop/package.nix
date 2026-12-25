{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  wrapGAppsHook4,
  gobject-introspection,
  gdk-pixbuf,
  glib,
  graphene,
  gtk4,
  librsvg,
  pango,
  wl-clipboard,
  xdg-utils,
  ffmpegthumbnailer,
  libnotify,
}:

let
  py = python3.withPackages (ps: [ ps.pygobject3 ]);
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "squaredrop";
  version = "2026.1225.1";

  src = fetchFromGitHub {
    owner = "TXG0Fk3";
    repo = "Squaredrop";
    tag = "v${finalAttrs.version}";
    hash = "sha256-HCeUXbortpuRNy1mVUDGiMoaOggDjMLeF5CRYYOI304=";
  };

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsHook4
  ];

  buildInputs = [
    gdk-pixbuf
    glib
    graphene
    gtk4
    librsvg
    pango
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/share/applications" "$out/share/icons/hicolor/scalable/apps"
    {
      printf '#!%s/bin/python3\n' "${py}"
      tail -n +2 src/squaredrop.py
    } > "$out/bin/squaredrop"
    chmod +x "$out/bin/squaredrop"

    install -Dm644 assets/dev.txg0fk3.Squaredrop.desktop \
      "$out/share/applications/dev.txg0fk3.Squaredrop.desktop"
    install -Dm644 assets/dev.txg0fk3.Squaredrop.svg \
      "$out/share/icons/hicolor/scalable/apps/dev.txg0fk3.Squaredrop.svg"

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --suffix PATH : "${
        lib.makeBinPath [
          wl-clipboard
          xdg-utils
          ffmpegthumbnailer
          libnotify
        ]
      }"
    )
  '';

  meta = {
    description = "Monosquare floating drag-and-drop staging shelf for Wayland";
    homepage = "https://github.com/TXG0Fk3/Squaredrop";
    license = lib.licenses.mit;
    mainProgram = "squaredrop";
    platforms = lib.platforms.linux;
  };
})
