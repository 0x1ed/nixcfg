{
  alsa-lib,
  autoPatchelfHook,
  cups,
  dbus,
  fetchurl,
  file,
  fontconfig,
  glib,
  gtk3,
  lcms2,
  lib,
  libglvnd,
  libXtst,
  libxinerama,
  libxrandr,
  makeDesktopItem,
  makeWrapper,
  stdenv,
  symlinkJoin,
  udev,
}:

let
  version = "3.15.0";

  sources = {
    "x86_64-linux" = {
      arch = "x86_64";
      hash = "sha256-HqqZz6j3MfnPxbAzG6WJfID8WTYu81TgZR6W3FLwBbs=";
    };
    "aarch64-linux" = {
      arch = "aarch64";
      hash = "sha256-/hdO2peK2RZ87xj0pOwhtYFh7ohoWLvm7YBr+pGS0Dw=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "Keyguard is not supported on ${stdenv.hostPlatform.system}");

  app = stdenv.mkDerivation {
    pname = "keyguard";
    inherit version;

    src = fetchurl {
      url = "https://github.com/AChep/keyguard-app/releases/download/r20261217/Keyguard-${version}-linux-${source.arch}.tar.gz";
      inherit (source) hash;
    };

    dontUnpack = true;

    nativeBuildInputs = [
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = [
      alsa-lib
      cups
      dbus
      file
      fontconfig
      glib
      gtk3
      lcms2
      libglvnd
      libXtst
      libxinerama
      libxrandr
      udev
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      tar -xzf $src -C $out --strip-components=1

      makeWrapper $out/bin/Keyguard $out/bin/keyguard \
        --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ dbus ]}"

      runHook postInstall
    '';

    meta = {
      description = "Bitwarden-compatible password manager";
      homepage = "https://keyguard.dev/";
      license = lib.licenses.unfree;
      platforms = builtins.attrNames sources;
      mainProgram = "keyguard";
    };
  };

  desktop = makeDesktopItem {
    name = "keyguard";
    desktopName = "Keyguard";
    exec = "keyguard";
    icon = "dialog-password";
    categories = [
      "Utility"
      "Security"
    ];
  };
in
symlinkJoin {
  name = "keyguard-${version}";
  paths = [
    app
    desktop
  ];
}
