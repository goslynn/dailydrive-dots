# The rice: KDE Plasma 6 with
#
#   Krohnkite      dynamic tiling, toggled per desktop with Meta+Shift+T
#   matugen        Material 3 colours derived from the wallpaper, one source
#                  for KDE (Qt), GTK (through Breeze-GTK), btop, yazi and starship
#   Material 3     Google Sans Flex + Roboto Flex, and Klassy for
#                  M3-shaped decorations and widgets
#   plasma-manager all of the above declared here instead of clicked in
#                  System Settings
#
# The system side (Plasma, SDDM, the Krohnkite package) is in
# nix/system/desktop.nix.
#
# How colour flows:
#
#   wallpaper ──matugen──┬─▶ ~/.local/share/color-schemes/Matugen.colors
#                        │       └─ plasma-apply-colorscheme ─▶ Qt/KDE
#                        │            └─ kde-gtk-config ─▶ gtk-{3,4}.0/colors.css ─▶ GTK
#                        ├─▶ ~/.config/btop/themes/matugen.theme
#                        ├─▶ ~/.config/yazi/flavors/matugen.yazi/
#                        └─▶ ~/.config/starship.toml (the whole config is a template)
#
# The templates are in ./matugen/ and are read from ~/.dotfiles, not from the
# store: editing one and running `rice-theme` is enough, no rebuild. btop and
# yazi get their output written through the link into the repo; those
# generated files are in .gitignore.
#
# `rice-theme` walks that path and also sets the background.
# `rice-theme <image>` changes the wallpaper for good: it applies background
# and colours at once and leaves ~/.local/state/rice/wallpaper (a link)
# pointing at the image. On every login `rice-theme` with no arguments
# re-applies whatever that link says. `wallpaper` (below) is only the
# starting value, while the link does not exist (fresh install) or points at
# a deleted image.
#
# Meta+Shift+D opens `rice-wallpaper`: yazi in ~/Pictures/Wallpapers, Enter
# on an image = `rice-theme <image>`.
#
# The background is NOT declared in programs.plasma.workspace.wallpaper:
# plasma-manager would re-apply it whenever the config changes and override
# the choice.
{
  config,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  templates = "${home}/.dotfiles/nix/home/plasma/matugen";

  # Paths outside the store on purpose: it's your gallery, not something to
  # version.
  wallpapers = "${home}/Pictures/Wallpapers";
  # The starting one; the current one is whatever the state link points at.
  wallpaper = "${wallpapers}/import-3140ae9d-738e-4168-a050-52832d666ecc.png";
  # State, not config: rice-theme writes it, not Nix.
  currentWallpaper = "${config.xdg.stateHome}/rice/wallpaper";

  # Material 3 "content": follows the image's dominant colour closely.
  matugenArgs = "-m dark -t scheme-content";

  seeds = import ./matugen/seeds.nix;

  matugenConfig = (pkgs.formats.toml { }).generate "matugen-config.toml" {
    config = {
      fallback_color = seeds.fallback;
      custom_colors = seeds.custom;
    };

    templates = {
      kde = {
        input_path = "${templates}/Matugen.colors";
        output_path = "${config.xdg.dataHome}/color-schemes/Matugen.colors";
      };
      btop = {
        input_path = "${templates}/btop.theme";
        output_path = "${config.xdg.configHome}/btop/themes/matugen.theme";
      };
      yazi-flavor = {
        input_path = "${templates}/yazi-flavor.toml";
        output_path = "${config.xdg.configHome}/yazi/flavors/matugen.yazi/flavor.toml";
      };
      yazi-tmtheme = {
        input_path = "${templates}/yazi-tmtheme.xml";
        output_path = "${config.xdg.configHome}/yazi/flavors/matugen.yazi/tmtheme.xml";
      };
      # Output to a real file: ~/.config/starship.toml is no longer a link
      # (see ../dotfiles.nix). If it were, matugen would write through it.
      starship = {
        input_path = "${templates}/starship.toml";
        output_path = "${config.xdg.configHome}/starship.toml";
      };
    };
  };

  rice-theme = pkgs.writeShellApplication {
    name = "rice-theme";
    runtimeInputs = with pkgs; [
      matugen
      coreutils
      file
      kdePackages.kconfig # kreadconfig6
      kdePackages.plasma-workspace # plasma-apply-colorscheme / -wallpaperimage
    ];
    text = ''
      statelink="${currentWallpaper}"

      if [ "$#" -gt 0 ]; then
        # Absolute, resolved path: the link has to work from any directory,
        # and Plasma only changes the background when the URL changes.
        wall="$(realpath -e -- "$1")"
        case "$(file -b -L --mime-type -- "$wall")" in
          image/*) ;;
          *)
            echo "rice-theme: $wall is not an image" >&2
            exit 1
            ;;
        esac
      elif [ -r "$statelink" ]; then
        wall="$(realpath -e -- "$statelink")"
      else
        wall="${wallpaper}"
      fi

      scheme="${config.xdg.dataHome}/color-schemes/Matugen.colors"

      before="$(sha256sum "$scheme" 2>/dev/null || true)"

      if [ -r "$wall" ]; then
        # --source-color-index: without it matugen 4 asks on the terminal when
        # the image has several candidates, and autostart has no terminal.
        matugen image "$wall" -c ${matugenConfig} ${matugenArgs} --source-color-index 0 -q
      else
        echo "rice-theme: cannot find $wall, using the fallback colour" >&2
        matugen color hex "${seeds.fallback}" -c ${matugenConfig} ${matugenArgs} -q
      fi

      after="$(sha256sum "$scheme")"
      current="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme || true)"

      # plasma-apply-colorscheme does not reload a scheme that is already
      # active even if the file changed ("already set"). Going through another
      # one forces it; only done when something really changed, so it doesn't
      # flicker on every login.
      if [ "$before" != "$after" ] || [ "$current" != Matugen ]; then
        if [ "$current" = Matugen ]; then
          plasma-apply-colorscheme BreezeDark >/dev/null
        fi
        plasma-apply-colorscheme Matugen
      fi

      if [ -r "$wall" ]; then
        # Always, on login too: this is what owns the background. With the
        # same image already set, Plasma does nothing visible.
        plasma-apply-wallpaperimage "$wall" >/dev/null
      fi

      # Saved last: only if everything above went well.
      if [ "$#" -gt 0 ]; then
        mkdir -p "$(dirname -- "$statelink")"
        ln -sfn -- "$wall" "$statelink"
      fi
    '';
  };

  # Picker: yazi as a dialog. It runs inside the terminal, so it doesn't
  # matter whether ghostty reuses an instance. q without picking = cancel.
  rice-wallpaper = pkgs.writeShellApplication {
    name = "rice-wallpaper";
    runtimeInputs = with pkgs; [
      yazi
      coreutils
      file
      rice-theme
    ];
    text = ''
      dir="''${1:-${wallpapers}}"
      pick="$(mktemp)"
      trap 'rm -f "$pick"' EXIT

      while :; do
        : >"$pick"
        # --chooser-file: Enter on a file writes its path and quits; on a
        # directory, enters it.
        yazi --chooser-file="$pick" "$dir"
        [ -s "$pick" ] || exit 0

        wall="$(head -n 1 "$pick")"
        case "$(file -b -L --mime-type -- "$wall")" in
          image/*) break ;;
        esac
        dir="$(dirname -- "$wall")"
        printf '\n  %s is not an image. Enter to go back.' "$(basename -- "$wall")"
        read -r _ || true
      done

      if ! rice-theme "$wall"; then
        printf '\n  rice-theme failed. Enter to close.'
        read -r _ || true
        exit 1
      fi
    '';
  };

  # Screenshots. Spectacle in background mode (-b -n: no window, no
  # notification) saves to ~/Pictures/Screenshots; wl-copy puts it on the
  # clipboard, because Spectacle's -c does not copy when -o is also given.
  #
  #   rice-shot full     whole screen
  #   rice-shot region   rectangular region
  #   rice-shot edit     region, then opens Spectacle's editor on the
  #                      already saved file
  #
  # Esc during region selection = nothing is saved or copied.
  rice-shot = pkgs.writeShellApplication {
    name = "rice-shot";
    runtimeInputs = with pkgs; [
      kdePackages.spectacle
      wl-clipboard
      xdg-user-dirs
      coreutils
    ];
    text = ''
      mode="''${1:-full}"
      case "$mode" in
        full) area=-f ;;
        region | edit) area=-r ;;
        *)
          echo "usage: rice-shot [full|region|edit]" >&2
          exit 2
          ;;
      esac

      dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Screenshots"
      mkdir -p "$dir"
      shot="$dir/Screenshot_$(date +%Y%m%d_%H%M%S).png"

      spectacle -b -n "$area" -o "$shot"
      [ -s "$shot" ] || exit 0

      wl-copy --type image/png <"$shot"

      if [ "$mode" = edit ]; then
        exec spectacle -E "$shot"
      fi
    '';
  };

  # A class of its own for the picker window: Krohnkite leaves it floating
  # (ignoreClass, below) and Klassy's "ghostty" exception still matches it.
  # --gtk-single-instance=false because an instance already running ignores
  # --class.
  wallpickerClass = "org.dotfiles.ghostty.wallpicker";

in
{
  home.packages = [
    rice-theme
    rice-wallpaper
    rice-shot
  ];

  # Plasma looks for user plasmoids here; the Id in metadata.json must match
  # the directory name.
  xdg.dataFile."plasma/plasmoids/org.dotfiles.workspaces".source = ./workspaces;

  # KWin script for Meta+Shift+N (move the window and follow it). As above,
  # the directory is named after the Id in its metadata.json.
  xdg.dataFile."kwin/scripts/followtodesktop".source = ./follow-to-desktop;

  programs.plasma = {
    enable = true;

    workspace = {
      # "default" is Breeze, the Plasma style that paints itself with the
      # active colour scheme — so the panel comes out of matugen too.
      # (breeze-dark carries fixed colours of its own.)
      theme = "default";
      iconTheme = "Papirus-Dark";
      widgetStyle = "Klassy";
      windowDecorations = {
        library = "org.kde.klassy";
        theme = "Klassy";
      };
      cursor = {
        theme = "breeze_cursors";
        size = 24;
      };
      # wallpaper is NOT declared: rice-theme sets it (see above).
      # colorScheme is NOT declared: rice-theme applies it, as it is the one
      # that knows when a reload has to be forced.
    };

    # Material 3 split: Google Sans Flex for the interface, Roboto Flex for
    # small text (and as fontconfig's sans-serif, in nix/system/desktop.nix).
    # Window titles are Medium (500), the weight of "title" in M3's type
    # scale.
    fonts = {
      general = {
        family = "Google Sans Flex";
        pointSize = 11;
      };
      fixedWidth = {
        family = "CaskaydiaCove Nerd Font";
        pointSize = 11;
      };
      small = {
        family = "Roboto Flex";
        pointSize = 9;
      };
      toolbar = {
        family = "Google Sans Flex";
        pointSize = 10;
      };
      menu = {
        family = "Google Sans Flex";
        pointSize = 10;
      };
      windowTitle = {
        family = "Google Sans Flex";
        pointSize = 10;
        weight = "medium";
      };
    };

    # us ⇄ es with Meta+Shift+Space (below).
    input.keyboard.layouts = [
      { layout = "us"; }
      { layout = "es"; }
    ];

    # Natural scrolling (as on a phone: you drag the content). KWin stores it
    # per device, so it goes with the device's name and IDs
    # (/proc/bus/input/devices).
    input.touchpads = [
      {
        name = "ELAN06FA:00 04F3:3293 Touchpad";
        vendorId = "04f3";
        productId = "3293";
        naturalScroll = true;
      }
    ];

    panels = [
      {
        location = "top";
        height = 40;
        # Always fixed. A floating Plasma 6 panel "docks" to the edge (loses
        # margins and rounding) when a window touches it, so with tiling it
        # would come and go depending on the desktop.
        floating = false;
        widgets = [
          {
            kickoff = {
              icon = "nix-snowflake-white";
              sortAlphabetically = true;
            };
          }
          # Dots per desktop (./workspaces, installed below).
          "org.dotfiles.workspaces"
          {
            iconTasks = {
              launchers = [ ];
              # No fill: if it takes the free space, the spacers have no room
              # and the clock stops being centred.
              appearance.fill = false;
            };
          }
          # Two expanding spacers: Plasma splits between them so whatever sits
          # in the middle lands at the exact centre of the panel, not the
          # centre of the gap.
          { panelSpacer.expanding = true; }
          {
            digitalClock = {
              time.format = "24h";
              # Plasma leaves exactly one space between date and time, so the
              # literal " -" in the format reads "10/12/2026 - 14:30".
              date.format.custom = "dd/MM/yyyy' -'";
              # Date on the left and time on the right, on a single line.
              date.position = "besideTime";
              # With a fixed font the clock stops stretching to the panel's
              # full height (~19 pt in a 40 px one); 16 pt shrinks it a bit.
              # weight is on the Qt 6 scale (400 = Regular); the module's
              # default (50) comes out hairline thin.
              font = {
                family = "Google Sans Flex";
                weight = 400;
                size = 16;
              };
            };
          }
          { panelSpacer.expanding = true; }
          {
            # reverseIconOrder mirrors the whole tray: the hidden-icons arrow
            # becomes the first one on the left (and the icon order flips with
            # it; there is no option for the arrow alone).
            name = "org.kde.plasma.systemtray";
            config.General.reverseIconOrder = true;
          }
        ];
      }
    ];

    # ── Power ──────────────────────────────────────────
    # Never turn the screen off or suspend/hibernate on idle, not even when
    # locked: -2 in TurnOffDisplayIdleTimeoutWhenLocked = "same as unlocked"
    # (without it, KDE turns the screen off 60 s after locking).
    # plasma-manager rejects it together with "never", so it is set by hand
    # below.
    #
    # Locking: kscreenlocker has a single timeout, not one per power source,
    # so it is 30 min on both. I/O and agents do not count as activity.
    kscreenlocker = {
      autoLock = true;
      timeout = 30;
    };

    # Lid: suspend, unless an external monitor is connected (then it does
    # nothing and the picture stays on HDMI).
    powerdevil = {
      batteryLevels.lowLevel = 20;

      AC = {
        powerProfile = "performance";
        dimDisplay.enable = false;
        turnOffDisplay.idleTimeout = "never";
        autoSuspend.action = "nothing";
        whenLaptopLidClosed = "sleep";
        inhibitLidActionWhenExternalMonitorConnected = true;
      };
      # LowBattery is the profile KDE switches to below lowLevel: same as
      # Battery but power-saving.
      battery = {
        powerProfile = "balanced";
        dimDisplay.idleTimeout = 300;
        turnOffDisplay.idleTimeout = "never";
        autoSuspend.action = "nothing";
        whenLaptopLidClosed = "sleep";
        inhibitLidActionWhenExternalMonitorConnected = true;
      };
      lowBattery = {
        powerProfile = "powerSaving";
        dimDisplay.idleTimeout = 300;
        turnOffDisplay.idleTimeout = "never";
        autoSuspend.action = "nothing";
        whenLaptopLidClosed = "sleep";
        inhibitLidActionWhenExternalMonitorConnected = true;
      };
    };

    configFile.powerdevilrc = {
      "AC/Display".TurnOffDisplayIdleTimeoutWhenLockedSec = -2;
      "Battery/Display".TurnOffDisplayIdleTimeoutWhenLockedSec = -2;
      "LowBattery/Display".TurnOffDisplayIdleTimeoutWhenLockedSec = -2;
    };

    kwin = {
      virtualDesktops = {
        number = 5;
        rows = 1;
      };
      # Under tiling the window border is redundant; Krohnkite adds its gaps.
      borderlessMaximizedWindows = true;
    };

    # KDE's default terminal: the one Dolphin/KRunner open and the one KIO
    # uses for .desktop entries with Terminal=true.
    configFile.kdeglobals.General = {
      TerminalApplication = "ghostty";
      TerminalService = "com.mitchellh.ghostty.desktop";
    };

    # ── Krohnkite ──────────────────────────────────────
    configFile.kwinrc = {
      Plugins.krohnkiteEnabled = true;
      Plugins.followtodesktopEnabled = true;
      # 12 px: M3's spacing between panes at scale 1.
      "Script-krohnkite" = {
        screenGapTop = 12;
        screenGapBottom = 12;
        screenGapLeft = 12;
        screenGapRight = 12;
        screenGapBetween = 12;
        # Windows that are not tiled: the wallpaper picker.
        ignoreClass = wallpickerClass;
      };
      # No borders: with tiling the gaps separate windows, and Klassy rounds
      # the whole window.
      "org.kde.kdecoration2" = {
        BorderSize = "None";
        BorderSizeAuto = false;
      };
    };

    # ── Klassy ─────────────────────────────────────────
    # Keys from libbreezecommon/breezesettingsdata.kcfg and kstyle/breeze.kcfg
    # in the Klassy repo. Colours come from the active scheme (matugen).
    configFile."klassy/klassyrc" = {
      Windeco = {
        # Material glyphs for close/maximise/minimise, on circular buttons
        # (M3's icon buttons).
        ButtonIconStyle = "StyleMaterial";
        ButtonShape = "ShapeSmallCircle";
        # 12 px corners: "medium" on M3's shape scale.
        WindowCornerRadius = 12;
        # M3 does not use lines to separate the title bar from the content.
        DrawTitleBarSeparator = false;
        # Title as M3's "title": left-aligned and not bold (the Medium weight
        # comes from the windowTitle font).
        BoldTitle = false;
        TitleAlignment = "AlignLeft";
      };
      Style = {
        # App buttons, fields and frames at 8 px (M3's "small"); the window's
        # 12 is too round on small controls.
        FrameCornerRadius = "FCR_Custom";
        FrameCustomCornerRadius = 8;
      };
      # Ghostty: Klassy decoration (rounded corners) but no title bar.
      # Matches the Wayland app-id, com.mitchellh.ghostty.
      "Windeco Exception 0" = {
        Enabled = true;
        ExceptionWindowPropertyType = 0; # ExceptionWindowClassName
        ExceptionWindowPropertyPattern = "ghostty";
        ExceptionProgramNamePattern = "";
        HideTitleBar = "Always";
      };
    };

    # ── Launchers ──
    hotkeys.commands = {
      terminal = {
        name = "Terminal";
        key = "Meta+T";
        # A new window in the instance already running (over D-Bus), always
        # in ~. Plain `ghostty` also reuses the instance, but the window
        # inherits the directory of the last focused terminal
        # (window-inherit-working-directory). Ctrl+Shift+N inside ghostty
        # does keep that inheritance.
        # It is a script because the Exec= of the .desktop file plasma-manager
        # generates does not accept unescaped `~` or `$`; this way $HOME is
        # read at run time, not at build time.
        command = toString (
          pkgs.writeShellScript "ghostty-home" ''
            exec ghostty +new-window --working-directory="$HOME"
          ''
        );
      };
      file-manager = {
        name = "File manager";
        key = "Meta+F";
        command = "ghostty -e yazi";
      };
      browser = {
        name = "Browser";
        key = "Meta+B";
        command = "brave-origin";
      };
      system-monitor = {
        name = "System monitor";
        key = "Meta+M";
        command = "ghostty -e btop";
      };
      wallpaper = {
        name = "Change wallpaper";
        key = "Meta+Shift+D";
        command = "ghostty --gtk-single-instance=false --class=${wallpickerClass} --title=\"Change wallpaper\" -e ${rice-wallpaper}/bin/rice-wallpaper";
      };
      screenshot-full = {
        name = "Full screenshot";
        key = "Meta+S";
        command = "${rice-shot}/bin/rice-shot full";
      };
      screenshot-region = {
        name = "Region screenshot";
        key = "Meta+Shift+S";
        command = "${rice-shot}/bin/rice-shot region";
      };
      screenshot-edit = {
        name = "Region screenshot and edit";
        key = "Meta+Ctrl+Shift+S";
        command = "${rice-shot}/bin/rice-shot edit";
      };
    };

    # Spectacle ships Meta+Shift+S to open itself (next to Print); taken away
    # so it is the region screenshot above.
    spectacle.shortcuts.launch = "Print";

    # ── Global shortcuts ──────────────────────────────
    # Krohnkite defaults to Meta+T/M/F/Shift+F, which clash with the launchers
    # above; they are moved. And a few KDE shortcuts collide with Krohnkite's
    # or with these; they are freed. [ ] = "none" in kglobalshortcutsrc.
    shortcuts = {
      kwin = {
        KrohnkiteToggleFloat = "Meta+W";
        KrohnkiteFloatAll = "Meta+Shift+W";
        KrohnkiteTileLayout = [ ];
        KrohnkiteMonocleLayout = "Meta+Alt+M";
        # Tiling on/off for the current desktop: Floating ⇄ previous layout
        # (the patch in nix/system/desktop.nix). Each desktop keeps its own.
        KrohnkiteFloatingLayout = "Meta+Shift+T";
        KrohnkiteFocusLeft = [
          "Meta+H"
          "Meta+Left"
        ];
        KrohnkiteFocusRight = [
          "Meta+L"
          "Meta+Right"
        ];
        KrohnkiteFocusUp = [
          "Meta+K"
          "Meta+Up"
        ];
        KrohnkiteFocusDown = [
          "Meta+J"
          "Meta+Down"
        ];
        KrohnkiteShiftLeft = [
          "Meta+Shift+H"
          "Meta+Shift+Left"
        ];
        KrohnkiteShiftRight = [
          "Meta+Shift+L"
          "Meta+Shift+Right"
        ];
        KrohnkiteShiftUp = [
          "Meta+Shift+K"
          "Meta+Shift+Up"
        ];
        KrohnkiteShiftDown = [
          "Meta+Shift+J"
          "Meta+Shift+Down"
        ];
        KrohnkitegrowWidth = [
          "Meta+Ctrl+L"
          "Meta+Ctrl+Right"
        ];
        KrohnkiteShrinkWidth = [
          "Meta+Ctrl+H"
          "Meta+Ctrl+Left"
        ];
        KrohnkiteGrowHeight = [
          "Meta+Ctrl+J"
          "Meta+Ctrl+Down"
        ];
        KrohnkiteShrinkHeight = [
          "Meta+Ctrl+K"
          "Meta+Ctrl+Up"
        ];

        # Meta+arrows: KWin's quick tile, now Krohnkite's focus.
        "Window Quick Tile Left" = [ ];
        "Window Quick Tile Right" = [ ];
        "Window Quick Tile Top" = [ ];
        "Window Quick Tile Bottom" = [ ];
        # Meta+Ctrl+arrows: desktop switching, now resize.
        "Switch One Desktop to the Left" = [ ];
        "Switch One Desktop to the Right" = [ ];

        "Window Close" = [
          "Meta+Q"
          "Alt+F4"
        ];
        "Window Maximize" = "Meta+Shift+F";
        "Window Fullscreen" = "Meta+Ctrl+F";
        # Meta+W (its default spot) is now Krohnkite's float.
        Overview = "Meta+Tab";

        "Switch to Desktop 1" = "Meta+1";
        "Switch to Desktop 2" = "Meta+2";
        "Switch to Desktop 3" = "Meta+3";
        "Switch to Desktop 4" = "Meta+4";
        "Switch to Desktop 5" = "Meta+5";

        # Meta+Shift+N: moves the active window to desktop N and takes you
        # with it. The ./follow-to-desktop script does it (KWin has no such
        # action); the symbol form (Meta+!) is bound too because on Wayland,
        # depending on the version, KGlobalAccel sees Shift+1 as "!".
        "Move Window and Follow to Desktop 1" = [
          "Meta+Shift+1"
          "Meta+!"
        ];
        "Move Window and Follow to Desktop 2" = [
          "Meta+Shift+2"
          "Meta+@"
        ];
        "Move Window and Follow to Desktop 3" = [
          "Meta+Shift+3"
          "Meta+#"
        ];
        "Move Window and Follow to Desktop 4" = [
          "Meta+Shift+4"
          "Meta+$"
        ];
        "Move Window and Follow to Desktop 5" = [
          "Meta+Shift+5"
          "Meta+%"
        ];
        # Freed by hand: plasma-manager does not remove shortcuts that stop
        # being declared, and if these kept Meta+Shift+N they would beat the
        # script (moving the window without switching desktop).
        "Window to Desktop 1" = [ ];
        "Window to Desktop 2" = [ ];
        "Window to Desktop 3" = [ ];
        "Window to Desktop 4" = [ ];
        "Window to Desktop 5" = [ ];
      };

      # Meta+1..5 were "activate task manager entry N"; Meta+Q and Meta+Tab,
      # activities.
      plasmashell = {
        "activate task manager entry 1" = [ ];
        "activate task manager entry 2" = [ ];
        "activate task manager entry 3" = [ ];
        "activate task manager entry 4" = [ ];
        "activate task manager entry 5" = [ ];
        "manage activities" = [ ];
        "next activity" = [ ];
        "previous activity" = [ ];
      };

      # Meta+Space: the launcher.
      "services/org.kde.krunner.desktop"._launch = [
        "Meta+Space"
        "Alt+Space"
        "Alt+F2"
      ];
      ksmserver."Log Out" = [
        "Meta+Escape"
        "Ctrl+Alt+Del"
      ];
      "KDE Keyboard Layout Switcher"."Switch to Next Keyboard Layout" = "Meta+Shift+Space";
    };

    # Last (priority 8) so it runs after plasma-manager's apply_themes.
    # runAlways: rice-theme already skips the work when nothing changed, and
    # this way the chosen wallpaper is re-applied on every login.
    startup.startupScript.rice-theme = {
      text = "${rice-theme}/bin/rice-theme";
      priority = 8;
      runAlways = true;
    };
  };
}
