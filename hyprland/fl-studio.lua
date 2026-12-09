-- FL Studio under Wine on Hyprland (Lua config, Hyprland 0.56+). Load it from hyprland.lua:
--   require("fl-studio")        -- with this file at ~/.config/hypr/fl-studio.lua
-- Written for `fl` in X11 mode (XWayland, the default): every FL window has class "fl64.exe".
--
-- What it fixes:
--   * the main window covering your bar (Waybar, ii, ...): it's borderless and screen-sized, so Wine asks for
--     fullscreen. It is tiled instead, under the bar.
--   * clicks landing ~40-50 px below the cursor: Wine ignores every move while its fullscreen request is pending,
--     so it believes FL is at (0,0) while Hyprland drew it lower. "Tiled fullscreen" answers the request (client
--     state 2) while Hyprland keeps the window tiled (internal state 0); Wine then learns the real position.
--   * a blank white window over FL that steals keyboard input: Delphi's hidden TApplication window, which Wine maps.
--     It is parked on a hidden special workspace and can never take focus.
--   * drag & drop and close (X) buttons not working: FL's untitled popups (hints, drag images, menus) took focus,
--     which made Wine cancel drags and swallow clicks. They never take focus now.
--   * menus opening in the middle of the screen: no centering, FL positions its own popups.
--   * dialogs / plugin windows opening with their title bar under the bar: pushed down just below it.
--   * FL (and its splash, dialogs, plugin windows) opening on whatever workspace you're on: set
--       FL_STUDIO_WORKSPACE = "2"        -- in hyprland.lua, before the require
--     and FL always opens there without switching your view; its other windows follow the main window.

local FL = "^fl64\\.exe$"
local MAIN_TITLE = "^(.+ - )?FL Studio( \\d+)?$"
local PIN = FL_STUDIO_WORKSPACE and tostring(FL_STUDIO_WORKSPACE) or nil  -- nil: FL opens where you are

local function rule(match, rules)
  rules.match = type(match) == "string" and { class = match } or match
  hl.window_rule(rules)
end

-- The main window: "FL Studio 2026" ("FL Studio 2025", "FL Studio 21"...), or "song.flp - FL Studio 2026" when FL
-- starts with a project (fl song.flp).
-- Wine gives it a fixed size (min = max size hints: it has no resizable frame), and Hyprland floats fixed-size
-- windows when it lays them out again (moving to a dwindle workspace...): no_max_size lets it stay tiled.
rule({ class = FL, initial_title = MAIN_TITLE }, {
  float = false,
  tile = true,
  no_max_size = true,
  suppress_event = "fullscreen maximize",
  workspace = PIN and (PIN .. " silent") or nil,
})

-- Default for any other FL window: floating, at FL's own position (no centering: menus belong at the cursor).
-- It must not match the main window: Hyprland re-applies rules (moving to another workspace, a reload), and a
-- `float = false` elsewhere doesn't win over this, so a main window it matched came back floating every time.
rule({ class = FL, title = "negative:" .. MAIN_TITLE }, { float = true })

-- Untitled windows are FL's menus, hints and drag images: plain popups that must never take focus.
rule({ class = FL, title = "^$" }, {
  float = true,
  no_focus = true,
  no_initial_focus = true,
  border_size = 0,
  rounding = 0,
  no_shadow = true,
  no_blur = true,
  no_anim = true,
})

-- The parked TApplication window must never take focus (Delphi keeps activating it).
rule({ tag = "fl-appwindow" }, { no_focus = true, focus_on_activate = false })

hl.on("window.open", function(w)
  if not w or w.class ~= "fl64.exe" or not (w.title or ""):match("FL Studio[%d ]*$") then return end
  -- Tiled fullscreen: tell Wine "you are fullscreen" so it stops ignoring the tile's position (click offset fix).
  -- Tile it here too: the tile rule above doesn't stick (the window was seen floating with that rule matched, its
  -- initial title "FL Studio 2026"), and a floating main window gets Wine's position wrong (clicks, focus).
  for _, ms in ipairs({ 50, 500, 1500 }) do
    hl.timer(function()
      for _, o in ipairs(hl.get_windows()) do
        if o.address == w.address and o.floating then
          hl.dispatch(hl.dsp.window.float({ action = "toggle", window = "address:" .. w.address }))
        end
      end
      hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = "address:" .. w.address }))
    end, { timeout = ms, type = "oneshot" })
  end
  -- FL's first window is its untitled TApplication; a launcher that places an app's first window on some
  -- workspace (an exec rule, a placement script) never sees the main window, which opens later on whatever
  -- workspace is active. Put the main window where the first one went (unless FL_STUDIO_WORKSPACE pins it).
  for _, o in ipairs(PIN and {} or hl.get_windows()) do
    if o.class == "fl64.exe" and o.pid == w.pid and o.address ~= w.address and (o.title or ""):match("^%s*$")
        and o.workspace and w.workspace and not tostring(o.workspace.name):match("^special")
        and o.workspace.id ~= w.workspace.id then
      hl.dispatch(hl.dsp.window.move({ workspace = tostring(o.workspace.name), follow = false,
                                       window = "address:" .. w.address }))
      break
    end
  end
  -- TApplication (and the splash) exist before the main window; menus only come later. So when the main window
  -- opens, park every untitled window that FL process already has. To look at it:
  --   hyprctl dispatch 'hl.dsp.workspace.toggle_special("fl-hidden")'
  for _, o in ipairs(hl.get_windows()) do
    if o.class == "fl64.exe" and o.pid == w.pid and (o.title or ""):match("^%s*$") then
      hl.dispatch(hl.dsp.window.tag({ tag = "+fl-appwindow", window = "address:" .. o.address }))
      hl.dispatch(hl.dsp.window.move({ workspace = "special:fl-hidden", follow = false, window = "address:" .. o.address }))
    end
  end
end)

-- Moving the main window to another workspace can drop its client fullscreen state (seen with Hyprland 0.56):
-- set it again, or Wine's idea of the position goes stale (clicks land offset).
hl.on("window.move_to_workspace", function(w)
  if not w or w.class ~= "fl64.exe" or not (w.title or ""):match("FL Studio[%d ]*$") then return end
  hl.timer(function()
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = "address:" .. w.address }))
  end, { timeout = 100, type = "oneshot" })
end)

-- Floating FL windows (dialogs, settings, detached plugins) are placed by FL, often with their title bar under the
-- bar where their X can't be reached (nothing draws over a layer-shell bar). Push those down below it.
local function below_bar(w)
  if not w or w.class ~= "fl64.exe" or not w.floating or (w.title or ""):match("^%s*$") then return end
  local m = w.monitor
  if not (m and w.at) then return end
  local top = (m.y or 0) + ((m.reserved and m.reserved.top) or 0) + 6
  if w.at.y < top then
    hl.dispatch(hl.dsp.window.move({ x = w.at.x, y = top, window = "address:" .. w.address }))
  end
end

-- FL positions a window right after mapping it, so check twice.
hl.on("window.open", function(w)
  for _, ms in ipairs({ 30, 300 }) do
    hl.timer(function() below_bar(w) end, { timeout = ms, type = "oneshot" })
  end
end)

-- FL_STUDIO_WORKSPACE: FL's other windows (the splash before the main window, dialogs, plugin editors FL opens
-- while you're elsewhere) go to the main window's workspace, or the pinned one before it exists. Never followed.
if PIN then
  hl.on("window.open", function(w)
    if not w or w.class ~= "fl64.exe" or (w.title or ""):match("FL Studio[%d ]*$") then return end
    local target = PIN
    for _, o in ipairs(hl.get_windows()) do
      if o.class == "fl64.exe" and o.pid == w.pid and (o.title or ""):match("FL Studio[%d ]*$") and o.workspace then
        target = tostring(o.workspace.name)
      end
    end
    local ws = w.workspace and tostring(w.workspace.name) or ""
    if ws ~= target and not ws:match("^special") and not target:match("^special") then
      hl.dispatch(hl.dsp.window.move({ workspace = target, follow = false, window = "address:" .. w.address }))
    end
  end)
end
