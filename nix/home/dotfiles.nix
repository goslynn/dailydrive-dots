# Dotfile deployment — the Nix equivalent of the stow flow on master.
#
# Why mkOutOfStoreSymlink instead of letting Nix own the file contents: some
# of these apps write back into their own config at runtime — btop rewrites
# btop.conf (save_config_on_exit = true), lazy.nvim rewrites lazy-lock.json,
# :LazyExtras rewrites lazyvim.json. A read-only /nix/store symlink makes every
# one of those writes fail.
#
# mkOutOfStoreSymlink points at the working tree instead, so the targets stay
# writable and those writes land inside the repo, where `git status` shows
# them. The trade-off is that ~/.dotfiles must exist for the session to be
# complete; install.sh clones it before the first switch.
#
# Colour themes for btop, yazi and starship are not here: matugen renders them
# from the wallpaper (nix/home/plasma/matugen/, run by `rice-theme`). The btop
# and yazi ones are written through these links into the repo and gitignored.
{ config, ... }:
let
  dots = "${config.home.homeDirectory}/.dotfiles";
  link = path: config.lib.file.mkOutOfStoreSymlink "${dots}/${path}";
in
{
  # yazi's own .desktop entry declares Terminal=true and Exec=yazi %f, which
  # depends on whoever launches it honouring the Terminal= key. NixOS's
  # xdg-open (xdg-utils) doesn't — it just execs `yazi <path>` with no TTY, so
  # "open containing folder" from Brave silently does nothing. This entry
  # embeds the terminal in Exec instead, the same command as Meta+F.
  xdg.desktopEntries.yazi = {
    name = "Yazi File Manager";
    comment = "Blazing fast terminal file manager written in Rust, based on async I/O";
    icon = "yazi";
    exec = "ghostty -e yazi %f";
    terminal = false;
    mimeType = [ "inode/directory" ];
    categories = [
      "System"
      "FileManager"
      "FileTools"
      "ConsoleOnly"
    ];
  };

  xdg.configFile = {
    # These fold at directory level, exactly as stow did.
    "btop".source = link "btop/.config/btop";
    "yazi".source = link "yazi/.config/yazi";
    "zsh".source = link "zsh/.config/zsh";
    "git".source = link "git/.config/git";
    "mpv".source = link "mpv/.config/mpv";
    "sioyek".source = link "sioyek/.config/sioyek";
    "ghostty".source = link "ghostty/.config/ghostty";

    # Cómo lanza termfilechooser ghostty+yazi como selector de archivos. Qué
    # backend atiende el FileChooser se decide en nix/system/desktop.nix.
    "xdg-desktop-portal-termfilechooser".source =
      link "xdg-misc/.config/xdg-desktop-portal-termfilechooser";

    # Neovim (LazyVim). Must be writable for the same reason as above:
    # lazy.nvim rewrites lazy-lock.json on every :Lazy update and :LazyExtras
    # rewrites lazyvim.json — both are meant to be committed. Plugins, Mason
    # tools and treesitter parsers live in ~/.local/share/nvim, not here.
    "nvim".source = link "nvim/.config/nvim";

    # Single files.
    # starship.toml is NOT linked: the whole file is a matugen template
    # (nix/home/plasma/matugen/starship.toml) rendered to a real file.
    "mimeapps.list".source = link "xdg-misc/.config/mimeapps.list";
    "brave-origin-flags.conf".source = link "brave-origin/.config/brave-origin-flags.conf";
  };

  # ~/.local/bin — appimage-install.
  home.file.".local/bin".source = link "scripts/.local/bin";
}
