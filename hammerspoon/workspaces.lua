local M = {}

local GAP = 2
local MOD = { "alt" }

local WORKSPACES = {
    ["1"] = {
        { app = "Ghostty",       pos = "leftTwoThirds" },
        { app = "Brave Browser", pos = "lastThird" },
    },
    ["2"] = {
        { app = "Sioyek", pos = "leftHalf" },
        { app = "Claude", pos = "rightHalf" },
    },
    ["3"] = {
        { app = "Notion",  pos = "leftTwoThirds" },
        { app = "Discord", pos = "lastThird" },
    },
}

local function setFrameClean(win, rect)
    local app = win:application()
    local appElement = app and hs.axuielement.applicationElement(app) or nil
    local hadEnhancedUI = false

    if appElement then
        hadEnhancedUI = appElement:attributeValue("AXEnhancedUserInterface") == true
        if hadEnhancedUI then
            appElement:setAttributeValue("AXEnhancedUserInterface", false)
        end
    end

    win:setFrame(rect, 0)

    if appElement and hadEnhancedUI then
        appElement:setAttributeValue("AXEnhancedUserInterface", true)
    end
end

local function rectForPosition(screen, pos)
    local sf = screen:frame()
    local f = {
        x = sf.x + GAP,
        y = sf.y + GAP,
        w = sf.w - (GAP * 2),
        h = sf.h - (GAP * 2),
    }

    local halfW = math.floor((f.w - GAP) / 2)
    local halfH = math.floor((f.h - GAP) / 2)
    local thirdW = (f.w - (GAP * 2)) / 3

    if pos == "maximize" then
        return hs.geometry.rect(f.x, f.y, f.w, f.h)
    elseif pos == "leftHalf" then
        return hs.geometry.rect(f.x, f.y, halfW, f.h)
    elseif pos == "rightHalf" then
        return hs.geometry.rect(f.x + halfW + GAP, f.y, f.w - halfW - GAP, f.h)
    elseif pos == "topHalf" then
        return hs.geometry.rect(f.x, f.y, f.w, halfH)
    elseif pos == "bottomHalf" then
        return hs.geometry.rect(f.x, f.y + halfH + GAP, f.w, f.h - halfH - GAP)
    elseif pos == "firstThird" then
        return hs.geometry.rect(f.x, f.y, math.floor(thirdW), f.h)
    elseif pos == "centerThird" then
        local x = math.floor(f.x + thirdW + GAP)
        return hs.geometry.rect(x, f.y, math.floor(thirdW), f.h)
    elseif pos == "lastThird" then
        local x = math.floor(f.x + (thirdW + GAP) * 2)
        return hs.geometry.rect(x, f.y, (f.x + f.w) - x, f.h)
    elseif pos == "leftTwoThirds" then
        return hs.geometry.rect(f.x, f.y, math.floor(thirdW * 2 + GAP), f.h)
    elseif pos == "rightTwoThirds" then
        local x = math.floor(f.x + thirdW + GAP)
        return hs.geometry.rect(x, f.y, (f.x + f.w) - x, f.h)
    end

    return hs.geometry.rect(f.x, f.y, f.w, f.h)
end

local function appBundleExists(appName)
  local dirs = {
    "/Applications",
    "/System/Applications",
    os.getenv("HOME") .. "/Applications",
  }
  for _, dir in ipairs(dirs) do
    if hs.fs.attributes(dir .. "/" .. appName .. ".app") then
      return true
    end
  end
  return false
end

local function findStandardWindow(app)
  local main = app:mainWindow()
  if main and main:isStandard() then
    return main
  end
  for _, win in ipairs(app:allWindows()) do
    if win:isStandard() then
      return win
    end
  end
  return nil
end

local function hideOtherAppsOnScreen(targetScreen, keepAppNames)
  local seen = {}
  for _, win in ipairs(hs.window.visibleWindows()) do
    if win:isStandard() and win:screen() == targetScreen then
      local app = win:application()
      local name = app and app:name()
      if name and not keepAppNames[name] and not seen[name] then
        seen[name] = true
        -- Only hide the app if it has no standard windows on other monitors.
        local hasOtherScreenWindow = false
        for _, appWin in ipairs(app:visibleWindows()) do
          if appWin:isStandard() and appWin:screen() ~= targetScreen then
            hasOtherScreenWindow = true
            break
          end
        end
        if not hasOtherScreenWindow then
          app:hide()
        end
      end
    end
  end
end

local function positionAndBringFront(app, screen, pos, shouldFocus)
  local win = findStandardWindow(app)
  if not win then
    return false
  end

  if win:isMinimized() then
    win:unminimize()
  end

  setFrameClean(win, rectForPosition(screen, pos))
  app:activate()
  win:raise()
  if shouldFocus then
    win:focus()
  end
  return true
end

local function placeAppWindow(appName, screen, pos, shouldFocus)
  local app = hs.application.find(appName, true) or hs.application.get(appName)
  if not app then
    if not appBundleExists(appName) then
      hs.alert.show("App not found: " .. appName)
      return
    end

    -- Launch asynchronously so missing/slow apps never block Hammerspoon's event loop.
    hs.task.new("/usr/bin/open", nil, { "-a", appName }):start()
    hs.timer.doAfter(0.5, function()
      local launched = hs.application.find(appName, true) or hs.application.get(appName)
      if launched then
        positionAndBringFront(launched, screen, pos, shouldFocus)
      end
    end)
    return
  end

  local wasHidden = app:isHidden()
  if wasHidden then
    app:unhide()
  end

  if not positionAndBringFront(app, screen, pos, shouldFocus) then
    if wasHidden then
      hs.timer.doAfter(0.05, function()
        positionAndBringFront(app, screen, pos, shouldFocus)
      end)
    else
      hs.task.new("/usr/bin/open", nil, { "-a", appName }):start()
    end
  end
end

local function activateWorkspace(entries)
    local focused = hs.window.focusedWindow()
    local screen = (focused and focused:screen()) or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()

    local keepNames = {}
    for _, entry in ipairs(entries) do
        keepNames[entry.app] = true
    end

    hideOtherAppsOnScreen(screen, keepNames)

    for i = #entries, 1, -1 do
        local entry = entries[i]
        placeAppWindow(entry.app, screen, entry.pos, i == 1)
    end
end

-- TODO: Add dynamic workspace capture (e.g., save currently visible windows and their frames on the active monitor into a slot).

function M.start()
    local bindings = {}
    for key, entries in pairs(WORKSPACES) do
        table.insert(bindings, hs.hotkey.bind(MOD, key, function()
            activateWorkspace(entries)
        end))
    end
    return bindings
end

return M
