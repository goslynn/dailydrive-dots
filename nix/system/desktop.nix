# Escritorio: KDE Plasma 6 + SDDM, más lo que cualquier sesión gráfica
# necesita (GPU, fuentes, dconf, zsh, política del navegador).
#
# Aquí solo va lo que tiene que existir a nivel de sistema. El rice en sí —
# atajos, panel, Krohnkite, matugen, fuentes de KDE — es de home-manager y
# está en nix/home/plasma/, declarado con plasma-manager.
{ pkgs, ... }:
{
  # ── GPU ──────────────────────────────────────────────
  # hardware-configuration.nix deja boot.initrd.kernelModules vacío, así que
  # amdgpu solo carga en la fase normal de arranque, varios segundos después de
  # multi-user.target. Cargarlo desde el initrd (early KMS) deja /dev/dri listo
  # antes de que arranque el display manager, sin carreras con la GPU.
  boot.initrd.kernelModules = [ "amdgpu" ];

  # ── Plasma + login ───────────────────────────────────
  # El módulo de plasma6 ya trae kwallet + su PAM para SDDM, que es el
  # proveedor de org.freedesktop.secrets, y xdg-desktop-portal-kde.
  services.desktopManager.plasma6.enable = true;
  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
    };
    defaultSession = "plasma";
  };

  # Fuera lo que duplica apps que ya tienes (sioyek, mpv/imv, ghostty, yazi).
  #
  # Dolphin no solo sobra: registra org.freedesktop.FileManager1 en D-Bus, que
  # es lo primero que prueban Brave ("mostrar en carpeta") y las notificaciones
  # de Plasma. Mientras exista, contesta él y nunca se llega a mimeapps.list.
  # Sin él, caen a xdg-open sobre la carpeta → inode/directory=yazi.desktop.
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa
    okular
    gwenview
    konsole
    khelpcenter
    dolphin
  ];

  # ── Selector de archivos: yazi ───────────────────────
  # xdg-desktop-portal-termfilechooser abre ghostty+yazi como diálogo de
  # abrir/guardar (config en xdg-misc/.config/xdg-desktop-portal-termfilechooser).
  #
  # Su .portal solo se declara para wlroots y compañía (UseIn= no incluye KDE),
  # así que hay que pedirlo a mano en kde-portals.conf. Este fichero de /etc/xdg
  # sustituye entero al que trae plasma-workspace, por eso repite sus claves.
  xdg.portal = {
    extraPortals = [ pkgs.xdg-desktop-portal-termfilechooser ];
    config.kde = {
      default = [ "kde" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      "org.freedesktop.impl.portal.Settings" = [
        "kde"
        "gtk"
      ];
      "org.freedesktop.impl.portal.Secret" = [ "kwallet" ];
      "org.freedesktop.impl.portal.Notification" = [ "plasmanotify" ];
    };
  };

  # yazi-wrapper.sh vive en share/xdg-desktop-portal-termfilechooser/, que NixOS
  # no enlaza en /run/current-system/sw por defecto; la config lo llama por esa
  # ruta absoluta.
  environment.pathsToLink = [ "/share/xdg-desktop-portal-termfilechooser" ];

  # Que todas las apps pregunten al portal en vez de abrir su propio diálogo:
  #   PLASMA_INTEGRATION_USE_PORTAL  apps Qt/KDE (si no, KFileDialog nativo)
  #   GTK_USE_PORTAL                 GTK3 fuera de un sandbox
  #   GDK_DEBUG=portals              GTK4, que ya no lee GTK_USE_PORTAL
  # Brave/Chromium usa el portal por su cuenta cuando corre en Wayland.
  environment.sessionVariables = {
    # Sin esto los wrappers de nixpkgs (obsidian, bruno…) arrancan bajo
    # XWayland, y su selector de archivos va por X11 en vez del portal.
    NIXOS_OZONE_WL = "1";
    PLASMA_INTEGRATION_USE_PORTAL = "1";
    GTK_USE_PORTAL = "1";
    GDK_DEBUG = "portals";
  };

  # Lo que usan los applets de red, bluetooth, batería y perfiles de energía.
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  environment.systemPackages = with pkgs; [
    # El script KWin. Va en el perfil de sistema para que KWin lo encuentre en
    # /run/current-system/sw/share/kwin/scripts; plasma-manager solo lo
    # habilita y lo configura.
    #
    # Parche: el layout Floating alterna como Monocle. De serie, pulsar
    # Monocle estando en Monocle vuelve al layout anterior, pero Floating no
    # tiene vuelta. Con esto el atajo de Floating (Meta+Shift+T, ver
    # nix/home/plasma) es un interruptor tiling on/off. Como Krohnkite guarda
    # un layout por escritorio (layoutPerDesktop), el estado es de cada
    # escritorio: lo que se abre o se mueve a uno flotante flota, y lo que va a
    # uno con tiling se coloca en mosaico.
    #
    # Segundo parche: Krohnkite publica ese estado marcando el nombre del
    # escritorio flotante con un U+200B al final (invisible). El widget de
    # escritorios del panel lo lee de ahí para su icono tiling/floating.
    (kdePackages.krohnkite.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ../pkgs/krohnkite-floating-toggle.patch
        ../pkgs/krohnkite-desktop-mode.patch
      ];
    }))

    papirus-icon-theme

    # Decoración de ventana y estilo de widgets Qt con forma Material (botones
    # circulares, esquinas redondeadas). Tiene que estar en el perfil de
    # sistema para que KWin y Qt encuentren sus plugins; la configuración está
    # en nix/home/plasma.
    klassy

    # GTK sigue los colores de KDE a través de Breeze-GTK (kde-gtk-config
    # genera ~/.config/gtk-{3,4}.0/colors.css desde el esquema activo), así
    # que el esquema de matugen llega solo a las apps GTK.
    kdePackages.breeze-gtk

    matugen
  ];

  # ── Browser PDF policy ───────────────────────────────
  # mimeapps.list only governs what opens a PDF *file*; a PDF served over http
  # never reaches it, because Chromium's bundled PDF viewer claims the
  # navigation first. AlwaysOpenPdfExternally disables that viewer, so Brave
  # hands the file to the download flow and opening it goes through xdg-open →
  # application/pdf=sioyek.desktop.
  #
  # Path confirmed against the binary: brave-origin reads both
  # /etc/brave/policies and /etc/chromium/policies (`grep -a` on
  # opt/brave.com/*/brave).
  environment.etc."brave/policies/managed/pdf.json".text = builtins.toJSON {
    AlwaysOpenPdfExternally = true;
  };

  # ── Fonts ────────────────────────────────────────────
  # Exposes /run/current-system/sw/share/X11/fonts. Spotifast walks fixed font
  # directories instead of asking fontconfig, so without this it finds no CJK
  # fallback and draws kana/kanji as empty boxes.
  fonts.fontDir.enable = true;
  fonts.packages = with pkgs; [
    nerd-fonts.caskaydia-cove # monospace de KDE (nix/home/plasma) y de la terminal
    noto-fonts
    noto-fonts-color-emoji

    # Tipografía de Material 3: Google Sans Flex para la interfaz (títulos,
    # menús, barras) y Roboto Flex para el texto corrido.
    (callPackage ../pkgs/google-sans-flex.nix { })
    roboto-flex
    # Los glifos de Material Symbols como fuente, para usarlos en texto
    # (widgets, starship…) con su ligadura: "home", "wifi"…
    material-symbols
  ];

  # Lo que piden las apps que dicen "sans-serif" (web, documentos, Electron).
  # Noto detrás cubre los alfabetos que Roboto Flex no trae.
  fonts.fontconfig.defaultFonts.sansSerif = [
    "Roboto Flex"
    "Noto Sans"
  ];

  # ── gsettings ────────────────────────────────────────
  # dconf es lo que lee xdg-desktop-portal-gtk y kde-gtk-config escribe; los
  # valores están en nix/home/theming.nix.
  programs.dconf.enable = true;

  # ── Shell ────────────────────────────────────────────
  programs.zsh = {
    enable = true;

    # Replaces the hand-installed /etc/zsh/zshenv from the Arch setup
    # (zsh/etc/zsh/zshenv in this repo). shellInit lands in /etc/zshenv, which
    # zsh reads before anything under $ZDOTDIR.
    shellInit = ''
      if [[ -z "$XDG_CONFIG_HOME" ]]; then
        export XDG_CONFIG_HOME="$HOME/.config"
      fi

      if [[ -d "$XDG_CONFIG_HOME/zsh" ]]; then
        export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
      fi
    '';

    # Keep the fpath wiring and nix-zsh-completions, but let our own .zshrc run
    # compinit — it uses a custom dump path under $XDG_CACHE_HOME.
    enableCompletion = true;
    enableGlobalCompInit = false;

    # starship owns the prompt (zsh/prompt.zsh).
    promptInit = "";
  };
}
