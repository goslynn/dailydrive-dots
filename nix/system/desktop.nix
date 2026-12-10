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

  # Fuera lo que duplica apps que ya tienes (sioyek, mpv/imv, ghostty).
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa
    okular
    gwenview
    konsole
    khelpcenter
  ];

  # Lo que usan los applets de red, bluetooth, batería y perfiles de energía.
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # Sin esto los wrappers de nixpkgs (obsidian, bruno…) arrancan bajo XWayland.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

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
    (kdePackages.krohnkite.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../pkgs/krohnkite-floating-toggle.patch ];
    }))

    papirus-icon-theme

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
    (callPackage ../pkgs/google-sans.nix { }) # fuente general de KDE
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
