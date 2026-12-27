{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  python3,
  steam-run-free,
  gtk3,
  pkgsCross,
}:

let
  bolPython = python3.withPackages (
    ps: with ps; [
      pyside6
      cryptography
      python-xlib
      certifi
    ]
  );

  fhsRun = steam-run-free.override (prev: {
    targetPkgs = p: (prev.targetPkgs p) ++ [ p.libxcomposite ];
  });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "bedrock-on-linux";
  version = "3.0.4";

  src = fetchFromGitHub {
    owner = "Wyze3306";
    repo = "BedrockOnLinux";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Sz7vFyPckcVMKwOvNCjmq/n4hEWb8NG0dnn5p3vc3ug=";
  };

  # Recompile the Windows helper binaries from src/ instead of using the prebuilt copies in bol/.
  passthru.windowsHelpers = pkgsCross.mingw-msvcrt-x86_64.stdenv.mkDerivation {
    pname = "${finalAttrs.pname}-windows-helpers";
    inherit (finalAttrs) version src;

    hardeningDisable = [ "all" ];
    dontConfigure = true;
    dontFixup = true;

    buildPhase = ''
      runHook preBuild
      mkdir -p built
      cd src
      for prog in desktop-bridge fullscreen-nudge injector; do
        "$CC" -O2 -municode -s -Wl,--no-insert-timestamp "$prog.c" -o "../built/$prog.exe"
      done
      "$CC" -O2 -shared -s -nostartfiles \
        -Wl,--no-insert-timestamp -Wl,--image-base=0x3b5350000 -Wl,-e,DllMain \
        levi-loader.c -o "../built/levi-loader.dll" -lkernel32 -luser32
      cd ..
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp built/* "$out/"
      runHook postInstall
    '';
  };

  nativeBuildInputs = [ makeWrapper ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/bedrock-on-linux" "$out/bin" \
      "$out/share/applications" "$out/share/icons/hicolor/256x256/apps"

    cp -r bol "$out/lib/bedrock-on-linux/"
    rm -f "$out/lib/bedrock-on-linux/bol/"*.exe "$out/lib/bedrock-on-linux/bol/"*.dll
    cp "${finalAttrs.passthru.windowsHelpers}/"* "$out/lib/bedrock-on-linux/bol/"
    cp bedrock-on-linux "$out/lib/bedrock-on-linux/"

    cp data/bedrock-on-linux.desktop "$out/share/applications/"
    cp data/icon.png "$out/share/icons/hicolor/256x256/apps/bedrock-on-linux.png"
    install -Dm644 LICENSE "$out/share/licenses/${finalAttrs.pname}/LICENSE"

    # Qt uses GTK's file chooser on GTK desktops; ensure FileChooser schema is on XDG_DATA_DIRS.
    makeWrapper "${fhsRun}/bin/steam-run" "$out/bin/bedrock-on-linux" \
      --add-flags "${bolPython}/bin/python3" \
      --add-flags "$out/lib/bedrock-on-linux/bedrock-on-linux" \
      --prefix PYTHONPATH : "$out/lib/bedrock-on-linux" \
      --suffix XDG_DATA_DIRS : "${gtk3}/share/gsettings-schemas/${gtk3.name}"

    runHook postInstall
  '';

  meta = {
    description = "Minecraft Bedrock for Windows (GDK) launcher for Linux with native Xbox identity";
    homepage = "https://github.com/Wyze3306/BedrockOnLinux";
    license = lib.licenses.mit;
    mainProgram = "bedrock-on-linux";
    platforms = [ "x86_64-linux" ];
  };
})
