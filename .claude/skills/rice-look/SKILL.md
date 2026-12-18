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

A throwaway KWin session that doesn't touch the user's desktop: run the app
or plasmoid there and screenshot it. Through the kwin-mcp MCP server
(`session_start`, launch, `screenshot`, `session_stop`). Use it for
plasmoids (`plasmoidviewer -a <package-dir>`), KWin scripts, app themes.

What it cannot show: the user's real panel, wallpaper and window layout —
those need level 2.

## Level 2 — live desktop (ask first, every time)

Only when the requirement is about the real desktop or the user asked. Say
what you will capture (full / which window / which area) and wait for the
go-ahead. Then:

```sh
.claude/skills/rice-look/scripts/shot window <regex>      # one window
.claude/skills/rice-look/scripts/shot area <x> <y> <w> <h> # e.g. the panel
.claude/skills/rice-look/scripts/shot full                 # everything
```

It prints a PNG path under `$XDG_RUNTIME_DIR/rice-look` (private tmpfs,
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
