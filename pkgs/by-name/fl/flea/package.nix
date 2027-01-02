{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  python3,
  expect,
  fontconfig,
  freetype,
  libGL,
  libxkbcommon,
  wayland,
  libx11,
  libxcb,
  vulkan-loader,
  poppler,
  cairo,
  mpv-unwrapped,
  libheif,
  libjpeg_turbo,
  libpng,
  libwebp,
  ffmpegthumbnailer,
  ffmpeg-headless,
  ripgrep,
  bubblewrap,
  util-linux,
  hostapd,
  iputils,
  iproute2,
  networkmanager,
  openssl,
  libnotify,
  xdg-utils,
  wl-clipboard,
  diffutils,
  shared-mime-info,
  hicolor-icon-theme,
  gobject-introspection,
  glib,
  installDesktopServices ? true,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);

  runtimeLibs = [
    vulkan-loader
    wayland
    libxkbcommon
    libGL
    fontconfig
    freetype
    libxcb
    libx11
    poppler
    cairo
    mpv-unwrapped
    libheif
    libjpeg_turbo
    libpng
    libwebp
    ffmpegthumbnailer
  ];

  runtimeTools = [
    ripgrep
    bubblewrap
    util-linux
    xdg-utils
    wl-clipboard
    diffutils
    ffmpegthumbnailer
    libnotify
    glib.bin
    fontconfig.bin
  ];

  giTypelibPath = lib.makeSearchPath "lib/girepository-1.0" [
    glib
    gobject-introspection
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "flea";
  version = "0.6.1";

  src = fetchurl {
    url = "https://github.com/thisisgm/flea/releases/download/v${finalAttrs.version}/flea-v${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-Ufj3Hhye6lqpmMPiLMmyU1+W6KZWRPehHrDSGDHreqs=";
  };

  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    fontconfig
    libxkbcommon
    libxcb
  ];

  # Set ELF RUNPATH directly so dlopen codecs and GPU libs resolve under bwrap --clearenv without leaking LD_LIBRARY_PATH to launched apps.
  runtimeDependencies = runtimeLibs;
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  installPhase = ''
    runHook preInstall

    install -Dm755 flea flea-gui flea-airdrop -t "$out/bin"
    install -Dm755 flea-airdropd "$out/lib/flea/flea-airdropd"

    install -Dm755 \
      tools/flea-gio-auth tools/flea-udisks tools/flea-portal \
      tools/flea-filemanager1 tools/flea-mpris \
      -t "$out/lib/flea"
    install -Dm644 \
      tools/flea_helper.py tools/flea_portal_request.py \
      tools/flea_udisks_properties.py tools/flea_udisks_volume.py \
      -t "$out/lib/flea"

    for script in flea-udisks flea-portal flea-filemanager1 flea-mpris; do
      substituteInPlace "$out/lib/flea/$script" \
        --replace-fail "#!/usr/bin/env python3" "#!${pythonEnv}/bin/python3"
      wrapProgram "$out/lib/flea/$script" \
        --prefix PATH : "$out/bin:${lib.makeBinPath runtimeTools}" \
        --prefix GI_TYPELIB_PATH : "${giTypelibPath}"
    done
    substituteInPlace "$out/lib/flea/flea-gio-auth" \
      --replace-fail "#!/usr/bin/env -S expect -f" "#!${expect}/bin/expect -f"
    wrapProgram "$out/lib/flea/flea-gio-auth" \
      --prefix PATH : "${lib.makeBinPath [ glib.bin ]}"

    install -Dm644 \
      packaging/flea.portal \
      packaging/org.freedesktop.impl.portal.desktop.flea.service \
      packaging/com.thisisgm.flea.FileManager1.service \
      -t "$out/share/flea/services"
    substituteInPlace "$out/share/flea/services/org.freedesktop.impl.portal.desktop.flea.service" \
      --replace-fail "Exec=/usr/lib/flea/flea-portal" "Exec=$out/lib/flea/flea-portal"
    substituteInPlace "$out/share/flea/services/com.thisisgm.flea.FileManager1.service" \
      --replace-fail "Exec=/usr/lib/flea/flea-filemanager1" "Exec=$out/lib/flea/flea-filemanager1"

    ${lib.optionalString installDesktopServices ''
      install -Dm644 "$out/share/flea/services/flea.portal" \
        -t "$out/share/xdg-desktop-portal/portals"
      install -Dm644 \
        "$out/share/flea/services/org.freedesktop.impl.portal.desktop.flea.service" \
        "$out/share/flea/services/com.thisisgm.flea.FileManager1.service" \
        -t "$out/share/dbus-1/services"
    ''}

    install -Dm644 packaging/com.thisisgm.flea.desktop -t "$out/share/applications"
    substituteInPlace "$out/share/applications/com.thisisgm.flea.desktop" \
      --replace-fail "Exec=flea --gui" "Exec=$out/bin/flea --gui"
    install -Dm644 packaging/com.thisisgm.flea.metainfo.xml -t "$out/share/metainfo"
    install -Dm644 packaging/com.thisisgm.flea.svg packaging/com.thisisgm.flea-logo.svg \
      -t "$out/share/icons/hicolor/scalable/apps"
    install -Dm644 LICENSE THIRD-PARTY-LICENSES.txt -t "$out/share/licenses/flea"

    install -Dm644 ui/qmldir ui/*.qml ui/*.js -t "$out/share/flea/ui"
    install -Dm644 ui/js/*.js ui/js/*.mjs -t "$out/share/flea/ui/js"
    install -Dm644 ui/vendor/*.mjs -t "$out/share/flea/ui/vendor"
    install -Dm644 ui/vendor/LICENSES/* -t "$out/share/flea/ui/vendor/LICENSES"
    install -Dm644 ui/boot/shell.qml ui/boot/picker.qml ui/boot/fleatab.qml ui/boot/tabtearoff.qml \
      -t "$out/share/flea/ui/boot"
    install -Dm644 shelf/manifest.json shelf/README.md shelf/*.qml shelf/*.js \
      -t "$out/share/flea/shelf"

    sh packaging/install-bundled-plugins.sh examples/plugins "$out/share/flea/plugins"
    substituteInPlace "$out/share/flea/plugins/file-icons/plugin.py" "$out/share/flea/plugins"/*/bin/run \
      --replace-fail '#!/usr/bin/env python3' '#!${python3}/bin/python3'
    for catalog in i18n/*/flea.json; do
      install -Dm644 "$catalog" "$out/share/flea/$catalog"
    done

    install -Dm644 packaging/airdrop/flea-airdropd.service -t "$out/lib/systemd/system"
    install -Dm644 packaging/airdrop/com.thisisgm.flea.AirDrop.conf -t "$out/share/dbus-1/system.d"
    install -Dm644 packaging/airdrop/com.thisisgm.flea.AirDrop.service -t "$out/share/dbus-1/system-services"
    install -Dm644 packaging/airdrop/com.thisisgm.flea.airdrop.policy -t "$out/share/polkit-1/actions"
    install -Dm644 packaging/airdrop/10-flea-awdl0.link -t "$out/lib/systemd/network"
    install -Dm644 packaging/airdrop/90-flea-airdrop-unmanaged.conf -t "$out/lib/NetworkManager/conf.d"
    substituteInPlace \
      "$out/lib/systemd/system/flea-airdropd.service" \
      "$out/share/dbus-1/system-services/com.thisisgm.flea.AirDrop.service" \
      --replace-fail "/usr/lib/flea/flea-airdropd" "$out/lib/flea/flea-airdropd"
    substituteInPlace "$out/lib/systemd/system/flea-airdropd.service" \
      --replace-fail "PATH=/usr/sbin:/usr/bin:/sbin:/bin" \
        "PATH=${
          lib.makeBinPath [
            networkmanager
            hostapd
            iputils
            iproute2
            util-linux
          ]
        }"
    wrapProgram "$out/bin/flea-airdrop" --suffix PATH : "${lib.makeBinPath [ openssl ]}"

    for bin in flea flea-gui; do
      wrapProgram "$out/bin/$bin" \
        --suffix PATH : "${lib.makeBinPath runtimeTools}" \
        --suffix XDG_DATA_DIRS : "${shared-mime-info}/share:${hicolor-icon-theme}/share"
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [
    pythonEnv
    ffmpeg-headless
  ];

  installCheckPhase = ''
        runHook preInstallCheck

        printed="$("$out/bin/flea" --version)"
        if [ "$printed" != "${finalAttrs.version}" ]; then
          echo "flea --version expected ${finalAttrs.version}, got '$printed'" >&2
          exit 1
        fi
        test -x "$out/bin/flea-gui"
        test -x "$out/lib/flea/flea-airdropd"
        "$out/bin/flea-airdrop" --help
        grep -qxF "ExecStart=$out/lib/flea/flea-airdropd" "$out/lib/systemd/system/flea-airdropd.service"
        grep -qxF "Exec=$out/lib/flea/flea-airdropd" "$out/share/dbus-1/system-services/com.thisisgm.flea.AirDrop.service"

        test -f "$out/share/applications/com.thisisgm.flea.desktop"
        test -f "$out/share/metainfo/com.thisisgm.flea.metainfo.xml"
        test -f "$out/share/icons/hicolor/scalable/apps/com.thisisgm.flea.svg"
        test -f "$out/share/flea/services/flea.portal"
        test -f "$out/share/flea/services/org.freedesktop.impl.portal.desktop.flea.service"
        test -f "$out/share/flea/services/com.thisisgm.flea.FileManager1.service"

        ${lib.optionalString installDesktopServices ''
          test -f "$out/share/xdg-desktop-portal/portals/flea.portal"
          test -f "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.flea.service"
          test -f "$out/share/dbus-1/services/com.thisisgm.flea.FileManager1.service"
        ''}
        ${lib.optionalString (!installDesktopServices) ''
          test ! -e "$out/share/xdg-desktop-portal/portals/flea.portal"
          test ! -e "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.flea.service"
          test ! -e "$out/share/dbus-1/services/com.thisisgm.flea.FileManager1.service"
        ''}

        test -f "$out/share/licenses/flea/LICENSE"
        test -f "$out/share/licenses/flea/THIRD-PARTY-LICENSES.txt"
        test -f "$out/share/flea/i18n/en/flea.json"
        for plugin in file-icons google-drive; do
          manifest="$out/share/flea/plugins/$plugin/manifest.json"
          test -f "$manifest" && test ! -L "$manifest"
        done

        if grep -rn "/usr/lib/flea\|/usr/bin/flea" \
          "$out/share/applications/com.thisisgm.flea.desktop" \
          "$out/share/flea/services/org.freedesktop.impl.portal.desktop.flea.service" \
          "$out/share/flea/services/com.thisisgm.flea.FileManager1.service"; then
          echo "found unresolved /usr path in installed desktop or D-Bus file" >&2
          exit 1
        fi

        if grep -q "LD_LIBRARY_PATH" "$out/bin/flea" "$out/bin/flea-gui"; then
          echo "wrappers must not export LD_LIBRARY_PATH to child applications" >&2
          exit 1
        fi

        probe_video="$TMPDIR/probe.mp4"
        ffmpeg -hide_banner -loglevel error -f lavfi -i color=c=blue:s=64x64:d=0.5 -pix_fmt yuv420p "$probe_video"
        python3 - "$out/bin/.flea-wrapped" "$probe_video" <<'PY'
    import array, socket, struct, subprocess, sys, tempfile

    exe, video_path = sys.argv[1:3]

    def decode_video(sock, film_strip):
        reply_parent, reply_child = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        try:
            with open(video_path, "rb") as src, tempfile.TemporaryFile() as out:
                fds = array.array("i", [src.fileno(), out.fileno(), reply_child.fileno()])
                sock.sendmsg([struct.pack("<IB", 64, int(film_strip))], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, fds)])
                reply_child.close()
                reply_parent.settimeout(10.0)
                verdict = reply_parent.recv(1)
                if verdict != b"S":
                    sys.exit(f"thumb-worker film_strip={film_strip} verdict={verdict!r}, expected b'S'")
                out.seek(0)
                data = out.read()
                if not data.startswith(b"\x89PNG\r\n\x1a\n") or len(data) < 64:
                    sys.exit(f"thumb-worker film_strip={film_strip} produced invalid PNG ({len(data)} bytes)")
                return data
        finally:
            reply_parent.close()
            reply_child.close()

    for flag in ("--image-thumb-worker", "--thumb-worker"):
        parent, child = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        proc = None
        try:
            proc = subprocess.Popen([exe, flag], stdin=child.fileno(), env={}, close_fds=True)
            child.close()
            parent.settimeout(5.0)
            byte = parent.recv(1)
            if byte == b"L":
                sys.exit(f"{flag} returned NO_LIBRARY ('L') under cleared env")
            if byte not in (b"R", b"K"):
                sys.exit(f"{flag} returned unexpected handshake byte {byte!r}")
            if flag == "--thumb-worker" and byte == b"R":
                plain = decode_video(parent, False)
                strip = decode_video(parent, True)
                if plain == strip:
                    sys.exit("thumb-worker overlay_film_strip=1 produced identical PNG to overlay_film_strip=0")
        finally:
            parent.close()
            child.close()
            if proc is not None and proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=3.0)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()
    PY

        runHook postInstallCheck
  '';

  passthru = {
    inherit installDesktopServices;
  };

  meta = {
    description = "Fast, keyboard-first GUI and TUI file manager for Linux";
    homepage = "https://github.com/thisisgm/flea";
    changelog = "https://github.com/thisisgm/flea/releases/tag/v${finalAttrs.version}";
    license = [
      lib.licenses.mit
      lib.licenses.ofl
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "flea";
  };
})
