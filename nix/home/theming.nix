# gsettings/dconf — the half of the theming that can NOT live in a dotfile.
#
# dconf is a binary database in ~/.config/dconf/user, and it is the source
# xdg-desktop-portal-gtk reads to answer the Settings portal
# (org.freedesktop.impl.portal.Settings). That is how GTK4/libadwaita and some
# Electron apps learn about dark mode.
#
# On Plasma, kde-gtk-config keeps these same keys by itself when something
# changes in System Settings; declaring them here sets the starting point and
# clears the Catppuccin values left from the Hyprland days (home-manager does
# not delete keys, it only writes the ones it declares). They must match
# nix/home/plasma/default.nix.
#
# programs.dconf.enable is in nix/system/desktop.nix.
_: {
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";

      gtk-theme = "Breeze";
      icon-theme = "Papirus-Dark";
      cursor-theme = "breeze_cursors";
      cursor-size = 24;

      font-name = "Google Sans Flex 11";
      document-font-name = "Roboto Flex 11";
      monospace-font-name = "CaskaydiaCove Nerd Font 11";
      font-antialiasing = "rgba";
      font-hinting = "slight";
    };
  };
}
