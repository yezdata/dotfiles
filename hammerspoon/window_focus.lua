local M = {}

local MOD = { "ctrl", "cmd" }

local function focusDirection(methodName)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local prevScreen = win:screen()

  -- Try strict directional cone first so horizontal moves stay horizontal, then fall back to relaxed matching.
  local moved = win[methodName](win, nil, false, true) or win[methodName](win, nil, false, false)
  if not moved then
    return
  end

  local nextWin = hs.window.focusedWindow()
  if nextWin and nextWin:screen() ~= prevScreen then
    hs.mouse.absolutePosition(nextWin:frame().center)
  end
end

function M.start()
  local bindings = {
    hs.hotkey.bind(MOD, "h", function() focusDirection("focusWindowWest") end),
    hs.hotkey.bind(MOD, "j", function() focusDirection("focusWindowSouth") end),
    hs.hotkey.bind(MOD, "k", function() focusDirection("focusWindowNorth") end),
    hs.hotkey.bind(MOD, "l", function() focusDirection("focusWindowEast") end),
  }

  return bindings
end

return M
