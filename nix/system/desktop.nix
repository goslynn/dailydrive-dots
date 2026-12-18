# Desktop: KDE Plasma 6 + SDDM, plus what any graphical session needs (GPU,
# fonts, dconf, zsh, browser policy).
#
# Only what has to exist at system level goes here. The rice itself —
# shortcuts, panel, Krohnkite, matugen, KDE fonts — belongs to home-manager
# and lives in nix/home/plasma/, declared with plasma-manager.
{ pkgs, ... }:
{
  # ── GPU ──────────────────────────────────────────────
  # hardware-configuration.nix leaves boot.initrd.kernelModules empty, so
  # amdgpu only loads in the normal boot stage, several seconds after
  # multi-user.target. Loading it from the initrd (early KMS) has /dev/dri
  # ready before the display manager starts, with no races for the GPU.
  boot.initrd.kernelModules = [ "amdgpu" ];

  # ── Plasma + login ───────────────────────────────────
  # The plasma6 module already brings kwallet + its PAM for SDDM, which is
  # the org.freedesktop.secrets provider, and xdg-desktop-portal-kde.
  services.desktopManager.plasma6.enable = true;
  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
    };
    defaultSession = "plasma";
  };

  # Out with what duplicates apps already here (sioyek, mpv/imv, ghostty,
  # yazi).
  #
  # Dolphin is not just redundant: it registers org.freedesktop.FileManager1
  # on D-Bus, which is the first thing Brave ("show in folder") and Plasma's
  # notifications try. While it exists it answers, and mimeapps.list is never
  # reached. Without it they fall back to xdg-open on the folder →
  # inode/directory=yazi.desktop.
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa
    okular
    gwenview
    konsole
    khelpcenter
    dolphin
  ];

  # ── File chooser: yazi ───────────────────────────────
  # xdg-desktop-portal-termfilechooser opens ghostty+yazi as the open/save
  # dialog (config in xdg-misc/.config/xdg-desktop-portal-termfilechooser).
  #
  # Its .portal file is only declared for wlroots and friends (UseIn= does not
  # include KDE), so it has to be requested by hand in kde-portals.conf. This
  # /etc/xdg file replaces the one plasma-workspace ships entirely, which is
  # why it repeats its keys.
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

  # yazi-wrapper.sh lives in share/xdg-desktop-portal-termfilechooser/, which
  # NixOS does not link into /run/current-system/sw by default; the config
  # calls it by that absolute path.
  environment.pathsToLink = [ "/share/xdg-desktop-portal-termfilechooser" ];

  # Make every app ask the portal instead of opening its own dialog:
  #   PLASMA_INTEGRATION_USE_PORTAL  Qt/KDE apps (otherwise native KFileDialog)
  #   GTK_USE_PORTAL                 GTK3 outside a sandbox
  #   GDK_DEBUG=portals              GTK4, which no longer reads GTK_USE_PORTAL
  # Brave/Chromium uses the portal on its own when running on Wayland.
  environment.sessionVariables = {
    # Without this nixpkgs' wrappers (obsidian, bruno…) start under
    # XWayland, and their file chooser goes through X11 instead of the
    # portal.
    NIXOS_OZONE_WL = "1";
    PLASMA_INTEGRATION_USE_PORTAL = "1";
    GTK_USE_PORTAL = "1";
    GDK_DEBUG = "portals";
  };

  # What the network, bluetooth, battery and power-profile applets use.
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  environment.systemPackages = with pkgs; [
    # The KWin script. It goes in the system profile so KWin finds it in
    # /run/current-system/sw/share/kwin/scripts; plasma-manager only enables
    # and configures it.
    #
    # Patch: the Floating layout toggles like Monocle. Stock, pressing Monocle
    # while in Monocle goes back to the previous layout, but Floating has no
    # way back. With this, the Floating shortcut (Meta+Shift+T, see
    # nix/home/plasma) is a tiling on/off switch. As Krohnkite keeps one
    # layout per desktop (layoutPerDesktop), the state belongs to each
    # desktop: whatever opens on or moves to a floating one floats, and
    # whatever goes to a tiling one is tiled.
    #
    # Second patch: Krohnkite publishes that state by marking the floating
    # desktop's name with a trailing U+200B (invisible). The panel's desktops
    # widget reads it from there for its tiling/floating icon.
    (kdePackages.krohnkite.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ../pkgs/krohnkite-floating-toggle.patch
        ../pkgs/krohnkite-desktop-mode.patch
      ];
    }))

    papirus-icon-theme

    # Material-shaped window decoration and Qt widget style (circular
    # buttons, rounded corners). It has to be in the system profile for KWin
    # and Qt to find its plugins; the configuration is in nix/home/plasma.
    klassy

    # GTK follows KDE's colours through Breeze-GTK (kde-gtk-config generates
    # ~/.config/gtk-{3,4}.0/colors.css from the active scheme), so matugen's
    # scheme reaches GTK apps on its own.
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
    nerd-fonts.caskaydia-cove # KDE's monospace (nix/home/plasma) and the terminal's
    noto-fonts
    noto-fonts-color-emoji

    # Material 3 typography: Google Sans Flex for the interface (titles,
    # menus, bars) and Roboto Flex for running text.
    (callPackage ../pkgs/google-sans-flex.nix { })
    roboto-flex
    # Material Symbols glyphs as a font, to use them in text (widgets,
    # starship…) through their ligature: "home", "wifi"…
    material-symbols
  ];

  # What apps asking for "sans-serif" get (web, documents, Electron). Noto
  # behind it covers the scripts Roboto Flex lacks.
  fonts.fontconfig.defaultFonts.sansSerif = [
    "Roboto Flex"
    "Noto Sans"
  ];

  # ── gsettings ────────────────────────────────────────
  # dconf is what xdg-desktop-portal-gtk reads and kde-gtk-config writes; the
  # values are in nix/home/theming.nix.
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
