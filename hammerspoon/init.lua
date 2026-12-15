hs.window.animationDuration = 0

local mouseResize = require("mouse_resize")
local windowSnap = require("window_snap")
local windowFocus = require("window_focus")
-- TODO: Polish and fix edge cases in dynamic per-monitor workspaces before re-enabling.
-- local workspaces = require("workspaces")

-- Keep module references alive at top level so Lua GC does not collect eventtaps/watchers.
_G.hammerspoonModules = {
  mouseResize = mouseResize.start(),
  windowSnap = windowSnap.start(),
  windowFocus = windowFocus.start(),
  -- workspaces = workspaces.start(),
}

local function reloadOnChange(files)
  for _, file in ipairs(files) do
    if file:sub(-4) == ".lua" then
      hs.reload()
      return
    end
  end
end

_G.hammerspoonModules.configWatcher = hs.pathwatcher.new(hs.configdir, reloadOnChange):start()

hs.hotkey.bind({ "ctrl", "alt", "cmd" }, "r", function()
  hs.reload()
end)

hs.alert.show("Hammerspoon loaded")
