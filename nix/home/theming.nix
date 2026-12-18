# gsettings/dconf — la mitad del theming que NO puede vivir en un dotfile.
#
# dconf es una base de datos binaria en ~/.config/dconf/user, y es la fuente
# que consulta xdg-desktop-portal-gtk para responder al portal Settings
# (org.freedesktop.impl.portal.Settings). Es como se enteran del modo oscuro
# las apps GTK4/libadwaita y algunas Electron.
#
# En Plasma, kde-gtk-config mantiene estas mismas claves por su cuenta al
# cambiar algo en System Settings; declararlas aquí fija el punto de partida y
# limpia los valores Catppuccin que dejó la época de Hyprland (home-manager no
# borra claves, solo escribe las que declara). Tienen que coincidir con
# nix/home/plasma/default.nix.
#
# programs.dconf.enable está en nix/system/desktop.nix.
{ ... }:
{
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
