{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  lld,
  ninja,
  pkg-config,
  vulkan-headers,
  wrapGAppsHook4,
  capstone,
  curl,
  elfutils,
  fontconfig,
  gamemode,
  glib,
  glib-networking,
  gtk4,
  hicolor-icon-theme,
  libadwaita,
  libglvnd,
  libplacebo,
  libpng,
  libsecret,
  libsoup_3,
  libutf8proc,
  libyaml,
  minizip,
  nlohmann_json,
  openssl,
  sdl3,
  sdl3-ttf,
  vulkan-loader,
  webkitgtk_6_0,
  zlib,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "mocktail";
  version = "1.0.5";

  src = fetchFromGitHub {
    owner = "komaruworld";
    repo = "mocktail";
    tag = finalAttrs.version;
    fetchSubmodules = true;
    hash = "sha256-Q8IO53M6vLrussnL/llsFwA6IsZ/rol1RdvbAoFTTmc=";
  };

  nativeBuildInputs = [
    cmake
    lld
    ninja
    pkg-config
    vulkan-headers
    wrapGAppsHook4
  ];

  buildInputs = [
    capstone
    curl
    elfutils
    fontconfig
    # Loaded dynamically via dlmopen at runtime
    gamemode
    glib
    glib-networking
    gtk4
    hicolor-icon-theme
    libadwaita
    libglvnd
    libplacebo
    libpng
    libsecret
    libsoup_3
    libutf8proc
    libyaml
    minizip
    nlohmann_json
    openssl
    sdl3
    sdl3-ttf
    vulkan-loader
    webkitgtk_6_0
    zlib
  ];

  env.NIX_CFLAGS_COMPILE = "-I${libutf8proc}/include/libutf8proc";

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DMOCKTAIL_DEFAULT_COMPATIBILITY_MANIFEST=${placeholder "out"}/share/mocktail/metadata/roblox_compatibility.json"
    "-DMOCKTAIL_DEFAULT_SIGNING_TRUST_MANIFEST=${placeholder "out"}/share/mocktail/metadata/roblox_signing_certificates.json"
    "-DBUILD_TESTING=OFF"
  ];

  postInstall = ''
    install -Dm644 ${finalAttrs.src}/LICENSE "$out/share/licenses/${finalAttrs.pname}/LICENSE"
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath finalAttrs.buildInputs}"
    )
  '';

  meta = {
    description = "Android x86-64 Roblox compatibility runtime for Linux";
    homepage = "https://github.com/komaruworld/mocktail";
    license = lib.licenses.asl20;
    mainProgram = "mocktail";
    platforms = [ "x86_64-linux" ];
  };
})
