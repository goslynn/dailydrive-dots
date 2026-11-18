--!nonstrict
-- One icon per window on special:minimized; click one to restore it, or pick
-- one from the keyboard with the alt+tab switcher (SUPER+TAB, see
-- hypr/conf.d/minimize.lua for the protocol).
--
-- The pill has a fixed size: VISIBLE slots, newest window first, with a
-- chevron at each end that lights up when there is more to that side. Past
-- VISIBLE windows the strip scrolls: mouse wheel or chevron clicks, and the
-- switcher keeps its selection in view.
--
-- The focused icon (under the pointer, or the switcher's pick) grows inside
-- its slot. Slots never change size, so nothing around it moves.
--
-- Restoring goes back through Hyprland's own Lua (minimize.lua's M.restore via
-- `hyprctl eval`) so the "move to the workspace you are on, then focus" logic
-- lives in one place.
--
-- With nothing minimized the widget hides and the bar is hidden too
-- (bar-hide / bar-show on bar.bottombar), so no empty pill is left behind.

local WORKSPACE = "special:minimized"
local BAR = "bottombar"
local ICON_SIZE = 20 -- resting
local ICON_GROW = 28 -- focused
local SLOT = 32 -- room for the grown icon
local VISIBLE = 6
local GAP = 4
local GROW_MS = 140
local FRAME_MS = 16
local IDLE_MS = 60000
-- How long the bar takes to slide away once auto-hide kicks in. bar-hide is
-- only sent after it, since bar-hide itself just drops the surface.
local SLIDE_MS = 450

local icons = {} -- class -> icon path (or false when nothing resolves)
local windows = {} -- { address, class, title }, newest first
local seq = {} -- address -> when this widget first saw it minimized
local nextSeq = 0
local barShown = nil -- last state sent to bar-show / bar-hide
local viewStart = 1 -- index of the leftmost visible window

-- Keyboard switcher. Hyprland sends "<session>:<seq>:<offset>", offset
-- counted from the newest window; only the highest seq of a session counts,
-- so out-of-order IPC still lands right.
local switchSession = nil -- session being shown, nil when not switching
local switchSeq = 0
local switchOffset = 0
local endedSession = 0 -- highest session committed or cancelled

local hoveredSlot = nil -- address of the slot under the pointer

local render
local draw

-- Icons come from icon.sh, not noctalia.appIconPath: a cache miss there scans
-- whole icon themes, which with Papirus exceeds noctalia's per-callback CPU
-- budget. That error is not catchable; it killed the callback, the queue
-- behind it stalled, and windows kept the fallback glyph until something
-- happened to retry. Unknown classes are batched into one script run; until
-- it answers they show the glyph.
local resolving = {} -- class -> true while icon.sh is looking it up

local function resolveIcons()
  local argv = { "sh", `{noctalia.pluginDir()}/icon.sh` }
  local asked = {}
  for _, w in ipairs(windows) do
    local class = w.class
    if class ~= "" and icons[class] == nil and not resolving[class] then
      resolving[class] = true
      table.insert(asked, class)
      table.insert(argv, class)
    end
  end
  if #asked == 0 then
    return
  end
  noctalia.runAsync(argv, function(result)
    for _, class in ipairs(asked) do
      resolving[class] = nil
    end
    -- A class missing from the output (script failed) stays unknown and is
    -- asked again on the next refresh.
    for class, path in string.gmatch(result.stdout, "([^\t\n]+)\t([^\n]*)") do
      icons[class] = if path ~= "" then path else false
    end
    draw()
  end, 5000)
end

local function noctaliaMsg(...)
  noctalia.runAsync({ "noctalia", "msg", ... })
end

-- Runs fn after the bar's own auto_hide_delay_ms, so anything this widget
-- puts away lingers exactly as long as after a hover. A newer call cancels
-- an older one still waiting. `first` (a noctalia msg command such as
-- bar-show) runs before the wait, in the same process, so it cannot land
-- after fn.
local delayGen = 0
local function afterDelay(fn, first)
  delayGen += 1
  local mine = delayGen
  local delayMs = tonumber(noctalia.getSetting(`bar.{BAR}.auto_hide_delay_ms`)) or 600
  local seconds = string.format("%.3f", delayMs / 1000)
  local wait = { "sleep", seconds }
  if first then
    wait = { "sh", "-c", `noctalia msg {first} "$1" && sleep {seconds}`, "sh", BAR }
  end
  noctalia.runAsync(wait, function()
    if mine == delayGen and not switchSession then
      fn(mine)
    end
  end)
end

-- bar-show (and the switcher's reveal) leaves the bar up, since auto-hide
-- only reacts to the pointer leaving it. Toggling auto-hide off and on puts
-- it away without touching the mouse; the bottom edge still reveals it.
-- `andThen` runs once the bar has slid out, unless something newer took over.
-- True while the switcher has auto-hide turned off (see onIpc "select").
-- tuckAway's toggle ends with it back on; anything else that leaves the bar
-- up has to turn it on itself.
local autoHideOff = false

local function tuckAway(first, andThen)
  afterDelay(function(mine)
    autoHideOff = false
    local toggle = 'noctalia msg bar-auto-hide-set off "$1" && noctalia msg bar-auto-hide-set on "$1"'
    if not andThen then
      noctalia.runAsync({ "sh", "-c", toggle, "sh", BAR })
      return
    end
    local seconds = string.format("%.3f", SLIDE_MS / 1000)
    noctalia.runAsync({ "sh", "-c", `{toggle} && sleep {seconds}`, "sh", BAR }, function()
      if mine == delayGen and not switchSession then
        andThen()
      end
    end)
  end, first)
end

-- Calls back with whether the pointer is in the bottom band of the bar's
-- output, where the bar sits and reveals from. Hover events cannot answer
-- this: a click clears hover state, and a slot removed under the pointer
-- never reports leaving.
local function pointerNearBar(onResult)
  noctalia.runAsync({ "hyprctl", "-j", "monitors" }, function(mr)
    local monitors = noctalia.json.decode(mr.stdout)
    if type(monitors) ~= "table" then
      return onResult(false)
    end
    local output = barWidget.outputName()
    local m
    for _, mon in ipairs(monitors) do
      if mon.name == output or (not m and mon.focused) then
        m = mon
      end
    end
    if not m then
      return onResult(false)
    end
    noctalia.runAsync({ "hyprctl", "-j", "cursorpos" }, function(cr)
      local c = noctalia.json.decode(cr.stdout)
      if type(c) ~= "table" then
        return onResult(false)
      end
      local width, height = m.width / m.scale, m.height / m.scale
      -- Generous on purpose: lingering a bit longer beats dropping the bar
      -- while the pointer still holds it up.
      local thickness = tonumber(noctalia.getSetting(`bar.{BAR}.thickness`)) or 56
      local margin = tonumber(noctalia.getSetting(`bar.{BAR}.margin_edge`)) or 10
      local band = (thickness + margin) * 1.5
      onResult(c.x >= m.x and c.x < m.x + width and c.y >= m.y + height - band and c.y < m.y + height)
    end)
  end)
end

-- Restoring the last window empties the pill, which then has to go: the
-- widget and the bar both, or the bottom edge would reveal an empty pill.
-- bar-hide drops the bar on the spot, so it is only sent once the bar has
-- slid out of sight:
--  * pointer away from the bar (keyboard restore): after the usual delay,
--    the auto-hide toggle slides it out.
--  * pointer on it, or just clicked from it: the bar's own auto-hide slides
--    it out once the pointer leaves, so only wait for that. Toggling here
--    would slide it out a second time (after a click Hyprland warps the
--    pointer onto the restored window, so the bar is already on its way),
--    or, under the pointer, have the reveal band pull it straight back.
local hideGen = 0 -- a newer call, or anything minimized, drops an older one
local lastClickMs = -math.huge -- last restore clicked from the bar
local CLICK_GRACE_MS = 2000

local function hideWhenEmpty()
  hideGen += 1
  local mine = hideGen
  local delayMs = tonumber(noctalia.getSetting(`bar.{BAR}.auto_hide_delay_ms`)) or 600
  local settle = string.format("%.3f", (delayMs + SLIDE_MS) / 1000)

  local function current()
    return mine == hideGen and #windows == 0 and barShown and not switchSession
  end
  local function finish()
    if current() then
      barWidget.setVisible(false)
      barShown = false
      noctaliaMsg("bar-hide", BAR)
    end
  end
  local function watch(wasNear)
    pointerNearBar(function(near)
      if not current() then
        return
      end
      if near then
        -- Hand the bar back to auto-hide (the switcher may have turned it
        -- off); it stays up under the pointer and slides once it leaves.
        if autoHideOff then
          autoHideOff = false
          noctaliaMsg("bar-auto-hide-set", "on", BAR)
        end
        noctalia.runAsync({ "sleep", "0.2" }, function()
          watch(true)
        end)
      elseif wasNear then
        -- Gone just now: the bar takes its delay, then slides. Check again
        -- after that in case the pointer came back and revealed it.
        noctalia.runAsync({ "sleep", settle }, function()
          if current() then
            pointerNearBar(function(back)
              if back then
                watch(true)
              else
                finish()
              end
            end)
          end
        end)
      else
        tuckAway(nil, finish)
      end
    end)
  end
  watch(noctalia.nowMs() - lastClickMs < CLICK_GRACE_MS)
end

local function setBarShown(shown)
  if barShown == shown then
    return
  end
  barShown = shown
  if shown then
    tuckAway("bar-show")
  else
    noctaliaMsg("bar-hide", BAR)
  end
end

local function restore(address)
  -- Addresses come from hyprctl, but keep anything but hex out of the eval.
  if not string.match(address, "^0x%x+$") then
    return
  end
  noctalia.runAsync({ "hyprctl", "eval", `require("minimize").restore("{address}")` })
end

-- Offset 0 is the newest (leftmost) window, positive goes right, wrapping.
local function selectedIndex(offset)
  local count = #windows
  if count == 0 then
    return nil
  end
  return (offset % count) + 1
end

local function clampView()
  viewStart = math.max(1, math.min(viewStart, #windows - VISIBLE + 1))
end

-- Grow animation. grow[address] runs 0 (resting) .. 1 (focused) at a fixed
-- rate; while anything is in between, update() ticks every frame and redraws,
-- then drops back to the idle interval.
local grow = {}
local animating = false
local lastFrame = 0

local function focusedAddress()
  if switchSession then
    local i = selectedIndex(switchOffset)
    return i and windows[i].address
  end
  return hoveredSlot
end

-- Advances every icon by dtMs towards its target; true while any still moves.
local function step(dtMs)
  local focus = focusedAddress()
  local delta = dtMs / GROW_MS
  local moving = false
  for _, w in ipairs(windows) do
    local target = if w.address == focus then 1 else 0
    local g = grow[w.address] or 0
    if g < target then
      g = math.min(target, g + delta)
    elseif g > target then
      g = math.max(target, g - delta)
    end
    grow[w.address] = g
    moving = moving or g ~= target
  end
  return moving
end

local function animate()
  if animating or not step(0) then
    return
  end
  animating = true
  lastFrame = noctalia.nowMs()
  noctalia.setUpdateInterval(FRAME_MS)
end

local function onSlotHover(address, state)
  if state == "true" then
    hoveredSlot = address
  elseif hoveredSlot == address then
    hoveredSlot = nil
  end
  animate()
end

local function slotFor(w)
  local g = grow[w.address] or 0
  local size = ICON_SIZE + (ICON_GROW - ICON_SIZE) * g * g * (3 - 2 * g)
  local icon
  local path = icons[w.class]
  if path then
    icon = ui.image({ path = path, width = size, height = size, fit = "contain" })
  else
    icon = ui.glyph({ name = "app-window", size = size - 2, color = "on_surface_variant" })
  end
  return ui.row({
    key = w.address,
    width = SLOT,
    height = SLOT,
    align = "center",
    justify = "center",
    tooltip = w.title,
    onClick = function()
      lastClickMs = noctalia.nowMs()
      restore(w.address)
    end,
    onHover = function(state)
      onSlotHover(w.address, state)
    end,
  }, { icon })
end

-- Always present so the pill keeps its size; invisible when there is
-- nothing further that way. A click pages by a full view.
local function chevron(glyph, active, step)
  return ui.row({
    key = glyph,
    width = 12,
    height = SLOT,
    align = "center",
    justify = "center",
    opacity = if active then 0.8 else 0,
    onClick = function()
      if active then
        viewStart += step
        render()
      end
    end,
  }, { ui.glyph({ name = glyph, size = 10, color = "on_surface_variant" }) })
end

-- Builds the tree from the current state; no side effects beyond the bar.
function draw()
  local count = #windows
  local items = { chevron("chevron-left", viewStart > 1, -VISIBLE) }

  -- Fewer than VISIBLE windows: the room of the missing slots (each a SLOT
  -- plus its GAP) goes to two equal spacers, one per side, so the icons stay
  -- centred and the pill keeps its width. Each spacer brings a GAP of its own.
  local missing = math.max(0, VISIBLE - count)
  local spacer = missing * (SLOT + GAP) / 2 - GAP
  local function pad(key)
    if missing > 0 then
      -- ui.box paints black without a fill.
      table.insert(items, ui.box({ key = key, width = spacer, height = SLOT, fill = "primary/0" }))
    end
  end

  pad("pad-left")
  for i = viewStart, math.min(count, viewStart + VISIBLE - 1) do
    table.insert(items, slotFor(windows[i]))
  end
  pad("pad-right")
  table.insert(items, chevron("chevron-right", viewStart + VISIBLE <= count, VISIBLE))

  local container = barWidget.isVertical() and ui.column or ui.row
  barWidget.render(container({
    gap = GAP,
    align = "center",
    paddingH = 6,
  }, items))
end

function render()
  if #windows > 0 then
    hideGen += 1 -- drop an empty-bar hide in progress
    barWidget.setVisible(true)
    setBarShown(true)
  elseif barShown then
    hideWhenEmpty()
  else
    barWidget.setVisible(false)
  end

  local selected = if switchSession then selectedIndex(switchOffset) else nil
  if selected then
    if selected < viewStart then
      viewStart = selected
    elseif selected >= viewStart + VISIBLE then
      viewStart = selected - VISIBLE + 1
    end
  end
  clampView()

  draw()
  animate()
end

local function refresh()
  noctalia.runAsync({ "hyprctl", "clients", "-j" }, function(result)
    if result.exitCode ~= 0 then
      return
    end
    local clients = noctalia.json.decode(result.stdout)
    if type(clients) ~= "table" then
      return
    end

    windows = {}
    local seen = {}
    for _, c in ipairs(clients) do
      if c.workspace and c.workspace.name == WORKSPACE then
        if not seq[c.address] then
          nextSeq += 1
          seq[c.address] = nextSeq
        end
        seen[c.address] = true
        table.insert(windows, {
          address = c.address,
          class = c.class or "",
          title = if c.title ~= "" then c.title else c.class,
        })
      end
    end
    for address in pairs(seq) do
      if not seen[address] then
        seq[address] = nil
        grow[address] = nil
        if hoveredSlot == address then
          hoveredSlot = nil
        end
      end
    end
    -- Newest minimized first, like alt+tab: hyprctl lists by focus history,
    -- which would shuffle the icons on every refresh.
    table.sort(windows, function(a, b)
      return seq[a.address] > seq[b.address]
    end)
    resolveIcons()
    render()
  end)
end

-- The first tick loads the initial list after noctalia starts; after that
-- Hyprland pushes "refresh" over IPC, and ticks only drive the animation.
local started = false
function update()
  if not started then
    started = true
    noctalia.setUpdateInterval(IDLE_MS)
    refresh()
    return
  end
  if not animating then
    return
  end
  local now = noctalia.nowMs()
  local moving = step(now - lastFrame)
  lastFrame = now
  draw()
  if not moving then
    animating = false
    noctalia.setUpdateInterval(IDLE_MS)
  end
end

-- Wheel down / right scrolls towards older windows.
function onScroll(_axis, steps)
  if #windows <= VISIBLE then
    return
  end
  viewStart += if steps > 0 then 1 else -1
  render()
end

local function parseSwitch(payload)
  local s, q, o = string.match(payload or "", "^(%d+):(%d+):(%-?%d+)$")
  if not s then
    return nil
  end
  return tonumber(s), tonumber(q), tonumber(o)
end

function onIpc(event, payload)
  if event == "refresh" then
    refresh()
    return
  end

  local session, q, offset = parseSwitch(payload)
  if not session or session <= endedSession then
    return
  end

  if event == "select" then
    if session ~= switchSession then
      switchSession, switchSeq = session, 0
    end
    if q < switchSeq then
      return
    end
    local first = switchSeq == 0
    switchSeq, switchOffset = q, offset
    render()
    -- Reveal the bar while picking, and keep it up: with auto-hide on, the
    -- pointer passing over it and leaving would put it away mid-switch.
    -- Turned back on when the switch ends (tuckAway / hideWhenEmpty).
    if first and #windows > 0 then
      autoHideOff = true
      noctaliaMsg("bar-auto-hide-set", "off", BAR)
    end
  elseif event == "commit" or event == "cancel" then
    endedSession = session
    switchSession = nil
    local i = selectedIndex(offset)
    if event == "commit" and i then
      restore(windows[i].address)
    end
    render()
    if #windows > 0 then
      tuckAway()
    end
  end
end
