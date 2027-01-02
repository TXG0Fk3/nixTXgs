{
  lib,
  fetchurl,
  appimageTools,
  makeWrapper,
}:

appimageTools.wrapType2 (finalAttrs: {
  pname = "airi";
  version = "0.17.3";

  src = fetchurl {
    url = "https://github.com/moeru-ai/airi/releases/download/v${finalAttrs.version}/AIRI-${finalAttrs.version}-linux-x86_64.AppImage";
    hash = "sha256-GrpiG2Nz3uFiGMsuoN/oHN8GpNPcvbSdPFr4il6uEMw=";
  };

  extraPkgs = pkgs: [ pkgs.libnotify ];

  nativeBuildInputs = [ makeWrapper ];

  extraInstallCommands = ''
    wrapProgram "$out/bin/airi" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"

    install -Dm644 ${finalAttrs.contents}/airi.desktop -t "$out/share/applications"
    substituteInPlace "$out/share/applications/airi.desktop" \
      --replace-fail 'Exec=AppRun' 'Exec=airi'
    cp -r ${finalAttrs.contents}/usr/share/icons "$out/share"
  '';

  meta = {
    description = "Self-hosted AI VTuber and desktop companion supporting Live2D and VRM avatars";
    homepage = "https://airi.moeru.ai/docs/";
    changelog = "https://github.com/moeru-ai/airi/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "airi";
  };
})
