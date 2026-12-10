# El rice: KDE Plasma 6 con
#
#   Krohnkite      tiling dinámico, conmutable en caliente con Meta+Shift+T
#   matugen        colores Material 3 derivados del wallpaper, un solo origen
#                  para KDE (Qt), GTK (vía Breeze-GTK), btop, yazi y starship
#   plasma-manager todo lo anterior declarado aquí en vez de clicado en
#                  System Settings
#
# Lo de sistema (Plasma, SDDM, el paquete de Krohnkite) está en
# nix/system/desktop.nix.
#
# Cómo fluye el color:
#
#   wallpaper ──matugen──┬─▶ ~/.local/share/color-schemes/Matugen.colors
#                        │       └─ plasma-apply-colorscheme ─▶ Qt/KDE
#                        │            └─ kde-gtk-config ─▶ gtk-{3,4}.0/colors.css ─▶ GTK
#                        ├─▶ ~/.config/btop/themes/matugen.theme
#                        ├─▶ ~/.config/yazi/flavors/matugen.yazi/
#                        └─▶ ~/.config/starship.toml (la config entera es plantilla)
#
# Las plantillas están en ./matugen/ y se leen desde ~/.dotfiles, no desde el
# store: editar una y correr `rice-theme` basta, sin rebuild. btop y yazi
# escriben su resultado a través del enlace al repo; esos ficheros generados
# están en .gitignore.
#
# `rice-theme` hace ese recorrido. Corre en cada login con el wallpaper
# declarado abajo; `rice-theme <imagen>` lo repite en caliente con otra imagen
# para probar (no persiste: para fijarla, cambia `wallpaper` y reconstruye).
{
  config,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  templates = "${home}/.dotfiles/nix/home/plasma/matugen";

  # Ruta fuera del store a propósito: es tu galería, no algo que versionar.
  wallpaper = "${home}/Pictures/Wallpapers/import-3140ae9d-738e-4168-a050-52832d666ecc.png";

  # Material 3 "content": sigue de cerca el color dominante de la imagen.
  matugenArgs = "-m dark -t scheme-content";

  matugenConfig = (pkgs.formats.toml { }).generate "matugen-config.toml" {
    config = {
      # Solo se usa si la imagen no da un color aprovechable.
      fallback_color = "#8caaee";

      # Colores semánticos que M3 no trae. matugen los armoniza hacia el color
      # fuente y genera <nombre>, <nombre>_container, on_<nombre>… Los tonos
      # base son los de One Dark, el tema de nvim.
      custom_colors = {
        red = "#e06c75";
        green = "#98c379";
        yellow = "#e5c07b";
        blue = "#61afef";
        magenta = "#c678dd";
        cyan = "#56b6c2";
      };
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
      # Salida a un fichero real: ~/.config/starship.toml ya no es un enlace
      # (ver ../dotfiles.nix). Si lo fuera, matugen escribiría a través de él.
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
      kdePackages.kconfig # kreadconfig6
      kdePackages.plasma-workspace # plasma-apply-colorscheme / -wallpaperimage
    ];
    text = ''
      wall="''${1:-${wallpaper}}"
      scheme="${config.xdg.dataHome}/color-schemes/Matugen.colors"

      before="$(sha256sum "$scheme" 2>/dev/null || true)"

      if [ -r "$wall" ]; then
        # --source-color-index: sin él matugen 4 pregunta por terminal cuando
        # la imagen tiene varios candidatos, y en el autostart no hay terminal.
        matugen image "$wall" -c ${matugenConfig} ${matugenArgs} --source-color-index 0 -q
      else
        echo "rice-theme: no encuentro $wall, uso el color de respaldo" >&2
        matugen color hex "#8caaee" -c ${matugenConfig} ${matugenArgs} -q
      fi

      after="$(sha256sum "$scheme")"
      current="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme || true)"

      # plasma-apply-colorscheme no recarga un esquema que ya está activo
      # aunque el fichero haya cambiado ("already set"). Pasar por otro lo
      # fuerza; solo se hace si de verdad cambió algo, para no parpadear en
      # cada login.
      if [ "$before" != "$after" ] || [ "$current" != Matugen ]; then
        if [ "$current" = Matugen ]; then
          plasma-apply-colorscheme BreezeDark >/dev/null
        fi
        plasma-apply-colorscheme Matugen
      fi

      if [ "$#" -gt 0 ]; then
        plasma-apply-wallpaperimage "$wall"
      fi
    '';
  };

  # Activa/desactiva Krohnkite entero (no solo la superficie actual, que es lo
  # que hace su propio "Toggle Float All", aquí en Meta+Shift+W). Descargar el
  # script deja cada ventana donde está, así que el "off" es KWin flotante
  # normal. Se escribe también en kwinrc para que KWin no lo vuelva a cargar
  # al reconfigurarse; plasma-manager lo deja otra vez en true en cada
  # arranque.
  rice-tiling-toggle = pkgs.writeShellApplication {
    name = "rice-tiling-toggle";
    runtimeInputs = with pkgs.kdePackages; [
      kconfig # kwriteconfig6
      qttools # qdbus
    ];
    text = ''
      scripting() { qdbus org.kde.KWin /Scripting "org.kde.kwin.Scripting.$1" "''${@:2}"; }

      if [ "$(scripting isScriptLoaded krohnkite)" = true ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled false
        scripting unloadScript krohnkite >/dev/null
        icon=window
        text="Tiling desactivado"
      else
        kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled true
        scripting start >/dev/null
        icon=view-grid
        text="Tiling activado"
      fi

      qdbus org.kde.plasmashell /org/kde/osdService org.kde.osdService.showText \
        "$icon" "$text" >/dev/null || true
    '';
  };
in
{
  home.packages = [
    rice-theme
    rice-tiling-toggle
  ];

  programs.plasma = {
    enable = true;

    workspace = {
      # "default" es Breeze, el estilo de Plasma que se pinta con el esquema
      # de color activo — así el panel también sale de matugen. (breeze-dark
      # lleva colores propios fijos.)
      theme = "default";
      iconTheme = "Papirus-Dark";
      cursor = {
        theme = "breeze_cursors";
        size = 24;
      };
      inherit wallpaper;
      # colorScheme NO se declara: lo aplica rice-theme, que es quien sabe
      # cuándo hay que forzar la recarga.
    };

    fonts = {
      general = {
        family = "Google Sans";
        pointSize = 11;
      };
      fixedWidth = {
        family = "CaskaydiaCove Nerd Font";
        pointSize = 11;
      };
      small = {
        family = "Google Sans";
        pointSize = 9;
      };
      toolbar = {
        family = "Google Sans";
        pointSize = 10;
      };
      menu = {
        family = "Google Sans";
        pointSize = 10;
      };
      windowTitle = {
        family = "Google Sans Medium";
        pointSize = 10;
      };
    };

    # us ⇄ es con Meta+Shift+Space (abajo).
    input.keyboard.layouts = [
      { layout = "us"; }
      { layout = "es"; }
    ];

    panels = [
      {
        location = "top";
        height = 36;
        floating = true;
        widgets = [
          {
            kickoff = {
              icon = "nix-snowflake-white";
              sortAlphabetically = true;
            };
          }
          "org.kde.plasma.pager"
          "org.kde.plasma.marginsseparator"
          {
            iconTasks.launchers = [ ];
          }
          "org.kde.plasma.marginsseparator"
          "org.kde.plasma.systemtray"
          {
            digitalClock = {
              time.format = "24h";
              date.format = "isoDate";
            };
          }
        ];
      }
    ];

    kwin = {
      virtualDesktops = {
        number = 5;
        rows = 1;
      };
      # Bajo tiling el borde de ventana sobra; Krohnkite pone sus huecos.
      borderlessMaximizedWindows = true;
    };

    # Terminal por defecto de KDE: la que abre Dolphin/KRunner y la que usa
    # KIO para las entradas .desktop con Terminal=true.
    configFile.kdeglobals.General = {
      TerminalApplication = "ghostty";
      TerminalService = "com.mitchellh.ghostty.desktop";
    };

    # ── Krohnkite ──────────────────────────────────────
    configFile.kwinrc = {
      Plugins.krohnkiteEnabled = true;
      "Script-krohnkite" = {
        screenGapTop = 8;
        screenGapBottom = 8;
        screenGapLeft = 8;
        screenGapRight = 8;
        screenGapBetween = 8;
      };
    };

    # ── Lanzadores ──
    hotkeys.commands = {
      terminal = {
        name = "Terminal";
        key = "Meta+T";
        command = "ghostty";
      };
      file-manager = {
        name = "Gestor de archivos";
        key = "Meta+F";
        command = "ghostty -e yazi";
      };
      browser = {
        name = "Navegador";
        key = "Meta+B";
        command = "brave-origin";
      };
      system-monitor = {
        name = "Monitor del sistema";
        key = "Meta+M";
        command = "ghostty -e btop";
      };
      tiling-toggle = {
        name = "Activar/desactivar tiling (Krohnkite)";
        key = "Meta+Shift+T";
        command = "rice-tiling-toggle";
      };
    };

    # ── Atajos globales ───────────────────────────────
    # Krohnkite trae por defecto Meta+T/M/F/Shift+F, que pisan los
    # lanzadores de arriba; se mueven. Y unos cuantos atajos de KDE chocan
    # con los de Krohnkite o con estos; se liberan. [ ] = "none" en kglobalshortcutsrc.
    shortcuts = {
      kwin = {
        KrohnkiteToggleFloat = "Meta+W";
        KrohnkiteFloatAll = "Meta+Shift+W";
        KrohnkiteTileLayout = [ ];
        KrohnkiteMonocleLayout = "Meta+Alt+M";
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

        # Meta+flechas: quick tile de KWin, ahora foco de Krohnkite.
        "Window Quick Tile Left" = [ ];
        "Window Quick Tile Right" = [ ];
        "Window Quick Tile Top" = [ ];
        "Window Quick Tile Bottom" = [ ];
        # Meta+Ctrl+flechas: cambio de escritorio, ahora resize.
        "Switch One Desktop to the Left" = [ ];
        "Switch One Desktop to the Right" = [ ];

        "Window Close" = [
          "Meta+Q"
          "Alt+F4"
        ];
        "Window Maximize" = "Meta+Shift+F";
        "Window Fullscreen" = "Meta+Ctrl+F";
        # Meta+W (su sitio por defecto) es ahora el float de Krohnkite.
        Overview = "Meta+Tab";

        "Switch to Desktop 1" = "Meta+1";
        "Switch to Desktop 2" = "Meta+2";
        "Switch to Desktop 3" = "Meta+3";
        "Switch to Desktop 4" = "Meta+4";
        "Switch to Desktop 5" = "Meta+5";
      };

      # Meta+1..5 eran "activar entrada N de la barra de tareas"; Meta+Q y
      # Meta+Tab, actividades.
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

      # Meta+Space: el lanzador.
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

    # Último (prioridad 8) para que vaya después del apply_themes de
    # plasma-manager. runAlways: rice-theme ya evita el trabajo si nada
    # cambió, y así un wallpaper nuevo se recoge en el siguiente login.
    startup.startupScript.rice-theme = {
      text = "${rice-theme}/bin/rice-theme";
      priority = 8;
      runAlways = true;
    };
  };
}
