# dotfiles

Setup de **KDE Plasma 6** (Wayland) en **NixOS**, con tiling de Krohnkite y
colores sacados del wallpaper con matugen. Toda la configuración vive aquí: los
dotfiles y, en `nix/`, la declaración del sistema.

> **Rama `nixos`.** La rama `master` es la versión Arch + GNU stow (Hyprland).
>
> **¿Instalación desde cero?** → **[INSTALL.md](INSTALL.md)**. Esta guía asume
> un sistema ya montado y explica cómo tocar cada cosa.

---

## Índice

- [Despliegue](#despliegue)
- [Paquetes incluidos](#paquetes-incluidos)
- [Escritorio: Plasma + Krohnkite + matugen + Material 3](#escritorio-plasma--krohnkite--matugen--material-3)
- [Keybindings](#keybindings)
- [Cómo modificar cada herramienta](#cómo-modificar-cada-herramienta)
- [AppImages](#appimages)
- [Discos extraíbles (USB)](#discos-extraíbles-usb)
- [Troubleshooting](#troubleshooting)

---

## Despliegue

Cada subdirectorio de `~/.dotfiles/` reproduce la estructura de su destino en
`$HOME`, herencia del layout de stow que se mantiene tal cual:

```
~/.dotfiles/
├── nvim/
│   └── .config/
│       └── nvim/
│           └── init.lua
├── zsh/
│   └── .config/
│       └── zsh/
└── ...
```

Quien crea los symlinks es **home-manager**, declarado en
[`nix/home/dotfiles.nix`](nix/home/dotfiles.nix). Enlaza con
`mkOutOfStoreSymlink`, así que `~/.config/nvim` apunta a
`~/.dotfiles/nvim/.config/nvim` — a un fichero real y **escribible**, no a un
symlink de solo lectura de `/nix/store`.

Eso es deliberado: btop reescribe su `btop.conf` al salir, lazy.nvim reescribe
`lazy-lock.json` y `:LazyExtras` reescribe `lazyvim.json`. Contra el store
todas esas escrituras fallarían.

**Consecuencias prácticas:**

- Editar en `~/.dotfiles/` o en `~/.config/` es equivalente: es el mismo
  fichero. Cambiar un config **no requiere rebuild**.
- Lo que esas apps reescriben aparece en `git status`. Es lo esperado.
- **`~/.dotfiles` es una dependencia del entorno.** Si mueves o borras el repo,
  los configs quedan colgando.

La config de **KDE** es la excepción: no son ficheros enlazados sino opciones
de plasma-manager en [`nix/home/plasma/default.nix`](nix/home/plasma/default.nix),
que se escriben en `kdeglobals`, `kwinrc`, `kglobalshortcutsrc`… al activar.
Lo que cambies desde System Settings sobrevive hasta el siguiente
`nixos-rebuild switch` solo si no está declarado ahí.

**Añadir una herramienta nueva** (ejemplo `foo`):

```bash
mkdir -p ~/.dotfiles/foo/.config/foo
mv ~/.config/foo/* ~/.dotfiles/foo/.config/foo/
rmdir ~/.config/foo
# y declarar el enlace en nix/home/dotfiles.nix:
#   "foo".source = link "foo/.config/foo";
sudo nixos-rebuild switch --flake ~/.dotfiles#laptop
```

---

## Paquetes incluidos

| Paquete       | Qué contiene                                       |
|---------------|----------------------------------------------------|
| `scripts`     | `~/.local/bin/`: `appimage-install`                |
| `git`         | Git config (solo `ignore`; la identidad no se versiona) |
| `zsh`         | Shell: `.zshrc`, `.zshenv` y módulos (ZDOTDIR en `~/.config/zsh`) |
| `yazi`        | File manager TUI + plugin `mount` (discos extraíbles) |
| `nvim`        | Neovim + LazyVim (IDE: Java, Python, JS/TS, HTML/CSS, Go, SQL) |
| `btop` `mpv`  | Monitor de sistema, reproductor                    |
| `sioyek`      | Lector de PDF                                      |
| `brave-origin`| Flags de arranque (inerte en NixOS, ver `nix/home/packages.nix`) |
| `ghostty`     | Terminal: sin decoración, fondo al 80 %            |
| `xdg-misc`    | `mimeapps.list`, selector de archivos (yazi por el portal) |
| `nix/`        | Declaración del sistema (no se enlaza a `$HOME`)   |

**yazi es el gestor de archivos para todo**: abrir carpetas
(`inode/directory` en `mimeapps.list`), "mostrar en carpeta" de Brave (Dolphin
no está instalado) y los diálogos de abrir/guardar de cualquier app, que van por
`xdg-desktop-portal-termfilechooser` a ghostty+yazi (ver `nix/system/desktop.nix`).

El **prompt (starship)** no está aquí: la config entera es una plantilla de
matugen en `nix/home/plasma/matugen/starship.toml` (ver
[Escritorio](#escritorio-plasma--krohnkite--matugen)).

**El escalado HiDPI de Sioyek** es un wrapper declarado en
[`nix/pkgs/sioyek-hidpi.nix`](nix/pkgs/sioyek-hidpi.nix), que fija
`QT_AUTO_SCREEN_SCALE_FACTOR` y `QT_ENABLE_HIGHDPI_SCALING` en el binario.

---

## Escritorio: Plasma + Krohnkite + matugen + Material 3

| Pieza | Dónde |
|---|---|
| Plasma, SDDM, Krohnkite, servicios de sistema, fuentes | `nix/system/desktop.nix` |
| El rice (atajos, panel, fuentes, Krohnkite, matugen) con plasma-manager | `nix/home/plasma/default.nix` |
| Plantillas de matugen (KDE, btop, yazi, starship) | `nix/home/plasma/matugen/` |
| gsettings (modo oscuro para GTK4/libadwaita) | `nix/home/theming.nix` |

**Color.** `rice-theme` corre en cada login: pone el wallpaper elegido, matugen
saca de él un esquema Material 3 y renderiza las plantillas de
`nix/home/plasma/matugen/`:

| Plantilla | Sale en |
|---|---|
| `Matugen.colors` | `~/.local/share/color-schemes/` → KDE/Qt, y GTK vía Breeze-GTK |
| `btop.theme` | `~/.config/btop/themes/matugen.theme` |
| `yazi-flavor.toml`, `yazi-tmtheme.xml` | `~/.config/yazi/flavors/matugen.yazi/` |
| `starship.toml` | `~/.config/starship.toml` (la config completa del prompt) |

Las plantillas se leen desde `~/.dotfiles`, no del store: **edita una y corre
`rice-theme`**, sin rebuild. Eso incluye cambiar el prompt: se edita la
plantilla, no `~/.config/starship.toml`, que se reescribe en cada login. Los
ficheros de btop y yazi caen dentro del repo a través de los enlaces y están en
`.gitignore`. btop y yazi cogen los colores nuevos al reabrirlos; starship, en
el siguiente prompt.

**Wallpaper.** Cambiarlo es definitivo, sin rebuild:

- **Meta+Shift+D** abre yazi (flotando) en `~/Pictures/Wallpapers/`; Enter
  sobre una imagen la aplica, `q` cancela.
- `rice-theme <imagen>` hace lo mismo desde la terminal.

Las dos vías dejan `~/.local/state/rice/wallpaper` enlazado a la imagen, y cada
login la vuelve a aplicar. La variable `wallpaper` de
`nix/home/plasma/default.nix` solo se usa mientras ese enlace no existe o
apunta a un fichero borrado. No cambies el fondo desde System Settings:
los colores no lo siguen y en el siguiente login vuelve el elegido.

**Material 3.** Además del color:

| Pieza | Qué | Dónde |
|---|---|---|
| Tipografía | Google Sans Flex en la interfaz (títulos de ventana en Medium), Roboto Flex en el texto pequeño y como `sans-serif` de fontconfig | `nix/pkgs/google-sans-flex.nix`, `fonts` en `nix/home/plasma/default.nix` |
| Ventanas y widgets | Klassy: botones circulares con glifos Material, esquinas de 12 px en ventanas y 8 px en controles, sin bordes ni separador | `configFile."klassy/klassyrc"` en `nix/home/plasma/default.nix` |

**Tiling, por escritorio.** Cada escritorio virtual tiene su propio estado.
`Meta+Shift+T` alterna el del escritorio actual entre tiling y flotante (el
layout *Floating* de Krohnkite, con un parche para que vuelva al layout
anterior; ver `nix/system/desktop.nix`). Lo que abras o muevas a un escritorio
flotante flota; lo que muevas a uno con tiling entra en el mosaico. El estado
vive en memoria: al iniciar sesión todos arrancan con tiling.
`Meta+Shift+W` hace flotar todas las ventanas de la pantalla actual y `Meta+W`
solo una.

**Monitores** los gestiona KScreen (System Settings → Display); no hay nada
declarado.

---

## Keybindings

`Meta` = tecla Windows. Todo vive en `nix/home/plasma/default.nix`.

| Atajo | Acción |
|---|---|
| `Meta+T` | ghostty |
| `Meta+F` | yazi (en ghostty) |
| `Meta+B` | Brave |
| `Meta+M` | btop (en ghostty) |
| `Meta+Shift+D` | Cambiar wallpaper (yazi en ~/Pictures/Wallpapers) |
| `Meta+Space` | KRunner |
| `Meta+Q` | Cerrar ventana |
| `Meta+H/J/K/L`, `Meta+flechas` | Foco |
| `+Shift` | Mover ventana |
| `+Ctrl` | Redimensionar |
| `Meta+1..5` | Escritorio virtual |
| `Meta+Tab` | Overview |
| `Meta+Shift+F` / `Meta+Ctrl+F` | Maximizar / pantalla completa |
| `Meta+Alt+M` | Layout monocle de Krohnkite |
| `Meta+Shift+T` | Tiling on/off (del escritorio actual) |
| `Meta+Shift+Space` | Layout de teclado us ⇄ es |
| `Meta+Shift+S` | Captura (Spectacle) |
| `Meta+Escape` | Cerrar sesión |

---

## Cómo modificar cada herramienta

### Neovim (LazyVim) — `~/.config/nvim/`

`EDITOR`/`VISUAL` (y por tanto git, lazygit, crontab) abren `nvim`; `vim` es
alias de `nvim`. El directorio se enlaza con `mkOutOfStoreSymlink` como el
resto: lazy.nvim reescribe `lazy-lock.json` y `:LazyExtras` reescribe
`lazyvim.json`, y ambos se versionan.

```
init.lua                 # require("config.lazy")
lazyvim.json             # extras activos (lo gestiona :LazyExtras)
lazy-lock.json           # commit fijado de cada plugin (lo gestiona :Lazy)
lua/config/
├── lazy.lua             # bootstrap de lazy.nvim, rocks off, rtp plugins off
├── options.lua          # basedpyright, scrolloff
└── keymaps.lua autocmds.lua
lua/plugins/
├── colorscheme.lua      # catppuccin-frappe
├── java.lua             # jdtls arranca con JDK 25, compila con 21
├── lang-web.lua         # html, cssls, emmet (LazyVim no trae extra)
├── lang-sql.lua         # postgres_lsp + sqlfluff --dialect=postgres
├── nix.lua              # LSPs que vienen de Nix, no de Mason
└── git.lua              # diffview (<leader>gv…)
```

**Qué viene de dónde.** Nix (`nix/home/packages.nix`) pone el editor y lo que
LazyVim invoca: `neovim`, `tree-sitter`, `ripgrep`, `fd`, `lazygit`, los
toolchains, y los LSPs que no funcionan desde Mason (`nil`, `marksman`,
`statix`, `nixfmt`). El resto de LSPs/DAPs/linters/formatters los instala
**Mason** en `~/.local/share/nvim/mason` y corren gracias a nix-ld. Si uno
falla al arrancar (`:LspInfo`, `:Mason`), se pasa a Nix y se marca
`mason = false` en `lua/plugins/nix.lua`.

**Java.** El jdtls actual exige Java 25 para *arrancar*; los proyectos siguen
compilando con 21. Los dos JDK se exponen en rutas fijas,
`~/.local/share/jdks/{21,25}` (`xdg.dataFile` en `packages.nix`), y
`lua/plugins/java.lua` los registra como runtimes `JavaSE-21` (por defecto) y
`JavaSE-25`.

**SQL / PostgreSQL.** `<leader>D` abre dadbod-ui; añade una conexión
`postgresql://user:pass@localhost:5432/db` y el buffer de query completa tablas
y columnas. Para que `postgres_lsp` haga chequeos contra el esquema, pon un
`postgres-language-server.jsonc` en la raíz del proyecto.

**Mantenimiento.** `:Lazy` (sync/update), `:Mason` (instalar/actualizar
herramientas), `:LazyExtras` (activar/desactivar extras), `:checkhealth`.
Tras actualizar plugins, commitea `lazy-lock.json`.


### btop / mpv / sioyek

Configuraciones tuyas pre-existentes; se despliegan sin modificar.

### Zsh — `~/.config/zsh/`

El `ZDOTDIR` apunta a `~/.config/zsh`, así que zsh lee toda su config desde ahí
en vez de `~/`. La config está **modularizada**: `.zshrc` carga los módulos con
`source "$ZDOTDIR/<archivo>"`.

```
.zshenv          # XDG dirs, EDITOR, MANPAGER, GPG_TTY, PATH (se lee siempre, primero)
.zshrc           # history, opts, completion, zoxide; orquesta los source de abajo
fzf.zsh          # FZF_DEFAULT_* + picker Ctrl+F sin ocultos
aliases.zsh      # eza/bat/rg, git, lf, stream
bindings.zsh     # keybinds custom (palabra adelante/atrás, historial, etc.)
plugins.zsh      # gestor mínimo: clona y carga los plugins
prompt.zsh       # starship
plugins/         # clones git auto-instalados — NO versionados (.gitignore)
```

**Plugins:** `plugins.zsh` clona en `$ZDOTDIR/plugins/` la primera vez que
arrancas un shell (autosuggestions, history-substring-search,
fast-syntax-highlighting). Por eso `plugins/` está en `.gitignore`. Actualizar:
`zplugin-update`.

**Aplicar cambios:** abre una shell nueva, o `exec zsh` / `source ~/.config/zsh/.zshrc`.

> **`ZDOTDIR` se fija fuera de `$HOME`.** Para que zsh lea su config desde
> `~/.config/zsh` hace falta un fichero de sistema. En Arch era un
> `sudo install` manual de `zsh/etc/zsh/zshenv` a `/etc/zsh/zshenv`; aquí lo
> declara `programs.zsh.shellInit` en
> [`nix/system/desktop.nix`](nix/system/desktop.nix), que escribe `/etc/zshenv`.
> Ya no hay ningún paso manual — y `zsh/etc/zsh/zshenv` queda como copia de
> referencia de la rama `master`.
>
> Ojo al orden: zsh lee `/etc/zshenv` → `$ZDOTDIR/.zshenv` → `/etc/zshrc` →
> `$ZDOTDIR/.zshrc`. `enableGlobalCompInit = false` evita que el `/etc/zshrc`
> de NixOS lance su propio `compinit`, porque de eso ya se encarga nuestro
> `.zshrc` con un dump propio bajo `$XDG_CACHE_HOME`.

---

## AppImages

El lanzador de KDE (Kickoff, KRunner con `Meta + Space`) solo
lista lo que haya en `~/.local/share/applications/*.desktop`. Un `.AppImage`
suelto no aparece ahí solo, hay que generarle la entrada.

`appimage-install` (`scripts/.local/bin/appimage-install`) hace los dos pasos:

```bash
appimage-install ~/Downloads/Algo-1.2.3-x86_64.AppImage
```

1. Mueve el binario a `~/Applications/` (convención: ahí viven todos, nada de
   dejarlos en `~/Downloads`).
2. Le hace `--appimage-extract` a un temporal para sacar el `.desktop` y el
   icono embebidos (son obligatorios en la raíz del squashfs por spec de
   AppImage) y con eso escribe:
   - `~/.local/share/applications/<slug>.desktop`, con `Exec=` apuntando al
     binario ya movido.
   - `~/.local/share/icons/appimages/<slug>.<png|svg>`, referenciado por ruta
     absoluta en `Icon=` — evita lidiar con convenciones de icon theme
     (`hicolor/<size>/apps/...`) para un solo icono de tamaño arbitrario.

Si la extracción falla (AppImage corrupta, o no es type-2) el `.desktop` se
genera igual con metadata mínima (nombre = nombre de archivo, icono genérico)
en vez de abortar. Pasa un segundo argumento para fijar el `Name` a mano:
`appimage-install archivo.AppImage "Mi App"`.

Ninguna de las tres rutas está enlazada por `nix/home/dotfiles.nix` — mismo
motivo de siempre: Steam ya escribe sus propios `.desktop` y
`.png` en esos mismos directorios (ver `Megabonk.desktop` et al.), así que
enlazar el directorio entero los pisaría o los metería al repo sin querer.
Son estado local, no fuente de verdad versionada.

**Requisito previo:** correr el binario a secas (`./Algo.AppImage`, lo que
hace `--appimage-extract` y luego el propio `Exec=` del .desktop) depende de
`programs.nix-ld` ([`nix/system/gaming.nix`](nix/system/gaming.nix)) para el
intérprete ELF y las libs de un FHS normal. Si una AppImage en particular
revienta con una lib que falta, el fix es añadirla a
`programs.nix-ld.libraries` ahí, no en este script.

---

## Discos extraíbles (USB)

**No hay automount.** Nada se monta solo al pinchar un USB — es deliberado, no
falta un daemon. El dueño del montaje es **udisks2**, y se maneja desde yazi.

### Desde yazi (la forma normal)

Abre yazi (`Meta + F`) y pulsa **`M`**. Se abre el panel del plugin
`mount.yazi` con todas las particiones del sistema:

| Tecla | Acción                         |
|-------|--------------------------------|
| `j` / `k` | Bajar / subir              |
| `m`   | Montar la partición            |
| `u`   | Desmontar                      |
| `e`   | Expulsar el disco (apaga el puerto) |
| `l`   | Entrar en el punto de montaje  |
| `q`   | Salir del panel                |

udisks2 monta en `/run/media/vgonz/<ETIQUETA>` (o el UUID si el disco no tiene
etiqueta). Al ser sesión local activa, polkit lo autoriza sin pedir contraseña.

**Desmonta siempre antes de tirar del USB** (`u` o `e`). FAT32 no tiene journal:
sacarlo con escrituras en vuelo corrompe la tabla.

### Desde la terminal

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT   # ver qué hay
udisksctl mount   -b /dev/sda1               # montar
udisksctl unmount -b /dev/sda1               # desmontar
udisksctl power-off -b /dev/sda              # expulsar (el disco, no la partición)
```

### Identificar el dispositivo correcto

**`/dev/sdX` no es estable y no tiene relación con el puerto físico.** El kernel
reparte `sda`, `sdb`… por orden de sondeo. El mismo pendrive en el mismo puerto
sale `sda` un día y `sdb` otro si algo llegó antes. Nunca escribas ni formatees
apuntando a `/dev/sdX` sin comprobar antes qué es:

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID,MOUNTPOINT   # qué hay y cómo se llama
ls -l /dev/disk/by-label/                         # por etiqueta  ← usa esto
ls -l /dev/disk/by-uuid/                          # por volume serial
ls -l /dev/disk/by-id/                            # por serial USB del fabricante
ls -l /dev/disk/by-path/                          # por puerto físico
```

`by-path` es el único atado al puerto (`pci-…-usb-0:1:…`): identifica *dónde*
está pinchado, no *qué* está pinchado. Útil para "el disco del puerto de atrás",
inútil para "mi pendrive de backups".

**Los pendrives baratos mienten o duplican el serial.** Los de VID genérico
(strings tipo `USB` / `Disk 2.0`) suelen traer el mismo serial en todo un lote,
o ninguno. Si dos comparten serial, udev genera el **mismo** nombre en `by-id`
y el symlink acaba apuntando solo a uno. El volume serial de FAT32 tampoco
salva: son 32 bits derivados de fecha+hora de formateo, y un lote formateado en
fábrica de una tirada puede repetirlo.

Conclusión: **para varios pendrives iguales, la etiqueta es el único
identificador fiable, porque la pones tú.** Ponle a cada uno una distinta y
márcalos físicamente igual.

### Formatos y encoding

FAT32 y exFAT guardan los nombres largos en UTF-16 por especificación. **La
opción de montaje que decide si eso viaja bien es `utf8`, no `iocharset`**, y
udisks2 la pone siempre. Con el locale `en_US.UTF-8` de esta máquina los
acentos, las ñ y hasta el japonés hacen round-trip byte a byte — verificado
sobre este pendrive.

`iocharset` solo gobierna los nombres cortos 8.3 cuando `utf8` está activo, así
que ver `iocharset=ascii` en la lista de `findmnt` no es un problema: es el
valor por defecto del kernel, inerte. Aparece igual en el montaje del USB y en
el de `/boot`, y ninguno de los dos destroza nada. El mojibake haría falta un
montaje **sin** `utf8` y con un `iocharset` no-UTF-8 — no es el caso aquí ni hay
que tocar nada para evitarlo.

`exfat` no tiene ni opción `iocharset` — su driver habla UTF-8 siempre.

Al formatear uno nuevo:

| Filesystem | Cuándo                                                       |
|------------|--------------------------------------------------------------|
| **FAT32**  | Solo si todos los ficheros son < 4 GiB. Lo lee absolutamente todo (hardware viejo, firmware UEFI). |
| **exFAT**  | **Por defecto para cualquier cosa con vídeo o ISOs.** Sin límite práctico de tamaño. Win Vista SP1+, macOS 10.6.5+, Linux 5.4+, Android 13+. |
| **ext4**   | Solo para uso exclusivo en este PC. Ilegible fuera de Linux. |

> **El límite de 4 GiB de FAT32 falla en silencio.** Al copiar un fichero mayor,
> el gestor de ficheros (yazi incluido) puede terminar sin error visible y dejar
> el destino **truncado a exactamente 4 294 967 295 bytes** (`2^32 - 1`). Un
> `.mkv` cortado así se abre y se reproduce con normalidad — simplemente se
> acaba antes de tiempo — así que la inspección visual no lo detecta. Si ves ese
> número exacto como tamaño de fichero, es esto.

### Validar una copia

Nunca te fíes de "se ve todo". Compara nombres y tamaños, y el contenido de lo
grande:

```bash
# 1. estructura y tamaños
cd ~/origen && find . -type f -printf '%P\t%s\n' | sort > /tmp/src.txt
cd /run/media/vgonz/ETIQUETA && find . -type f -printf '%P\t%s\n' | sort > /tmp/dst.txt
diff /tmp/src.txt /tmp/dst.txt        # vacío = mismos ficheros, mismos bytes

# 2. contenido byte a byte (lento en USB 2.0: ~30 MB/s de techo)
cmp origen/fichero /run/media/vgonz/ETIQUETA/fichero && echo IDÉNTICO
```

Para copiar, mejor `rsync -a --info=progress2 ~/origen/ /run/media/vgonz/ETIQUETA/destino/`:
da código de salida fiable y es reanudable, a diferencia del copiar/pegar de la TUI.

```bash
sudo mkfs.vfat -F 32 -n ETIQUETA /dev/sdX1   # FAT32 (etiqueta: 11 chars, mayúsculas)
sudo mkfs.exfat -n etiqueta /dev/sdX1        # exFAT
sudo fatlabel /dev/sdX1 ETIQUETA             # renombrar FAT32 sin formatear (desmontado)
fatlabel /dev/sdX1                           # leer la etiqueta actual
```

`fatlabel` escribe 11 bytes en dos sitios (el BPB del boot sector y una entrada
de volumen en el directorio raíz) y no toca ni los datos ni el volume serial.
La etiqueta se codifica en **codepage 850**, no en UTF-8: nada de acentos ni ñ
ahí, aunque en los nombres de fichero vayan perfectos. `by-label` no refleja el
cambio hasta que repinchas o corres `sudo udevadm trigger`.

---

## Troubleshooting

- **Un cambio en la config de KDE no se aplica**: si está declarado en
  `nix/home/plasma/default.nix`, plasma-manager lo vuelve a escribir en cada
  activación — cámbialo ahí, no en System Settings. Algunos cambios (KWin,
  atajos) piden cerrar sesión.
- **Los colores no siguen al wallpaper**: `rice-theme` a mano en una terminal
  para ver la salida de matugen. Si btop/yazi se quejan de que no existe el
  tema `matugen` o starship sale sin colores, es que `rice-theme` no ha corrido
  todavía en este `$HOME`.
- **Texto borroso en apps X11 (p. ej. Sioyek)**: con escalado fraccional, KDE
  dibuja las apps XWayland a tamaño lógico y las amplía como bitmap. System
  Settings → Display → *Legacy Applications (X11)* → "Apply scaling
  themselves" las deja a píxel nativo; las variables `QT_*` del wrapper
  `nix/pkgs/sioyek-hidpi.nix` hacen que Sioyek reescale su UI.
- **Un binario descargado a mano no arranca** (`No such file or directory` sobre
  un ejecutable que existe): espera `/lib64/ld-linux-x86-64.so.2`, que no existe
  en NixOS. Usa el paquete de nixpkgs o un devShell; `programs.nix-ld`
  (`nix/system/gaming.nix`) cubre lo habitual.
- **Google Cast no detecta la TV** (y el móvil en la misma WiFi sí): es el
  firewall de este equipo, no la red. El descubrimiento (mDNS y SSDP) contesta
  al *grupo multicast* o desde la IP del dispositivo, nunca al socket que
  preguntó, así que conntrack no empareja la respuesta con la consulta y
  `nixos-fw` la rechaza — la pregunta sale y la respuesta se tira. Lo abre
  [`nix/system/networking.nix`](nix/system/networking.nix), **solo en
  `wlp2s0`**: UDP 5353 (mDNS), 1900 (SSDP/DIAL) y el rango efímero
  32768-60999 (respuestas unicast a preguntas multicast). Comprobar sin abrir
  el navegador: `avahi-browse -rt _googlecast._tcp` debe listar la TV en un par
  de segundos. Los puertos 8008/8009 TCP que suele recomendar internet son de
  la *tele*, no hay nada que abrir para ellos aquí.
- Más troubleshooting específico de NixOS (rollback, primer arranque):
  **[INSTALL.md](INSTALL.md#troubleshooting)**.
