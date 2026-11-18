#!/bin/sh
# Icon lookup for bar.luau: prints "<class>\t<icon path>" per window class
# given as an argument, with an empty path when nothing resolves.
#
# This lives out here because noctalia.appIconPath scans whole icon themes on
# a cache miss, and with Papirus (~8k icons per size) that blows the plugin's
# per-callback CPU budget. The budget error is not catchable with pcall: it
# kills the callback, and the widget is stuck on the fallback glyph. A handful
# of `test -e` here costs nothing on the Lua side.
#
# Desktop entry first (<class>.desktop, then StartupWMClass=<class>) for its
# Icon=, else the lowercased class as the icon name. Then the GTK icon theme,
# what it inherits, hicolor, and pixmaps.

data_dirs="${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:/run/current-system/sw/share"

theme=$(sed -n 's/^gtk-icon-theme-name *= *//p' "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/settings.ini" 2>/dev/null | head -n 1)

each_dir() {
    old_ifs=$IFS
    IFS=:
    for d in $data_dirs; do
        IFS=$old_ifs
        [ -n "$d" ] && "$@" "$d" && return 0
    done
    IFS=$old_ifs
    return 1
}

themes=""
if [ -n "$theme" ]; then
    themes=$theme
    inherits_of() {
        [ -f "$1/icons/$theme/index.theme" ] || return 1
        sed -n 's/^Inherits *= *//p' "$1/icons/$theme/index.theme" | head -n 1 | tr ',' ' '
    }
    themes="$themes $(each_dir inherits_of)"
    # Papirus-Dark/-Light only ship the recoloured symbolic sizes and inherit
    # breeze, not Papirus; the full-colour app icons are in Papirus itself.
    case $theme in Papirus-*) themes="$themes Papirus" ;; esac
fi
themes="$themes hicolor"

desktop_file() { # class dir
    for f in "$2/applications/$1.desktop" "$2/applications/$(printf %s "$1" | tr '[:upper:]' '[:lower:]').desktop"; do
        [ -f "$f" ] && { printf %s "$f"; return 0; }
    done
    return 1
}

wm_class_file() { # class dir
    [ -d "$2/applications" ] || return 1
    f=$(grep -l -i -x -F "StartupWMClass=$1" "$2"/applications/*.desktop 2>/dev/null | head -n 1)
    [ -n "$f" ] && printf %s "$f"
}

icon_file() { # name theme dir
    for s in scalable 64x64 48x48 128x128 256x256 96x96 512x512 32x32; do
        for ext in svg png; do
            f="$3/icons/$2/$s/apps/$1.$ext"
            [ -e "$f" ] && { printf %s "$f"; return 0; }
        done
    done
    return 1
}

pixmap_file() { # name dir
    for ext in svg png xpm; do
        [ -e "$2/pixmaps/$1.$ext" ] && { printf %s "$2/pixmaps/$1.$ext"; return 0; }
    done
    return 1
}

resolve() {
    class=$1
    entry=$(each_dir desktop_file "$class") || entry=$(each_dir wm_class_file "$class")
    name=""
    [ -n "$entry" ] && name=$(sed -n 's/^Icon=//p' "$entry" | head -n 1)
    [ -n "$name" ] || name=$(printf %s "$class" | tr '[:upper:]' '[:lower:]')

    case $name in
    /*) [ -e "$name" ] && { printf %s "$name"; return; } ;;
    esac
    # Theme order wins over data dir order: Papirus in the system profile
    # beats a hicolor PNG the app ships in the user profile.
    for t in $themes; do
        each_dir icon_file "$name" "$t" && return
    done
    each_dir pixmap_file "$name"
}

for class in "$@"; do
    [ -n "$class" ] || continue
    printf '%s\t%s\n' "$class" "$(resolve "$class")"
done
