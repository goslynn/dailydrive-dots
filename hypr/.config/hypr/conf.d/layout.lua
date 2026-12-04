-- Layout engines and misc behavior

hl.config({
    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        focus_on_activate = true,
    },

    -- The eDP-1 panel reports HDR support, and by default (cm_auto_hdr = 1)
    -- Hyprland flips the output into HDR mode whenever a fullscreen client
    -- advertises a wide-gamut/HDR image description, which Brave does via
    -- wp-color-management. Each flip is a full modeset (the black "blink" on
    -- entering/leaving fullscreen), and the SDR content then gets mapped
    -- through HDR with oversaturated, too-warm colors. Stay in SDR always.
    render = {
        cm_auto_hdr = 0,
    },
})
