{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  wrapGAppsHook4,
  alsa-lib,
  cairo,
  gdk-pixbuf,
  glib,
  glib-networking,
  graphene,
  gtk4,
  libadwaita,
  openssl,
  pango,
  vte-gtk4,
  webkitgtk_6_0,
  zlib,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "rustconn";
  version = "0.29.3";

  src = fetchurl {
    url = "https://github.com/totoshko88/RustConn/releases/download/v${finalAttrs.version}/rustconn_${finalAttrs.version}_amd64.deb";
    hash = "sha256-+6DrabkyfyBkJLoJzrCCfGGIHPsVspy8IiWbihwPrRM=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    wrapGAppsHook4
  ];

  buildInputs = [
    alsa-lib
    cairo
    gdk-pixbuf
    glib
    glib-networking
    graphene
    gtk4
    libadwaita
    openssl
    pango
    stdenv.cc.cc.lib
    vte-gtk4
    webkitgtk_6_0
    zlib
  ];

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/share"
    cp -r usr/bin/. "$out/bin/"
    cp -r usr/share/. "$out/share/"

    runHook postInstall
  '';

  meta = {
    description = "GTK4/libadwaita connection manager for SSH, RDP, VNC, SPICE, and more";
    homepage = "https://github.com/totoshko88/RustConn";
    license = with lib.licenses; [
      gpl3Plus
      cc-by-40
    ];
    mainProgram = "rustconn";
    platforms = [ "x86_64-linux" ];
  };
})
