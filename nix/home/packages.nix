# User packages. Anything referenced by a config in this repo should be here
# (or in nix/system/packages.nix when it must exist outside the session).
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # ── CLI, referenced by zsh/aliases.zsh and zsh/fzf.zsh ──
    eza # ls/ll/la/tree
    bat # cat, and MANPAGER in .zshenv
    ripgrep # grep
    fd # FZF_DEFAULT_COMMAND
    fzf # Ctrl+F widget; .zshrc sources `fzf --zsh`
    zoxide # eval'd in .zshrc
    starship # zsh/prompt.zsh
    jq
    zip
    unzip
    openssl
    fastfetch

    # ── Terminal ──
    # Config in ghostty/.config/ghostty (no decoration, translucent background).
    ghostty

    # Terminal multiplexer for agents (Claude Code and friends).
    herdr

    # ── TUI apps with configs in this repo ──
    yazi
    btop
    micro # fallback editor; EDITOR/VISUAL is nvim now

    # ── Neovim (LazyVim, config in nvim/.config/nvim) ──
    # Only the editor and what LazyVim shells out to come from Nix. LSPs,
    # DAPs, linters and formatters are installed by Mason into
    # ~/.local/share/nvim/mason and run through nix-ld (nix/system/gaming.nix);
    # anything that breaks there moves here instead (see
    # nvim/.config/nvim/lua/plugins/nix.lua for which ones and why).
    # ripgrep, fd, fzf, lazygit, gcc, node, python3, go, jdk are already
    # listed elsewhere in this file and are all used by it too.
    neovim
    tree-sitter # nvim-treesitter (main branch) compiles parsers with this CLI
    nixfmt # conform's formatter for lang.nix
    statix # nvim-lint's linter for lang.nix
    marksman # markdown LSP; Mason's .NET build needs libicu
    trash-cli # snacks explorer moves deletes to the trash instead of rm

    # PDF viewer, wrapped for HiDPI under XWayland.
    (callPackage ../pkgs/sioyek-hidpi.nix { })

    # Image viewer — native Wayland window, keyboard-driven, mpv-style.
    imv

    # ── Browser (Meta+B, nix/home/plasma) ──
    #
    # commandLineArgs, not brave-origin-flags.conf. Reading
    # ~/.config/<name>-flags.conf is an *Arch packaging patch*, not upstream
    # Chromium behaviour — `grep -a flags.conf` on the nixpkgs wrapper comes
    # back empty, so that file (still linked by nix/home/dotfiles.nix, and
    # still live on the master/Arch branch) is inert here. nixpkgs threads
    # commandLineArgs through makeWrapper's --add-flags instead, so these apply
    # no matter how Brave is launched, including from the .desktop entry.
    #
    # WebRTCPipeWireCapturer is what routes getDisplayMedia() through the
    # ScreenCast portal (xdg-desktop-portal-kde) rather than through an X11
    # capture path. Recent Chromium enables it by default under Wayland;
    # naming it explicitly keeps that from silently regressing.
    #
    # The wrapper already appends --ozone-platform-hint=auto, which is why
    # Brave is a native Wayland client despite the flags file never being read.
    #
    # --password-store=kwallet6 pins where Brave keeps its master key
    # ("Brave Safe Storage", which encrypts passwords, cookies and cards).
    # Without it Brave picks one from XDG_CURRENT_DESKTOP: moving from
    # Hyprland (gnome-keyring) to Plasma (KWallet) it created a new key, could
    # not read anything from before and wiped the cookies. Pinned, a desktop
    # change no longer moves it to another keyring.
    (brave-origin.override {
      commandLineArgs = "--enable-features=WebRTCPipeWireCapturer --password-store=kwallet6";
    })
    chromium

    # ── Dev toolchain ──
    jdk
    maven
    gradle
    nodejs
    python3
    go
    pnpm
    fnm
    # claude-code: installed by programs.claude-code (claude.nix)

    # ── Ricing verification (.claude/skills in this repo) ──
    nvd # what a build changes vs. the running generation
    kdotool # list/query KWin windows from a shell (no input injection)
    imagemagick # shrink screenshots before an agent reads them
    kdePackages.plasma-sdk # plasmoidviewer: run a plasmoid outside the panel
    kdePackages.ksshaskpass # sudo -A password dialog, fallback to run0
    github-cli
    lazygit
    zed-editor-fhs
    awscli2

    # ── C/C++ toolchain ──
    # gnumake is the piece that actually runs a Makefile; cmake only writes
    # one. Do NOT add pkgs.clang beside gcc — both ship bin/cc and bin/c++ and
    # home-manager aborts on the collision. clang-tools is the tooling half
    # (clangd, clang-format, clang-tidy) with no compiler drivers, so it fits.
    gcc
    gnumake
    cmake
    ninja # cmake -G Ninja; the backend most upstreams assume now
    pkg-config # every autotools/cmake dependency lookup expects it on PATH
    gdb
    clang-tools # clangd LSP + clang-format
    # `bear -- make` writes the compile_commands.json that clangd needs to
    # understand a plain Makefile project (cmake emits one on its own).
    bear

    # ── Containers ──
    # The docker CLI and daemon come from virtualisation.docker in
    # nix/system/services.nix, not from here.
    lazydocker

    # Nix LSP for nvim (nvim/.config/nvim/lua/plugins/nix.lua): evaluates
    # this flake for option completion, unlike nil.
    nixd

    # Tools
    obsidian
    localsend
    bruno
    # nixpkgs' bruno-cli lags the app (still 1.16.0 under the v4.0.0 tag);
    # this builds npm's @usebruno/cli directly instead. See nix/pkgs/bruno-cli.nix.
    (callPackage ../pkgs/bruno-cli.nix { })

    # general software
    (callPackage ../pkgs/spotifast.nix { })
    libreoffice-fresh
    zapzap
    qbittorrent

    # ── Gaming ──
    # Steam, gamemode, nix-ld, 32-bit graphics, and the nixpkgs-pinned
    # proton-ge-bin floor come from nix/system/gaming.nix (they need to exist
    # outside the user session). RetroArch here brings the frontend only —
    # cores are fetched through its own online updater at first run, not
    # packaged individually here.
    retroarch

    # Fetches specific GE-Proton/Wine-GE builds straight from upstream into
    # ~/.steam/root/compatibilitytools.d, for when the proton-ge-bin pinned
    # by flake.lock is a version too old for a given game. Steam picks up
    # anything dropped there without needing a rebuild.
    protonup-qt
  ];

  # JDKs at fixed paths for Neovim's jdtls (nvim/.config/nvim/lua/plugins/java.lua).
  # Current jdtls refuses to *run* on anything older than Java 25 (its OSGi
  # bundles require osgi.ee JavaSE-25), while projects keep building with the
  # `jdk` above. Linking them here instead of adding jdk25 to home.packages
  # avoids two bin/java on PATH, and gives jdtls's java.configuration.runtimes
  # paths that survive a garbage collection.
  xdg.dataFile."jdks/21".source = pkgs.jdk21.home; # the real JAVA_HOME, lib/openjdk
  xdg.dataFile."jdks/25".source = pkgs.jdk25.home;

  # yazi's mount plugin (bound to `M` in yazi/keymap.toml) is vendored in the
  # repo under yazi/.config/yazi/plugins/mount.yazi and reaches yazi through
  # the directory symlink, so pkgs.yaziPlugins.mount is not wired in here —
  # having both would be two copies of the same plugin.
}
