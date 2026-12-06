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

local FL = "^fl64\\.exe$"

local function rule(match, rules)
  rules.match = type(match) == "string" and { class = match } or match
  hl.window_rule(rules)
end

-- Default for any FL window: floating, at FL's own position (no centering: menus belong at the cursor).
rule(FL, { float = true })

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

-- The main window ("FL Studio 2026", "FL Studio 2025", "FL Studio 21"...; the title later gains the project name).
rule({ class = FL, initial_title = "^FL Studio( \\d+)?$" }, {
  float = false,
  tile = true,
  suppress_event = "fullscreen maximize",
})

-- The parked TApplication window must never take focus (Delphi keeps activating it).
rule({ tag = "fl-appwindow" }, { no_focus = true, focus_on_activate = false })

hl.on("window.open", function(w)
  if not w or w.class ~= "fl64.exe" or not (w.title or ""):match("^FL Studio") then return end
  -- Tiled fullscreen: tell Wine "you are fullscreen" so it stops ignoring the tile's position (click offset fix).
  for _, ms in ipairs({ 50, 500 }) do
    hl.timer(function()
      hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 2, window = "address:" .. w.address }))
    end, { timeout = ms, type = "oneshot" })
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
