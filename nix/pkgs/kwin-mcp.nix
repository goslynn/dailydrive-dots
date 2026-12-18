# kwin-mcp: MCP server for GUI automation on KDE Plasma 6 Wayland (not in
# nixpkgs). Its default mode is an isolated session — its own
# dbus-run-session + `kwin_wayland --virtual` — so an agent can launch and
# screenshot apps or plasmoids without touching the real desktop. Input goes
# through KWin's EIS interface (libei), structure through AT-SPI.
#
# Runtime pieces the Python code finds on its own, and how they get here:
#   Atspi-2.0 typelib              wrapGAppsNoGuiHook (GI_TYPELIB_PATH)
#   libei.so.1, libwayland-client  loaded by soname with ctypes →
#                                  LD_LIBRARY_PATH
#   dbus-run-session, dbus-send…   PATH (from pkgs.dbus)
#   kwin_wayland, spectacle        deliberately NOT bundled: the system's
#                                  Plasma provides them, and the session must
#                                  run the same KWin as the desktop.
{
  lib,
  python3Packages,
  fetchPypi,
  gobject-introspection,
  wrapGAppsNoGuiHook,
  at-spi2-core,
  glib,
  libei,
  wayland,
  dbus,
  wl-clipboard,
}:
python3Packages.buildPythonApplication rec {
  pname = "kwin-mcp";
  version = "0.12.0";
  pyproject = true;

  src = fetchPypi {
    pname = "kwin_mcp";
    inherit version;
    hash = "sha256-HL3EYeq5+Uc2NLGVTTGbZAoDTewDKEzu3f2uE6P8rrM=";
  };

  build-system = [ python3Packages.uv-build ];

  dependencies = with python3Packages; [
    mcp
    pygobject3
    dbus-python
    pillow
  ];

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsNoGuiHook
  ];

  buildInputs = [
    at-spi2-core
    glib
  ];

  # Python wrapping and GApps wrapping in one wrapper, not two.
  #
  # PYTHONPATH: the server runs its workers as `sys.executable -m
  # kwin_mcp.<module>`. Nix's wrapper puts the package on sys.path inside the
  # script only, so that bare interpreter would find nothing; exporting the
  # path makes the children inherit it.
  dontWrapGApps = true;
  preFixup = ''
    makeWrapperArgs+=(
      "''${gappsWrapperArgs[@]}"
      --prefix PYTHONPATH : "$out/${python3Packages.python.sitePackages}:${python3Packages.makePythonPath dependencies}"
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libei
          wayland
        ]
      }
      --suffix PATH : ${
        lib.makeBinPath [
          dbus
          wl-clipboard
        ]
      }
    )
  '';

  pythonImportsCheck = [ "kwin_mcp" ];

  meta = {
    description = "MCP server for KDE Plasma 6 Wayland GUI automation (virtual and live sessions)";
    homepage = "https://github.com/isac322/kwin-mcp";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "kwin-mcp";
  };
}
