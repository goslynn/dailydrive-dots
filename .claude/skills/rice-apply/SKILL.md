---
name: rice-apply
description: Apply and verify a change to this NixOS/KDE dotfiles repo — decide whether it needs no rebuild, a sudo-free home-manager activation, or a password-approved system test, run it, reload what changed, then make it permanent once the user confirms. Use after editing anything under nix/, a linked dotfile, a matugen template, or before committing ricing work.
---

# rice-apply

Edit → apply the smallest thing that makes the change live → verify → ask →
make permanent. Never leave a change "applied" without having looked at it.

## 1. Pick the path

| What changed | Path |
|---|---|
| A dotfile linked with `mkOutOfStoreSymlink` (`nix/home/dotfiles.nix`: btop, yazi, zsh, git, mpv, sioyek, ghostty, nvim, termfilechooser, mimeapps, scripts) | **None.** The edit is already live; reload the app (table below) |
| A matugen template (`nix/home/plasma/matugen/`) | **None.** Run `rice-theme` |
| `nix/home/**` except new/removed `home.packages` | **Home**: `scripts/hm-apply` (no sudo) |
| `home.packages`, `nix/system/**`, `nix/hosts/**`, `nix/pkgs/**`, `flake.nix`/`flake.lock` | **System**: `nixos-rebuild test` with password |

When unsure, run `scripts/hm-apply --dry` first: it builds, shows the `nvd`
diff and changes nothing. If the change is home-only but adds packages,
hm-apply says so and prints where to run the new binaries from until a system
test puts them on PATH.

## 2. Apply

**Home** (sudo-free, reverts on reboot until a switch):

```sh
.claude/skills/rice-apply/scripts/hm-apply
```

**System** — tell the user a KDE password dialog is about to appear, then:

```sh
nixos-rebuild test --flake ~/.dotfiles#laptop --elevate run0
```

It builds as the user and elevates only the activation through polkit (the
dialog shows the command). The dialog gives up after ~25 s ("Failed to start
transient service unit: Connection timed out", nothing applied): make sure
the user is at the screen before launching, and if it times out, ask before
retrying. The user can also run it themselves — always with
`--flake ~/.dotfiles#laptop`; without it nixos-rebuild looks for a
non-existent `nixos-config`. `test` adds no boot entry: a reboot reverts it.
Fallback if run0 ever fails: `NIX_SUDOOPTS=-A SUDO_ASKPASS=$(command -v
ksshaskpass) nixos-rebuild test --flake ~/.dotfiles#laptop --elevate sudo`.
Never add NOPASSWD rules or global sudo timestamps.

New files must be visible to the flake: `git add -N <file>` before building.

## 3. Reload what changed

| Changed | Reload |
|---|---|
| kwinrc, Klassy, window rules, Krohnkite options | `qdbus org.kde.KWin /KWin reconfigure` |
| A KWin script's code | `.claude/skills/plasma-dev/scripts/kwin-script-dev <dir>` |
| Panels, widgets, plasma-appletsrc | `systemctl --user restart plasma-plasmashell.service` |
| Global shortcuts | kglobalaccel runs inside KWin on Wayland; check with `qdbus org.kde.kglobalaccel /component/<comp> org.kde.kglobalaccel.Component.shortcutNames`, and if a change doesn't take, it needs a re-login (ask the user) |
| Colours, wallpaper | `rice-theme` (or `rice-theme <image>`) |
| Fonts, kdeglobals | already applied; running apps pick it up on restart |
| ghostty config | `ghostty +validate-config`, then a new window |

## 4. Verify, then ask

Check state without pixels first — it's exact and private:
`kreadconfig6 --file <rc> --group <g> --key <k>`,
`qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.dumpCurrentLayoutJS`,
`kdotool search ... getwindowgeometry`, `journalctl --user -b _COMM=plasmashell`
(or `_COMM=kwin_wayland`).

Then look, with the **rice-look** skill, and show the user the result. Only
the user decides whether it looks right — describe what you see and ask.

## 5. Make it permanent (when the user confirms)

```sh
nixos-rebuild switch --flake ~/.dotfiles#laptop --elevate run0
```

Needed for home changes too: the system closure carries the home-manager
generation that runs at boot. Then commit (English message, see CLAUDE.md).
