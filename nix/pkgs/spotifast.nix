# Spotifast, a native Rust (librespot + egui) Spotify client. Not in nixpkgs,
# so this wraps the upstream x86_64 AppImage. Needs a Premium account.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "spotifast";
  version = "0.17.2";
  src = fetchurl {
    url = "https://github.com/crmne/spotifast/releases/download/v${version}/spotifast-${version}-x86_64.AppImage";
    hash = "sha256-ZEP4HCDvjV7BqjqDcG0y3MMdQyxEiezxUAwj7q6fPZI=";
  };
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${contents}/*.desktop -t $out/share/applications
    cp -r ${contents}/usr/share/icons $out/share/ 2>/dev/null || true
  '';

  meta = {
    description = "Native Spotify client written in Rust";
    homepage = "https://github.com/crmne/spotifast";
    license = lib.licenses.mit;
    mainProgram = "spotifast";
    platforms = [ "x86_64-linux" ];
  };
}
