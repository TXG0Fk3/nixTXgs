{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "proton-em";
  version = "10.0-37-HDR";

  # Upstream owner Etaash-mathamsetty renamed to BananaWorks07; GitHub currently redirects requests.
  src = fetchurl {
    url = "https://github.com/Etaash-mathamsetty/Proton/releases/download/EM-${finalAttrs.version}/proton-EM-${finalAttrs.version}.tar.xz";
    hash = "sha256-W/2BzrQjs2W1R4A9Q0/VFX3v6uURYLv2ZXJlvENAWG0=";
  };

  outputs = [
    "out"
    "steamcompattool"
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    echo "${finalAttrs.pname} should not be installed into environments. Please use programs.steam.extraCompatPackages or reference the .steamcompattool output instead." > "$out"

    mkdir -p "$steamcompattool"
    # Tarball entries have a leading "./proton-EM-<version>/" prefix (two path components).
    tar -xf "$src" --strip-components=2 -C "$steamcompattool"

    # Use stable internal and display names so Steam and Bottles keep game selections across updates.
    cat > "$steamcompattool/compatibilitytool.vdf" <<'EOF'
    "compatibilitytools"
    {
      "compat_tools"
      {
        "Proton-EM"
        {
          "install_path" "."
          "display_name" "Proton-EM"
          "from_oslist"  "windows"
          "to_oslist"    "linux"
        }
      }
    }
    EOF

    # Nix store files share the epoch mtime, so remove .update-timestamp on prefix upgrades
    # to ensure Wine re-applies wine.inf changes.
    substituteInPlace "$steamcompattool/proton" \
      --replace-fail "            self.upgrade_pfx(old_ver)" \
                     "            self.upgrade_pfx(old_ver)
                if old_ver != CURRENT_PREFIX_VERSION and file_exists(self.prefix_dir + '.update-timestamp', follow_symlinks=False):
                    os.remove(self.prefix_dir + '.update-timestamp')"

    runHook postInstall
  '';

  meta = {
    description = "Development-oriented Proton compatibility tool for Steam Play with latest Wine and HDR patches";
    homepage = "https://github.com/Etaash-mathamsetty/Proton";
    license = lib.licenses.bsd3;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
