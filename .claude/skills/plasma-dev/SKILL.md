---
name: plasma-dev
description: Develop and debug the KDE Plasma side of this repo — look up plasma-manager/home-manager options as this flake evaluates them, turn GUI tweaks into Nix declarations, hot-reload KWin scripts, run plasmoids standalone, and read Plasma/KWin logs. Use when writing plasma-manager config, a KWin script (follow-to-desktop, Krohnkite patches) or a plasmoid (workspaces).
---

# plasma-dev

Scripts live in `.claude/skills/plasma-dev/scripts/`.

## Options: never guess a name

- NixOS / home-manager / nixpkgs: the `nixos` MCP server (mcp-nixos).
- plasma-manager and anything else this flake imports:
  `scripts/hm-opt programs.plasma.kwin` lists children;
  `scripts/hm-opt programs.plasma.kwin.tiling.padding` prints type, default
  and description. Evaluates the real flake, so it matches the pinned version.

When plasma-manager has no option for a key, use
`programs.plasma.configFile."<rc>"."<Group>".<Key>` (see powerdevilrc and
klassyrc in `nix/home/plasma/default.nix`).

## GUI tweak → declaration

```sh
scripts/kde-rc-diff snap   # before
# user (or you, in the isolated session) changes it in System Settings
scripts/kde-rc-diff diff   # which rc file / group / key changed
```

Declare exactly those keys, apply (rice-apply), and confirm the diff is gone.
For a full dump of current state: `nix run github:nix-community/plasma-manager`
(rc2nix).

## KWin scripts

Source in `nix/home/plasma/<name>/` (metadata.json + contents/code/).

```sh
scripts/kwin-script-dev nix/home/plasma/follow-to-desktop   # load repo copy
scripts/kwin-script-dev --restore followtodesktop           # back to installed
```

`print()` output shows in the journal (the script shows it after loading);
follow live with `journalctl --user -f _COMM=kwin_wayland`. The debug console
(`qdbus org.kde.KWin /KWin org.kde.KWin.showDebugConsole`) opens on the live
desktop — ask first.

Krohnkite is packaged with local patches (`nix/pkgs/krohnkite-*.patch`,
applied in `nix/system/desktop.nix`): changes there are system rebuilds.

## Plasmoids

Source in `nix/home/plasma/<name>/` (Id in metadata.json = installed
directory name). Run it standalone, in the isolated session (rice-look level 1):

```sh
plasmoidviewer -a nix/home/plasma/workspaces -f horizontal -l topedge -s 600x60
```

QML errors print to stderr of plasmoidviewer; in the real panel they go to
`journalctl --user -b _COMM=plasmashell`. Inspect the live panel layout
without pixels:
`qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.dumpCurrentLayoutJS`.
