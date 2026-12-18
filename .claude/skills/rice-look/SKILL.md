---
name: rice-look
description: See the result of a ricing change on KDE Plasma — read state without pixels, test visuals in an isolated virtual KWin session, and take live-desktop screenshots only with the user's go-ahead. Use whenever a change has a visual effect (panel, widgets, decorations, colours, fonts, tiling) or the user asks to look at the desktop.
---

# rice-look

Cheapest and most private first. Stop at the first level that answers the
question.

## Level 0 — state, no pixels

See step 4 of the rice-apply skill: `kreadconfig6`, `dumpCurrentLayoutJS`,
`kdotool`, the journal. A value in the right config key is proof the
declaration landed; a screenshot only adds whether it *looks* right.

## Level 1 — isolated session (default for anything visual)

The `kwin` MCP server (kwin-mcp, `nix/home/claude.nix`) runs a throwaway
`kwin_wayland --virtual` with its own D-Bus and its own `XDG_RUNTIME_DIR`
(`$XDG_RUNTIME_DIR/kwin-mcp`): nothing in it can reach the user's desktop.

```
session_start {screen_width: 1280, screen_height: 720}
launch_app   {command: "plasmoidviewer -a /home/vgonz/.dotfiles/nix/home/plasma/workspaces -f horizontal -l topedge -s 600x80"}
list_windows / accessibility_tree / find_ui_elements   # structure first
screenshot   {}                                         # comes back as an image
mouse_click / keyboard_key …                            # input goes through KWin EIS
session_stop {}
```

`launch_app` returns an app log path: QML and script errors land there.
Use it for plasmoids, KWin scripts (`dbus_call` into the session's KWin),
app behaviour and layout.

What it cannot show: the session has its own KDE config, so it looks like
stock Breeze (light), not the matugen theme; and there is no real panel,
wallpaper or window layout. Colours and the final look need level 2.

## Level 2 — live desktop (ask first, every time)

Only when the requirement is about the real desktop or the user asked. Say
what you will capture (full / which window / which area) and wait for the
go-ahead. Then:

```sh
.claude/skills/rice-look/scripts/shot window <regex>      # one window
.claude/skills/rice-look/scripts/shot area <x> <y> <w> <h> # e.g. the panel
.claude/skills/rice-look/scripts/shot full                 # everything
```

For live *interaction* (clicks, typing) or structure on the real desktop,
kwin-mcp's `session_connect` — the wayland display must be an absolute path
because the server runs with its own runtime dir:
`{wayland_display: "/run/user/1000/<$WAYLAND_DISPLAY>", dbus_address:
"unix:path=/run/user/1000/bus"}` (the display is `wayland-1` today; check
`echo $WAYLAND_DISPLAY`). Same rule: ask first, `session_stop` when done.

`shot` prints a PNG path under `$XDG_RUNTIME_DIR/rice-look` (private tmpfs,
gone at logout); Read that path to see it. Coordinates are logical (as KWin
and `kdotool` report them); the script converts to pixels. Prefer `window` or
`area` over `full` — less of the user's screen, fewer tokens. The panel is the
top strip: `shot area 0 0 <screen-width> 60`. `-a`/active window would be the
terminal Claude runs in, so it is not offered.

Never commit or upload screenshots.

## Judging

A screenshot tells you if something broke, not if the user likes it. Describe
what changed and what you see, show the image path, and ask. The user's
description in the request is the brief; their answer is the verdict.
