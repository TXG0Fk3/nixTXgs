{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  python3,
  alsa-lib,
  libglvnd,
  libxkbcommon,
}:

let
  runtimeLibs = lib.makeLibraryPath [
    alsa-lib
    libglvnd
    libxkbcommon
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "tinydroid";
  version = "0.11.5";

  src = fetchurl {
    url = "https://github.com/zhinea/tinydroid/releases/download/v${finalAttrs.version}/tinydroid-v${finalAttrs.version}-linux-x86_64.tar.xz";
    hash = "sha256-6k3aCrMS9FW6ZNbCdgdMNzb6inZDCGyNK4jF7DAgdzA=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    python3
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib/tinydroid" "$out/share/licenses/${finalAttrs.pname}"

    # Keep the system image next to the real ELF binary so current_exe() and /proc/self/exe re-exec find it.
    install -Dm755 tinydroid "$out/lib/tinydroid/tinydroid"
    cp -a image "$out/lib/tinydroid/image"
    install -Dm644 LICENSE "$out/share/licenses/${finalAttrs.pname}/LICENSE"
    install -Dm644 NOTICE "$out/share/licenses/${finalAttrs.pname}/NOTICE"

    # host/src/own.rs checks image/system/etc/tinydroid.version on startup and tries to write it when absent,
    # which fails on the read-only Nix store. Pre-generate the matching FNV-1a stamp of the embedded own.zip.
    python3 - "$out/lib/tinydroid/tinydroid" "$out/lib/tinydroid/image/system/etc/tinydroid.version" "${finalAttrs.version}" <<'PY'
    import struct, sys
    from pathlib import Path

    data = Path(sys.argv[1]).read_bytes()
    pos = 0
    stamps = []
    while True:
        i = data.find(b"PK\x03\x04", pos)
        if i < 0:
            break
        if data[i + 30 : i + 60] == b"system/framework/tinydroid.dex":
            eocd = data.find(b"PK\x05\x06", i)
            while eocd != -1:
                cd_size, cd_off, comment_len = struct.unpack_from("<IIH", data, eocd + 12)
                if i + cd_off + cd_size == eocd:
                    own = data[i : eocd + 22 + comment_len]
                    h = 0xCBF29CE484222325
                    for b in own:
                        h = ((h ^ b) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
                    stamps.append(f"{sys.argv[3]} {h:016x}\n")
                    break
                eocd = data.find(b"PK\x05\x06", eocd + 4)
        pos = i + 4
    if len(stamps) != 1:
        raise SystemExit(f"Expected 1 embedded own.zip in tinydroid, found {len(stamps)}")
    Path(sys.argv[2]).write_text(stamps[0], encoding="utf-8")
    PY

    cat > "$out/bin/tinydroid" <<EOF
    #!${stdenv.shell}
    set -eu
    export LD_LIBRARY_PATH="\''${LD_LIBRARY_PATH:+\''$LD_LIBRARY_PATH:}${runtimeLibs}"

    has_data_or_help=0
    for arg in "\$@"; do
      case "\$arg" in
        --data|--help|-h)
          has_data_or_help=1
          break
          ;;
      esac
    done

    if [ "\$has_data_or_help" -eq 0 ]; then
      data_dir="\''${XDG_DATA_HOME:-\$HOME/.local/share}/tinydroid"
      mkdir -p "\$data_dir"
      exec "$out/lib/tinydroid/tinydroid" --data "\$data_dir" "\$@"
    fi

    exec "$out/lib/tinydroid/tinydroid" "\$@"
    EOF
    chmod 0755 "$out/bin/tinydroid"

    runHook postInstall
  '';

  meta = {
    description = "Lightweight Android 11 compatibility layer for Linux";
    homepage = "https://github.com/zhinea/tinydroid";
    license = {
      fullName = "PolyForm Noncommercial License 1.0.0";
      shortName = "polyform-noncommercial-1.0.0";
      spdxId = "PolyForm-Noncommercial-1.0.0";
      url = "https://polyformproject.org/licenses/noncommercial/1.0.0/";
      free = false;
      redistributable = true;
    };
    mainProgram = "tinydroid";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
