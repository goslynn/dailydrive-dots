# dotfiles

A **KDE Plasma 6** (Wayland) setup on **NixOS**, with Krohnkite tiling and
colours taken from the wallpaper by matugen. All the configuration lives here:
the dotfiles and, in `nix/`, the system declaration.

> **`nixos` branch.** The `master` branch is the Arch + GNU stow (Hyprland)
> version.
>
> **Installing from scratch?** → **[INSTALL.md](INSTALL.md)**. This guide
> assumes a system already set up and explains how to change each piece.

---

## Contents

- [Deployment](#deployment)
- [Included packages](#included-packages)
- [Desktop: Plasma + Krohnkite + matugen + Material 3](#desktop-plasma--krohnkite--matugen--material-3)
- [Keybindings](#keybindings)
- [How to change each tool](#how-to-change-each-tool)
- [AppImages](#appimages)
- [Removable drives (USB)](#removable-drives-usb)
- [Repo rules](#repo-rules)
- [Troubleshooting](#troubleshooting)

---

## Deployment

Each subdirectory of `~/.dotfiles/` mirrors the layout of its target in
`$HOME`, inherited from the stow layout and kept as is:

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

The symlinks are created by **home-manager**, declared in
[`nix/home/dotfiles.nix`](nix/home/dotfiles.nix). It links with
`mkOutOfStoreSymlink`, so `~/.config/nvim` points at
`~/.dotfiles/nvim/.config/nvim` — a real, **writable** file, not a read-only
symlink into `/nix/store`.

That is deliberate: btop rewrites its `btop.conf` on exit, lazy.nvim rewrites
`lazy-lock.json` and `:LazyExtras` rewrites `lazyvim.json`. Against the store
all of those writes would fail.

**In practice:**

- Editing in `~/.dotfiles/` or in `~/.config/` is the same thing: it is the
  same file. Changing a config **needs no rebuild**.
- Whatever those apps rewrite shows up in `git status`. That is expected.
- **`~/.dotfiles` is a dependency of the environment.** If you move or delete
  the repo, the configs are left dangling.

**KDE**'s config is the exception: it is not linked files but plasma-manager
options in [`nix/home/plasma/default.nix`](nix/home/plasma/default.nix),
written to `kdeglobals`, `kwinrc`, `kglobalshortcutsrc`… on activation.
Whatever you change in System Settings survives the next
`nixos-rebuild switch` only if it is not declared there.

**Adding a new tool** (example `foo`):

```bash
mkdir -p ~/.dotfiles/foo/.config/foo
mv ~/.config/foo/* ~/.dotfiles/foo/.config/foo/
rmdir ~/.config/foo
# and declare the link in nix/home/dotfiles.nix:
#   "foo".source = link "foo/.config/foo";
sudo nixos-rebuild switch --flake ~/.dotfiles#laptop
```

---

## Included packages

| Package       | What it holds                                      |
|---------------|----------------------------------------------------|
| `scripts`     | `~/.local/bin/`: `appimage-install`                |
| `git`         | Git config (only `ignore`; identity is not versioned) |
| `zsh`         | Shell: `.zshrc`, `.zshenv` and modules (ZDOTDIR in `~/.config/zsh`) |
| `yazi`        | TUI file manager + `mount` plugin (removable drives) |
| `nvim`        | Neovim + LazyVim (IDE: Java, Python, JS/TS, HTML/CSS, Go, SQL) |
| `btop` `mpv`  | System monitor, player                             |
| `sioyek`      | PDF reader                                         |
| `brave-origin`| Launch flags (inert on NixOS, see `nix/home/packages.nix`) |
| `ghostty`     | Terminal: no title bar, background at 90 %         |
| `xdg-misc`    | `mimeapps.list`, file chooser (yazi through the portal) |
| `nix/`        | System declaration (not linked into `$HOME`)       |

**yazi is the file manager for everything**: opening folders
(`inode/directory` in `mimeapps.list`), Brave's "show in folder" (Dolphin is
not installed) and every app's open/save dialogs, which go through
`xdg-desktop-portal-termfilechooser` to ghostty+yazi (see
`nix/system/desktop.nix`).

The **prompt (starship)** is not here: the whole config is a matugen template
in `nix/home/plasma/matugen/starship.toml` (see
[Desktop](#desktop-plasma--krohnkite--matugen--material-3)).

**Sioyek's HiDPI scaling** is a wrapper declared in
[`nix/pkgs/sioyek-hidpi.nix`](nix/pkgs/sioyek-hidpi.nix), which sets
`QT_AUTO_SCREEN_SCALE_FACTOR` and `QT_ENABLE_HIGHDPI_SCALING` on the binary.

---

## Desktop: Plasma + Krohnkite + matugen + Material 3

| Piece | Where |
|---|---|
| Plasma, SDDM, Krohnkite, system services, fonts | `nix/system/desktop.nix` |
| The rice (shortcuts, panel, fonts, Krohnkite, matugen) with plasma-manager | `nix/home/plasma/default.nix` |
| matugen templates (KDE, btop, yazi, starship) and seed colours | `nix/home/plasma/matugen/` |
| gsettings (dark mode for GTK4/libadwaita) | `nix/home/theming.nix` |

**Colour.** `rice-theme` runs on every login: it sets the chosen wallpaper,
matugen derives a Material 3 scheme from it and renders the templates in
`nix/home/plasma/matugen/`:

| Template | Ends up in |
|---|---|
| `Matugen.colors` | `~/.local/share/color-schemes/` → KDE/Qt, and GTK through Breeze-GTK |
| `btop.theme` | `~/.config/btop/themes/matugen.theme` |
| `yazi-flavor.toml`, `yazi-tmtheme.xml` | `~/.config/yazi/flavors/matugen.yazi/` |
| `starship.toml` | `~/.config/starship.toml` (the prompt's whole config) |

The templates are read from `~/.dotfiles`, not from the store: **edit one and
run `rice-theme`**, no rebuild. That includes changing the prompt: edit the
template, not `~/.config/starship.toml`, which is rewritten on every login.
The btop and yazi files land inside the repo through the links and are in
`.gitignore`. btop and yazi pick up new colours when reopened; starship, on
the next prompt.

**Wallpaper.** Changing it is permanent, no rebuild:

- **Meta+Shift+D** opens yazi (floating) in `~/Pictures/Wallpapers/`; Enter
  on an image applies it, `q` cancels.
- `rice-theme <image>` does the same from the terminal.

Both leave `~/.local/state/rice/wallpaper` linked to the image, and every
login re-applies it. The `wallpaper` variable in
`nix/home/plasma/default.nix` is only used while that link does not exist or
points at a deleted file. Don't change the background from System Settings:
the colours don't follow it and the next login brings the chosen one back.

**Material 3.** Besides colour:

| Piece | What | Where |
|---|---|---|
| Typography | Google Sans Flex for the interface (window titles in Medium), Roboto Flex for small text and as fontconfig's `sans-serif` | `nix/pkgs/google-sans-flex.nix`, `fonts` in `nix/home/plasma/default.nix` |
| Windows and widgets | Klassy: circular buttons with Material glyphs, 12 px corners on windows and 8 px on controls, no borders or separator | `configFile."klassy/klassyrc"` in `nix/home/plasma/default.nix` |

**Tiling, per desktop.** Each virtual desktop has its own state.
`Meta+Shift+T` toggles the current desktop between tiling and floating
(Krohnkite's *Floating* layout, patched so it goes back to the previous
layout; see `nix/system/desktop.nix`). Whatever you open on or move to a
floating desktop floats; whatever you move to a tiling one joins the tiling.
The state lives in memory: at login every desktop starts tiled.
`Meta+Shift+W` floats every window on the current screen and `Meta+W` just
one.

**Monitors** are managed by KScreen (System Settings → Display); nothing is
declared.

---

## Keybindings

`Meta` = the Windows key. Everything lives in `nix/home/plasma/default.nix`.

| Shortcut | Action |
|---|---|
| `Meta+T` | ghostty |
| `Meta+F` | yazi (in ghostty) |
| `Meta+B` | Brave |
| `Meta+M` | btop (in ghostty) |
| `Meta+Shift+D` | Change wallpaper (yazi in ~/Pictures/Wallpapers) |
| `Meta+Space` | KRunner |
| `Meta+Q` | Close window |
| `Meta+H/J/K/L`, `Meta+arrows` | Focus |
| `+Shift` | Move window |
| `+Ctrl` | Resize |
| `Meta+1..5` | Virtual desktop |
| `Meta+Shift+1..5` | Move window to that desktop and follow it |
| `Meta+Tab` | Overview |
| `Meta+Shift+F` / `Meta+Ctrl+F` | Maximise / full screen |
| `Meta+Alt+M` | Krohnkite monocle layout |
| `Meta+Shift+T` | Tiling on/off (current desktop) |
| `Meta+Shift+Space` | Keyboard layout us ⇄ es |
| `Meta+S` | Full screenshot (saved and copied) |
| `Meta+Shift+S` | Region screenshot |
| `Meta+Ctrl+Shift+S` | Region screenshot, then edit |
| `Meta+Escape` | Log out |

---

## How to change each tool

### Neovim (LazyVim) — `~/.config/nvim/`

`EDITOR`/`VISUAL` (and so git, lazygit, crontab) open `nvim`; `vim` is an
alias for `nvim`. The directory is linked with `mkOutOfStoreSymlink` like the
rest: lazy.nvim rewrites `lazy-lock.json` and `:LazyExtras` rewrites
`lazyvim.json`, and both are versioned.

```
init.lua                 # require("config.lazy")
lazyvim.json             # active extras (managed by :LazyExtras)
lazy-lock.json           # pinned commit of each plugin (managed by :Lazy)
lua/config/
├── lazy.lua             # lazy.nvim bootstrap, rocks off, rtp plugins off
├── options.lua          # basedpyright, scrolloff
└── keymaps.lua autocmds.lua
lua/plugins/
├── colorscheme.lua      # onedark (catppuccin-frappe still installed)
├── java.lua             # jdtls starts on JDK 25, compiles with 21
├── lang-web.lua         # html, cssls, emmet (LazyVim has no extra)
├── lang-sql.lua         # postgres_lsp + sqlfluff --dialect=postgres
├── nix.lua              # LSPs that come from Nix, not Mason
└── git.lua              # diffview (<leader>gv…)
```

**What comes from where.** Nix (`nix/home/packages.nix`) provides the editor
and what LazyVim shells out to: `neovim`, `tree-sitter`, `ripgrep`, `fd`,
`lazygit`, the toolchains, and the LSPs that don't work from Mason (`nixd`,
`marksman`, `statix`, `nixfmt`). nixd evaluates this flake, so it completes
the real NixOS / home-manager / plasma-manager options. The remaining LSPs/DAPs/linters/formatters
are installed by **Mason** into `~/.local/share/nvim/mason` and run thanks to
nix-ld. If one fails to start (`:LspInfo`, `:Mason`), it moves to Nix and is
marked `mason = false` in `lua/plugins/nix.lua`.

**Java.** Current jdtls needs Java 25 to *start*; projects still compile with
21. Both JDKs are exposed at fixed paths, `~/.local/share/jdks/{21,25}`
(`xdg.dataFile` in `packages.nix`), and `lua/plugins/java.lua` registers them
as the `JavaSE-21` (default) and `JavaSE-25` runtimes.

**SQL / PostgreSQL.** `<leader>D` opens dadbod-ui; add a connection
`postgresql://user:pass@localhost:5432/db` and the query buffer completes
tables and columns. For `postgres_lsp` to check against the schema, put a
`postgres-language-server.jsonc` at the project root.

**Maintenance.** `:Lazy` (sync/update), `:Mason` (install/update tools),
`:LazyExtras` (enable/disable extras), `:checkhealth`. After updating
plugins, commit `lazy-lock.json`.


### btop / mpv / sioyek

Pre-existing configs of yours; deployed unchanged.

### Zsh — `~/.config/zsh/`

`ZDOTDIR` points at `~/.config/zsh`, so zsh reads its whole config from there
instead of `~/`. The config is **modular**: `.zshrc` loads the modules with
`source "$ZDOTDIR/<file>"`.

```
.zshenv          # XDG dirs, EDITOR, MANPAGER, GPG_TTY, PATH (always read, first)
.zshrc           # history, opts, completion, zoxide; orchestrates the sources below
fzf.zsh          # FZF_DEFAULT_* + Ctrl+F picker without hidden files
aliases.zsh      # eza/bat/rg, git, lf, stream
bindings.zsh     # custom keybinds (word forward/back, history, etc.)
plugins.zsh      # minimal manager: clones and loads the plugins
prompt.zsh       # starship
plugins/         # auto-installed git clones — NOT versioned (.gitignore)
```

**Plugins:** `plugins.zsh` clones into `$ZDOTDIR/plugins/` the first time you
start a shell (autosuggestions, history-substring-search,
fast-syntax-highlighting). That is why `plugins/` is in `.gitignore`. To
update: `zplugin-update`.

**Applying changes:** open a new shell, or `exec zsh` /
`source ~/.config/zsh/.zshrc`.

> **`ZDOTDIR` is set outside `$HOME`.** For zsh to read its config from
> `~/.config/zsh` a system file is needed. On Arch it was a manual
> `sudo install` of `zsh/etc/zsh/zshenv` to `/etc/zsh/zshenv`; here it is
> declared by `programs.zsh.shellInit` in
> [`nix/system/desktop.nix`](nix/system/desktop.nix), which writes
> `/etc/zshenv`. There is no manual step any more — and `zsh/etc/zsh/zshenv`
> stays as a reference copy from the `master` branch.
>
> Mind the order: zsh reads `/etc/zshenv` → `$ZDOTDIR/.zshenv` →
> `/etc/zshrc` → `$ZDOTDIR/.zshrc`. `enableGlobalCompInit = false` stops
> NixOS's `/etc/zshrc` from running its own `compinit`, because our `.zshrc`
> already does that with its own dump under `$XDG_CACHE_HOME`.

---

## AppImages

KDE's launcher (Kickoff, KRunner with `Meta + Space`) only lists what is in
`~/.local/share/applications/*.desktop`. A loose `.AppImage` does not show up
there by itself; its entry has to be generated.

`appimage-install` (`scripts/.local/bin/appimage-install`) does both steps:

```bash
appimage-install ~/Downloads/Something-1.2.3-x86_64.AppImage
```

1. Moves the binary to `~/Applications/` (convention: they all live there,
   none left in `~/Downloads`).
2. Runs `--appimage-extract` into a temp dir to get the embedded `.desktop`
   and icon (mandatory at the squashfs root per the AppImage spec) and with
   that writes:
   - `~/.local/share/applications/<slug>.desktop`, with `Exec=` pointing at
     the moved binary.
   - `~/.local/share/icons/appimages/<slug>.<png|svg>`, referenced by
     absolute path in `Icon=` — avoids dealing with icon theme conventions
     (`hicolor/<size>/apps/...`) for a single icon of arbitrary size.

If extraction fails (corrupt AppImage, or not type-2) the `.desktop` is still
generated with minimal metadata (name = file name, generic icon) instead of
aborting. Pass a second argument to set `Name` by hand:
`appimage-install file.AppImage "My App"`.

None of the three paths is linked by `nix/home/dotfiles.nix` — the usual
reason: Steam already writes its own `.desktop` and `.png` files into those
same directories (see `Megabonk.desktop` et al.), so linking the whole
directory would clobber them or pull them into the repo by accident. They are
local state, not a versioned source of truth.

**Prerequisite:** running the bare binary (`./Something.AppImage`, which is
what `--appimage-extract` and then the .desktop's own `Exec=` do) depends on
`programs.nix-ld` ([`nix/system/gaming.nix`](nix/system/gaming.nix)) for the
ELF interpreter and the libs of a normal FHS. If a particular AppImage
crashes on a missing lib, the fix is adding it to `programs.nix-ld.libraries`
there, not in this script.

---

## Removable drives (USB)

**There is no automount.** Nothing mounts by itself when a USB stick is
plugged in — on purpose, not a missing daemon. The owner of mounting is
**udisks2**, driven from yazi.

### From yazi (the normal way)

Open yazi (`Meta + F`) and press **`M`**. The `mount.yazi` plugin's panel
opens with every partition on the system:

| Key   | Action                         |
|-------|--------------------------------|
| `j` / `k` | Down / up                  |
| `m`   | Mount the partition            |
| `u`   | Unmount                        |
| `e`   | Eject the drive (powers off the port) |
| `l`   | Enter the mount point          |
| `q`   | Leave the panel                |

udisks2 mounts at `/run/media/vgonz/<LABEL>` (or the UUID if the drive has no
label). Being a local active session, polkit allows it without a password.

**Always unmount before pulling the stick** (`u` or `e`). FAT32 has no
journal: removing it with writes in flight corrupts the table.

### From the terminal

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT   # see what's there
udisksctl mount   -b /dev/sda1               # mount
udisksctl unmount -b /dev/sda1               # unmount
udisksctl power-off -b /dev/sda              # eject (the drive, not the partition)
```

### Identifying the right device

**`/dev/sdX` is not stable and has nothing to do with the physical port.**
The kernel hands out `sda`, `sdb`… in probe order. The same stick in the same
port is `sda` one day and `sdb` another if something got there first. Never
write to or format a `/dev/sdX` without checking what it is first:

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID,MOUNTPOINT   # what's there and its name
ls -l /dev/disk/by-label/                         # by label  ← use this
ls -l /dev/disk/by-uuid/                          # by volume serial
ls -l /dev/disk/by-id/                            # by the vendor's USB serial
ls -l /dev/disk/by-path/                          # by physical port
```

`by-path` is the only one tied to the port (`pci-…-usb-0:1:…`): it identifies
*where* something is plugged in, not *what*. Useful for "the drive in the back
port", useless for "my backup stick".

**Cheap sticks lie about or duplicate their serial.** Generic-VID ones
(strings like `USB` / `Disk 2.0`) often carry the same serial across a whole
batch, or none. If two share a serial, udev generates the **same** `by-id`
name and the symlink ends up pointing at only one. FAT32's volume serial does
not save you either: it is 32 bits derived from the format date+time, and a
batch formatted at the factory in one go can repeat it.

Conclusion: **for several identical sticks, the label is the only reliable
identifier, because you set it.** Give each one a different label and mark
them physically to match.

### Formats and encoding

FAT32 and exFAT store long names in UTF-16 by specification. **The mount
option that decides whether that round-trips is `utf8`, not `iocharset`**,
and udisks2 always sets it. With this machine's `en_US.UTF-8` locale,
accented letters and even Japanese round-trip byte for byte — verified on
this stick.

`iocharset` only governs short 8.3 names when `utf8` is on, so seeing
`iocharset=ascii` in `findmnt` is not a problem: it is the kernel's inert
default. It shows up the same on the USB mount and on `/boot`, and neither
mangles anything. Mojibake would take a mount **without** `utf8` and with a
non-UTF-8 `iocharset` — not the case here, and nothing needs touching to
avoid it.

`exfat` doesn't even have an `iocharset` option — its driver always speaks
UTF-8.

When formatting a new one:

| Filesystem | When                                                         |
|------------|--------------------------------------------------------------|
| **FAT32**  | Only if every file is < 4 GiB. Absolutely everything reads it (old hardware, UEFI firmware). |
| **exFAT**  | **Default for anything with video or ISOs.** No practical size limit. Win Vista SP1+, macOS 10.6.5+, Linux 5.4+, Android 13+. |
| **ext4**   | Only for use on this PC alone. Unreadable outside Linux.    |

> **FAT32's 4 GiB limit fails silently.** Copying a larger file, the file
> manager (yazi included) may finish with no visible error and leave the
> target **truncated to exactly 4 294 967 295 bytes** (`2^32 - 1`). An `.mkv`
> cut that way opens and plays normally — it just ends early — so a visual
> check won't catch it. If you see that exact number as a file size, this is
> it.

### Validating a copy

Never trust "everything shows up". Compare names and sizes, and the content
of the big ones:

```bash
# 1. structure and sizes
cd ~/source && find . -type f -printf '%P\t%s\n' | sort > /tmp/src.txt
cd /run/media/vgonz/LABEL && find . -type f -printf '%P\t%s\n' | sort > /tmp/dst.txt
diff /tmp/src.txt /tmp/dst.txt        # empty = same files, same bytes

# 2. byte-for-byte content (slow on USB 2.0: ~30 MB/s ceiling)
cmp source/file /run/media/vgonz/LABEL/file && echo IDENTICAL
```

To copy, prefer `rsync -a --info=progress2 ~/source/ /run/media/vgonz/LABEL/target/`:
it gives a reliable exit code and can resume, unlike the TUI's copy/paste.

```bash
sudo mkfs.vfat -F 32 -n LABEL /dev/sdX1   # FAT32 (label: 11 chars, upper case)
sudo mkfs.exfat -n label /dev/sdX1        # exFAT
sudo fatlabel /dev/sdX1 LABEL             # rename FAT32 without formatting (unmounted)
fatlabel /dev/sdX1                        # read the current label
```

`fatlabel` writes 11 bytes in two places (the boot sector's BPB and a volume
entry in the root directory) and touches neither the data nor the volume
serial. The label is encoded in **codepage 850**, not UTF-8: no accented
letters there, even though they are fine in file names. `by-label` does not
reflect the change until you replug or run `sudo udevadm trigger`.

---

## Repo rules

Formatting, lints and a few house rules (English only; no hard-coded colours
outside `nix/home/plasma/matugen/`) are defined once in
[`nix/checks.nix`](nix/checks.nix):

- `nix fmt` formats the tree.
- `nix flake check` runs every rule over every file.
- `nix develop` (once) installs the same rules as a git pre-commit hook.

[`CLAUDE.md`](CLAUDE.md) describes how changes are applied and verified, with
the procedures in `.claude/skills/`.

---

## Troubleshooting

- **A change to KDE's config does not apply**: if it is declared in
  `nix/home/plasma/default.nix`, plasma-manager writes it again on every
  activation — change it there, not in System Settings. Some changes (KWin,
  shortcuts) need a log out.
- **The colours don't follow the wallpaper**: run `rice-theme` by hand in a
  terminal to see matugen's output. If btop/yazi complain that the `matugen`
  theme does not exist or starship has no colours, `rice-theme` has not run
  yet in this `$HOME`.
- **Blurry text in X11 apps (e.g. Sioyek)**: with fractional scaling, KDE
  draws XWayland apps at logical size and upscales them as a bitmap. System
  Settings → Display → *Legacy Applications (X11)* → "Apply scaling
  themselves" leaves them at native pixels; the `QT_*` variables of the
  `nix/pkgs/sioyek-hidpi.nix` wrapper make Sioyek rescale its UI.
- **A hand-downloaded binary won't start** (`No such file or directory` on an
  executable that exists): it expects `/lib64/ld-linux-x86-64.so.2`, which
  does not exist on NixOS. Use the nixpkgs package or a devShell;
  `programs.nix-ld` (`nix/system/gaming.nix`) covers the usual cases.
- **Google Cast does not find the TV** (while the phone on the same Wi-Fi
  does): it is this machine's firewall, not the network. Discovery (mDNS and
  SSDP) answers to the *multicast group* or from the device's IP, never to the
  socket that asked, so conntrack does not pair the reply with the query and
  `nixos-fw` drops it — the question goes out and the answer is thrown away.
  [`nix/system/networking.nix`](nix/system/networking.nix) opens it, **only on
  `wlp2s0`**: UDP 5353 (mDNS), 1900 (SSDP/DIAL) and the ephemeral range
  32768-60999 (unicast replies to multicast questions). To check without
  opening the browser: `avahi-browse -rt _googlecast._tcp` should list the TV
  within a couple of seconds. The TCP ports 8008/8009 the internet usually
  recommends belong to the *TV*; there is nothing to open for them here.
- More NixOS-specific troubleshooting (rollback, first boot):
  **[INSTALL.md](INSTALL.md#troubleshooting)**.
