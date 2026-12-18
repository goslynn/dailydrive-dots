# El rice: KDE Plasma 6 con
#
#   Krohnkite      tiling dinámico, conmutable por escritorio con Meta+Shift+T
#   matugen        colores Material 3 derivados del wallpaper, un solo origen
#                  para KDE (Qt), GTK (vía Breeze-GTK), btop, yazi y starship
#   Material 3     Google Sans Flex + Roboto Flex, y Klassy para
#                  decoración y widgets con forma M3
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
# `rice-theme` hace ese recorrido y además pone el fondo. `rice-theme <imagen>`
# cambia de wallpaper para siempre: aplica fondo y colores al momento y deja
# ~/.local/state/rice/wallpaper (un enlace) apuntando a la imagen. En cada
# login `rice-theme` sin argumentos vuelve a aplicar lo que diga ese enlace.
# `wallpaper` (abajo) es solo el valor de partida, mientras el enlace no
# exista (instalación nueva) o apunte a una imagen borrada.
#
# Meta+Shift+D abre `rice-wallpaper`: yazi en ~/Pictures/Wallpapers, Enter
# sobre una imagen = `rice-theme <imagen>`.
#
# El fondo NO se declara en programs.plasma.workspace.wallpaper: plasma-manager
# lo reaplicaría al cambiar la config y pisaría la elección.
{
  config,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  templates = "${home}/.dotfiles/nix/home/plasma/matugen";

  # Rutas fuera del store a propósito: es tu galería, no algo que versionar.
  wallpapers = "${home}/Pictures/Wallpapers";
  # El de partida; el vigente es el que apunte el enlace de estado.
  wallpaper = "${wallpapers}/import-3140ae9d-738e-4168-a050-52832d666ecc.png";
  # Estado, no config: lo escribe rice-theme, no Nix.
  currentWallpaper = "${config.xdg.stateHome}/rice/wallpaper";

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
      file
      kdePackages.kconfig # kreadconfig6
      kdePackages.plasma-workspace # plasma-apply-colorscheme / -wallpaperimage
    ];
    text = ''
      statelink="${currentWallpaper}"

      if [ "$#" -gt 0 ]; then
        # Ruta absoluta y real: el enlace tiene que valer desde cualquier
        # directorio, y Plasma solo cambia de fondo si cambia la URL.
        wall="$(realpath -e -- "$1")"
        case "$(file -b -L --mime-type -- "$wall")" in
          image/*) ;;
          *)
            echo "rice-theme: $wall no es una imagen" >&2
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

      if [ -r "$wall" ]; then
        # Siempre, también en el login: es quien manda sobre el fondo. Con la
        # misma imagen que ya está, Plasma no hace nada visible.
        plasma-apply-wallpaperimage "$wall" >/dev/null
      fi

      # Se guarda al final: solo si todo lo anterior salió bien.
      if [ "$#" -gt 0 ]; then
        mkdir -p "$(dirname -- "$statelink")"
        ln -sfn -- "$wall" "$statelink"
      fi
    '';
  };

  # Selector: yazi como diálogo. Corre dentro de la terminal, así que da igual
  # si ghostty reutiliza una instancia. q sin elegir = cancelar.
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
        # --chooser-file: Enter sobre un fichero escribe su ruta y sale; sobre
        # un directorio, entra.
        yazi --chooser-file="$pick" "$dir"
        [ -s "$pick" ] || exit 0

        wall="$(head -n 1 "$pick")"
        case "$(file -b -L --mime-type -- "$wall")" in
          image/*) break ;;
        esac
        dir="$(dirname -- "$wall")"
        printf '\n  %s no es una imagen. Enter para volver.' "$(basename -- "$wall")"
        read -r _ || true
      done

      if ! rice-theme "$wall"; then
        printf '\n  rice-theme falló. Enter para cerrar.'
        read -r _ || true
        exit 1
      fi
    '';
  };

  # Pantallazos. Spectacle en modo fondo (-b -n: sin ventana ni notificación)
  # guarda a ~/Pictures/Screenshots; el portapapeles lo pone wl-copy, porque
  # el -c de Spectacle no copia si también se da -o.
  #
  #   rice-shot full     pantalla completa
  #   rice-shot region   región rectangular
  #   rice-shot edit     región, y luego abre el editor de Spectacle sobre el
  #                      fichero ya guardado
  #
  # Esc en la selección de región = no se guarda ni se copia nada.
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
          echo "uso: rice-shot [full|region|edit]" >&2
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

  # Clase propia para la ventana del selector: Krohnkite la deja flotando
  # (ignoreClass, abajo) y la excepción de Klassy "ghostty" la sigue cogiendo.
  # --gtk-single-instance=false porque una instancia ya abierta ignora --class.
  wallpickerClass = "org.dotfiles.ghostty.wallpicker";

in
{
  home.packages = [
    rice-theme
    rice-wallpaper
    rice-shot
  ];

  # Plasma busca plasmoides de usuario aquí; el Id de metadata.json tiene que
  # coincidir con el nombre del directorio.
  xdg.dataFile."plasma/plasmoids/org.dotfiles.workspaces".source = ./workspaces;

  # Script de KWin para Meta+Shift+N (mover ventana y seguirla). Igual que
  # arriba, el directorio se llama como el Id de su metadata.json.
  xdg.dataFile."kwin/scripts/followtodesktop".source = ./follow-to-desktop;

  programs.plasma = {
    enable = true;

    workspace = {
      # "default" es Breeze, el estilo de Plasma que se pinta con el esquema
      # de color activo — así el panel también sale de matugen. (breeze-dark
      # lleva colores propios fijos.)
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
      # wallpaper NO se declara: lo pone rice-theme (ver arriba).
      # colorScheme NO se declara: lo aplica rice-theme, que es quien sabe
      # cuándo hay que forzar la recarga.
    };

    # Reparto de Material 3: Google Sans Flex en la interfaz, Roboto Flex en
    # el texto pequeño (y como sans-serif de fontconfig, en
    # nix/system/desktop.nix). Los títulos de ventana van en Medium (500),
    # el peso de "title" en la escala tipográfica de M3.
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

    # us ⇄ es con Meta+Shift+Space (abajo).
    input.keyboard.layouts = [
      { layout = "us"; }
      { layout = "es"; }
    ];

    # Scroll natural (como en el móvil: arrastras el contenido). KWin lo
    # guarda por dispositivo, así que va con su nombre e IDs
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
        # Fijo siempre. Un panel flotante de Plasma 6 se "pega" al borde
        # (pierde márgenes y redondeo) cuando una ventana lo toca, así que con
        # tiling iría y vendría según el escritorio.
        floating = false;
        widgets = [
          {
            kickoff = {
              icon = "nix-snowflake-white";
              sortAlphabetically = true;
            };
          }
          # Puntos por escritorio (./workspaces, instalado abajo).
          "org.dotfiles.workspaces"
          {
            iconTasks = {
              launchers = [ ];
              # Sin rellenar: si ocupa el hueco libre, los espaciadores no
              # tienen sitio y el reloj deja de ir al centro.
              appearance.fill = false;
            };
          }
          # Dos espaciadores expansibles: Plasma reparte entre ellos de modo
          # que lo que queda en medio cae en el centro exacto del panel, no
          # en el centro del hueco.
          { panelSpacer.expanding = true; }
          {
            digitalClock = {
              time.format = "24h";
              # Plasma deja justo un espacio entre fecha y hora, así que el
              # " -" literal del formato queda como "10/12/2026 - 14:30".
              date.format.custom = "dd/MM/yyyy' -'";
              # Fecha a la izquierda y hora a la derecha, en una sola línea.
              date.position = "besideTime";
              # Con fuente fija el reloj deja de estirarse a toda la altura
              # del panel (~19 pt en uno de 40 px); 16 pt lo achica un poco.
              # weight va en la escala de Qt 6 (400 = Regular); el default
              # del módulo (50) sale finísimo.
              font = {
                family = "Google Sans Flex";
                weight = 400;
                size = 16;
              };
            };
          }
          { panelSpacer.expanding = true; }
          {
            # reverseIconOrder espeja la bandeja entera: la flecha de iconos
            # ocultos pasa a ser la primera por la izquierda (y el orden de
            # los iconos se invierte con ella; no hay opción solo para la
            # flecha).
            name = "org.kde.plasma.systemtray";
            config.General.reverseIconOrder = true;
          }
        ];
      }
    ];

    # ── Energía ────────────────────────────────────────
    # Nada de apagar pantalla ni suspender/hibernar por inactividad, ni
    # bloqueado: -2 en TurnOffDisplayIdleTimeoutWhenLocked = "igual que
    # desbloqueado" (sin él, KDE apaga la pantalla a los 60 s de bloquear).
    # plasma-manager lo prohíbe junto a "never", por eso va a mano abajo.
    #
    # Bloqueo: kscreenlocker tiene un único timeout, no uno por fuente de
    # poder, así que son 30 min en ambas. No cuenta I/O ni agentes como
    # actividad.
    kscreenlocker = {
      autoLock = true;
      timeout = 30;
    };

    # Tapa: suspende, salvo con un monitor externo conectado (entonces no hace
    # nada y la imagen sigue en el HDMI).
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
      # LowBattery es el perfil que KDE activa al bajar de lowLevel: igual
      # que Battery pero en ahorro de energía.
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
      Plugins.followtodesktopEnabled = true;
      # 12 px: el margen entre paneles de M3 a escala 1.
      "Script-krohnkite" = {
        screenGapTop = 12;
        screenGapBottom = 12;
        screenGapLeft = 12;
        screenGapRight = 12;
        screenGapBetween = 12;
        # Ventanas que no se embaldosan: el selector de wallpaper.
        ignoreClass = wallpickerClass;
      };
      # Sin bordes: con tiling los separan los huecos, y Klassy redondea la
      # ventana entera.
      "org.kde.kdecoration2" = {
        BorderSize = "None";
        BorderSizeAuto = false;
      };
    };

    # ── Klassy ─────────────────────────────────────────
    # Claves de libbreezecommon/breezesettingsdata.kcfg y kstyle/breeze.kcfg
    # en el repo de Klassy. Los colores salen del esquema activo (matugen).
    configFile."klassy/klassyrc" = {
      Windeco = {
        # Glifos de Material para cerrar/maximizar/minimizar, en botones
        # circulares (los icon buttons de M3).
        ButtonIconStyle = "StyleMaterial";
        ButtonShape = "ShapeSmallCircle";
        # Esquinas de 12 px: "medium" en la escala de forma de M3.
        WindowCornerRadius = 12;
        # M3 no usa líneas para separar la barra de título del contenido.
        DrawTitleBarSeparator = false;
        # Título como "title" de M3: a la izquierda y sin negrita (el peso
        # Medium lo da la fuente de windowTitle).
        BoldTitle = false;
        TitleAlignment = "AlignLeft";
      };
      Style = {
        # Botones, campos y marcos de las apps a 8 px ("small" de M3); los de
        # la ventana (12) quedan demasiado redondos en controles pequeños.
        FrameCornerRadius = "FCR_Custom";
        FrameCustomCornerRadius = 8;
      };
      # Ghostty: decoración de Klassy (esquinas redondeadas) pero sin barra
      # de título. Casa con el app-id de Wayland, com.mitchellh.ghostty.
      "Windeco Exception 0" = {
        Enabled = true;
        ExceptionWindowPropertyType = 0; # ExceptionWindowClassName
        ExceptionWindowPropertyPattern = "ghostty";
        ExceptionProgramNamePattern = "";
        HideTitleBar = "Always";
      };
    };

    # ── Lanzadores ──
    hotkeys.commands = {
      terminal = {
        name = "Terminal";
        key = "Meta+T";
        # Ventana nueva en la instancia que ya corre (por D-Bus), siempre en
        # ~. `ghostty` a secas también reutiliza la instancia, pero la ventana
        # hereda el directorio de la última terminal enfocada
        # (window-inherit-working-directory). Ctrl+Shift+N dentro de ghostty
        # sí conserva esa herencia.
        # Va en un script porque el Exec= del .desktop que genera
        # plasma-manager no admite `~` ni `$` sin escapar; así $HOME se lee
        # al ejecutarse, no al construir.
        command = toString (
          pkgs.writeShellScript "ghostty-home" ''
            exec ghostty +new-window --working-directory="$HOME"
          ''
        );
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
      wallpaper = {
        name = "Cambiar wallpaper";
        key = "Meta+Shift+D";
        command = "ghostty --gtk-single-instance=false --class=${wallpickerClass} --title=\"Cambiar wallpaper\" -e ${rice-wallpaper}/bin/rice-wallpaper";
      };
      screenshot-full = {
        name = "Pantallazo completo";
        key = "Meta+S";
        command = "${rice-shot}/bin/rice-shot full";
      };
      screenshot-region = {
        name = "Pantallazo de región";
        key = "Meta+Shift+S";
        command = "${rice-shot}/bin/rice-shot region";
      };
      screenshot-edit = {
        name = "Pantallazo de región y editar";
        key = "Meta+Ctrl+Shift+S";
        command = "${rice-shot}/bin/rice-shot edit";
      };
    };

    # Spectacle trae Meta+Shift+S para abrirse (junto a Print); se lo quita
    # para que sea el pantallazo de región de arriba.
    spectacle.shortcuts.launch = "Print";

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
        # Tiling on/off del escritorio actual: Floating ⇄ layout anterior (el
        # parche de nix/system/desktop.nix). Cada escritorio guarda el suyo.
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

        # Meta+Shift+N: mueve la ventana activa al escritorio N y te lleva con
        # ella. Lo hace el script ./follow-to-desktop (KWin no trae esa acción);
        # va también la forma con símbolo (Meta+!) porque en Wayland, según la
        # versión, KGlobalAccel ve Shift+1 como "!".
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
        # Liberados a mano: plasma-manager no borra atajos que dejan de
        # declararse, y si estos conservan Meta+Shift+N le ganan al script
        # (moverían la ventana sin cambiar de escritorio).
        "Window to Desktop 1" = [ ];
        "Window to Desktop 2" = [ ];
        "Window to Desktop 3" = [ ];
        "Window to Desktop 4" = [ ];
        "Window to Desktop 5" = [ ];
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
    # cambió, y así reaplica en cada login el wallpaper elegido.
    startup.startupScript.rice-theme = {
      text = "${rice-theme}/bin/rice-theme";
      priority = 8;
      runAlways = true;
    };
  };
}
