{
  lib,
  stdenv,
  appimageTools,
  fetchurl,
}:

let
  pname = "meiro";
  version = "0.9.3";

  platforms = {
    "x86_64-linux" = {
      arch = "amd64";
      hash = "sha256-Rg+uFEzsE98SrZvYFG71rbVbuLuI5Hw/FhyfPqsScfM=";
    };

    "aarch64-linux" = {
      arch = "arm64";
      hash = "sha256-2jrAZbMbrMxhP6aXYwx9fHntvo2xtiv6ueHRx13IhVc=";
    };
  };

  target =
    platforms.${stdenv.hostPlatform.system}
      or (throw "Unsupported platform: ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "https://github.com/elianiva/meiro/releases/download/desktop-v${version}/Meiro-${version}-linux-${target.arch}.AppImage";
    inherit (target) hash;
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };

in
appimageTools.wrapType2 {
  inherit pname version src;

  extraPkgs =
    pkgs: with pkgs; [
      gtk4
      webkitgtk_4_1
      libayatana-appindicator
    ];

  profile = ''
    export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
  '';

  extraInstallCommands =
    # bash
    ''
      desktopFile="$(find ${appimageContents} -type f -iname '*meiro*.desktop' -print -quit)"

      if [ -n "$desktopFile" ]; then
        install -Dm644 "$desktopFile" "$out/share/applications/${pname}.desktop"

        sed -i \
          -e 's|^Exec=.*|Exec=meiro|' \
          -e 's|^TryExec=.*|TryExec=meiro|' \
          "$out/share/applications/${pname}.desktop"
      else
        install -d "$out/share/applications"
        cat > "$out/share/applications/${pname}.desktop" <<'EOF'
      [Desktop Entry]
      Name=Meiro
      Comment=YouTube Music desktop client
      Exec=meiro
      Icon=meiro
      Terminal=false
      Type=Application
      Categories=AudioVideo;Audio;Player;
      EOF
      fi

      for directory in icons pixmaps; do
        if [ -d "${appimageContents}/usr/share/$directory" ]; then
          mkdir -p "$out/share/$directory"
          cp -a "${appimageContents}/usr/share/$directory/." "$out/share/$directory/"
        fi
      done

      if [ -f "${appimageContents}/.DirIcon" ]; then
        install -Dm644 "${appimageContents}/.DirIcon" \
          "$out/share/pixmaps/meiro.png"
      fi
    '';

  meta = {
    description = "Lightweight YouTube Music desktop client";
    homepage = "https://github.com/elianiva/meiro";
    license = lib.licenses.gpl3Only;
    platforms = builtins.attrNames platforms;
    mainProgram = pname;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
