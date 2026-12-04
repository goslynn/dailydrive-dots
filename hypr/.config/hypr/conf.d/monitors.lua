-- Monitors — https://wiki.hypr.land/Configuring/Basics/Monitors/
--
-- This file replaces shikane, which used to own monitor config as a separate
-- daemon. Hyprland's Lua config can express the same rule natively, so there's
-- no second source of truth any more.
--
-- Behaviour:
--   personal monitor connected -> personal monitor only, laptop panel off
--   any other external display -> extended next to the laptop (catch-all rule)
--   nothing connected          -> laptop panel only
--
-- The personal monitor is matched by identity (EDID description, which ends
-- in its serial), not by port: a projector on the same HDMI port must not turn
-- the laptop off. Identity taken from the old shikane config (commit e97ec62).
--
-- Hardware on this machine:
--   laptop    eDP-1, 2560x1600@60, "Lenovo Group Limited LEN151WQXGA" (no serial)
--   personal  "Samsung Electric Company LS32D70xE HCNY900008", 3840x2160@60
--
-- To find the identity of a new display: `hyprctl monitors all`.
--
-- Coexistence with the Noctalia plugin hyprland-settings
-- (~/.config/hypr/hyprland-settings.lua, loaded from hyprland.lua):
--   * Selectors here are the exact `desc:` strings the plugin generates, so
--     both files edit the SAME rule. hl.monitor() merges fields into an
--     existing rule with the same output string; with different selectors
--     (port vs desc:) the last rule wins whole and one side would be ignored.
--   * The static rules below load first: they are defaults, and whatever the
--     panel saves overrides mode/position/scale.
--   * The laptop's on/off state belongs to sync() only. hyprland.lua calls
--     M.sync() after the plugin file, and the hotplug handlers run later
--     still, so a `disabled` the panel may have saved for the laptop never
--     sticks.

local M = {}

local LAPTOP   = "desc:Lenovo Group Limited LEN151WQXGA"
local PERSONAL = "desc:Samsung Electric Company LS32D70xE HCNY900008"

-- Catch-all first, so the named outputs below take precedence over it for any
-- display we do describe. Unknown displays land to the right of the laptop.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

hl.monitor({ output = LAPTOP,   mode = "2560x1600@60", position = "0x0", scale = 1.25 })
hl.monitor({ output = PERSONAL, mode = "3840x2160@60", position = "0x0", scale = 1.25 })

-- Same prefix test Hyprland uses for desc: selectors.
local function is_personal(m)
    local want = PERSONAL:sub(#"desc:" + 1)
    return (m.description or ""):sub(1, #want) == want
end

-- Is the personal monitor connected? `ignored` lets the monitor.removed
-- handler discount the monitor that is in the middle of going away, which is
-- still present in hl.get_monitors() while the event fires.
local function personal_connected(ignored)
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= ignored and is_personal(m) then
            return true
        end
    end
    return false
end

-- The laptop panel is only ever disabled while the personal monitor is
-- actually present, so there is no path here that leaves every output disabled.
function M.sync(ignored)
    hl.monitor({ output = LAPTOP, disabled = personal_connected(ignored) })
end

hl.on("monitor.added",   function() M.sync(nil) end)
hl.on("monitor.removed", function(m) M.sync(m and m.name or nil) end)

-- The startup call (a display present at login never emits monitor.added) is
-- made by hyprland.lua, after the plugin's file, so this file has the last word.
return M
