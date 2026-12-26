{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "proton-cachyos-v3";
  version = "11.0-20261204";

  src = fetchurl {
    url = "https://github.com/CachyOS/proton-cachyos/releases/download/cachyos-${finalAttrs.version}-slr/proton-cachyos-${finalAttrs.version}-slr-x86_64_v3.tar.xz";
    hash = "sha512-lseXdSz7i/Uej3NejSCoFJw0ZFT8je0sy6e3eX6ALyDNmV5nxB9fTAIEHX3HpNwTq4gFgx2ynhyrEteIJp1ztw==";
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
    tar -xf "$src" --strip-components=1 -C "$steamcompattool"

    # Use stable internal and display names so Steam and Bottles keep game selections across updates.
    cat > "$steamcompattool/compatibilitytool.vdf" <<'EOF'
    "compatibilitytools"
    {
      "compat_tools"
      {
        "Proton-CachyOS-v3"
        {
          "install_path" "."
          "display_name" "Proton-CachyOS (x86_64_v3)"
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
    description = "CachyOS Proton compatibility tool for Steam Play (SLR x86_64_v3 build)";
    homepage = "https://github.com/CachyOS/proton-cachyos";
    license = lib.licenses.bsd3;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
