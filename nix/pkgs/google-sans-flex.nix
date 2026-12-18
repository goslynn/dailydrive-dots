# Google Sans Flex: la tipografía de Material 3 Expressive, publicada con
# licencia OFL en google/fonts (no está en nixpkgs). Es una sola fuente
# variable (ejes ROND, opsz, slnt, wdth, wght) que expone instancias con
# nombre (Regular, Medium, Bold…), así que KDE y fontconfig la ven como una
# familia normal "Google Sans Flex" y la variante Medium se pide por peso.
#
# Fijada a un commit de google/fonts; para actualizar, cambia `rev` y los
# hashes (nix store prefetch-file --name GoogleSansFlex.ttf <url>).
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  rev = "fa826bb2a3e26df8c1bee99351fc0d039aeed7d2";
  base = "https://raw.githubusercontent.com/google/fonts/${rev}/ofl/googlesansflex";
in
stdenvNoCC.mkDerivation {
  pname = "google-sans-flex";
  version = "0-unstable-${builtins.substring 0 7 rev}";

  srcs = [
    (fetchurl {
      name = "GoogleSansFlex.ttf";
      url = "${base}/GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf";
      hash = "sha256-qax3B5iFfV6KxZPO1Csi5Ap8CM7Jgxn5Kw7Mwng6d7o=";
    })
    (fetchurl {
      name = "OFL.txt";
      url = "${base}/OFL.txt";
      hash = "sha256-/BPWn2PjbShLbjg9TRRj2K1ATwqgZeV8+WElLVEGMTc=";
    })
  ];

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    for s in $srcs; do
      case "$s" in
        *.ttf) install -Dm644 "$s" "$out/share/fonts/truetype/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf" ;;
        *OFL.txt) install -Dm644 "$s" "$out/share/doc/google-sans-flex/OFL.txt" ;;
      esac
    done
    runHook postInstall
  '';

  meta = {
    description = "Google Sans Flex variable font (official OFL release)";
    homepage = "https://fonts.google.com/specimen/Google+Sans+Flex";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
