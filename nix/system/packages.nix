# System-wide packages.
#
# The rule of thumb: this list is for things that must exist outside a user
# session — referenced by the display manager, by a systemd unit, or
# needed to repair a broken home-manager generation. Everything that is just
# "a tool vgonz uses" belongs in nix/home/packages.nix instead.
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    # Bootstrap / recovery: install.sh needs these before home-manager has
    # ever run, and they must survive a broken user generation.
    git
    curl
    wget
    stow # not used to deploy, but keeps the Arch-era workflow available

    # wl-copy/wl-paste: el portapapeles de nvim y de cualquier script en Wayland.
    wl-clipboard

    # Reproductor por defecto (xdg-misc/.config/mimeapps.list).
    mpv

    udisks2
  ];
}
