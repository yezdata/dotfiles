local M = {}

local MOD = { "alt" }
local MOD_SHIFT = { "alt", "shift" }
local WORKSPACE_KEYS = { "1", "2", "3", "4" }

-- Per-monitor workspace state keyed by screen:id().
local screenStates = {}
local menubar = nil

local function getScreenState(screen)
  local id = screen:id()
  if not screenStates[id] then
    screenStates[id] = {
      active = "1",
      slots = {},
    }
  end
  return screenStates[id]
end

local function screensOrderedByX()
  local screens = hs.screen.allScreens()
  table.sort(screens, function(a, b)
    local fa, fb = a:frame(), b:frame()
    if fa.x == fb.x then
      return fa.y < fb.y
    end
    return fa.x < fb.x
  end)
  return screens
end

local function activeScreen()
  local focused = hs.window.focusedWindow()
  return (focused and focused:screen()) or hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
end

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

local function findWindowById(appName, winId)
  local win = winId and hs.window.get(winId) or nil
  if win and win:isStandard() then
    return win
  end

  local app = hs.application.find(appName, true) or hs.application.get(appName)
  if not app then
    return nil
  end

  if app:isHidden() then
    app:unhide()
  end

  for _, w in ipairs(app:allWindows()) do
    if w:id() == winId and w:isStandard() then
      return w
    end
  end
  return findStandardWindow(app)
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

local function snapshotScreen(screen)
  local entries = {}
  local focused = hs.window.focusedWindow()
  local focusedWinId = (focused and focused:screen() == screen) and focused:id() or nil

  for _, win in ipairs(hs.window.visibleWindows()) do
    if win:isStandard() and win:screen() == screen then
      local app = win:application()
      local name = app and app:name()
      if name then
        table.insert(entries, {
          winId = win:id(),
          app = name,
          frame = win:frame(),
        })
      end
    end
  end

  return {
    entries = entries,
    focusedWinId = focusedWinId,
  }
end

local function restoreSlot(screen, slot)
  local resolved = {}
  local keepNames = {}

  for _, entry in ipairs(slot.entries) do
    local app = hs.application.find(entry.app, true) or hs.application.get(entry.app)
    if app then
      keepNames[entry.app] = true
      table.insert(resolved, {
        app = app,
        appName = entry.app,
        winId = entry.winId,
        frame = entry.frame,
      })
    end
  end

  hideOtherAppsOnScreen(screen, keepNames)

  if #resolved == 0 then
    return
  end

  local focusTarget = nil
  for i = #resolved, 1, -1 do
    local item = resolved[i]
    local wasHidden = item.app:isHidden()
    if wasHidden then
      item.app:unhide()
    end

    local win = findWindowById(item.appName, item.winId)
    if win then
      if win:isMinimized() then
        win:unminimize()
      end
      setFrameClean(win, item.frame)
      item.app:activate()
      win:raise()
      if item.winId == slot.focusedWinId or not focusTarget then
        focusTarget = win
      end
    elseif wasHidden then
      hs.timer.doAfter(0.05, function()
        local delayedWin = findWindowById(item.appName, item.winId)
        if delayedWin then
          setFrameClean(delayedWin, item.frame)
          item.app:activate()
          delayedWin:raise()
          if item.winId == slot.focusedWinId then
            delayedWin:focus()
          end
        end
      end)
    end
  end

  if focusTarget then
    focusTarget:focus()
  end
end

local function updateMenubar()
  if not menubar then
    return
  end

  local screens = screensOrderedByX()
  local current = activeScreen()
  local parts = {}

  for _, screen in ipairs(screens) do
    local st = getScreenState(screen)
    if #screens == 1 or screen == current then
      table.insert(parts, "[" .. st.active .. "]")
    else
      table.insert(parts, st.active)
    end
  end

  menubar:setTitle(table.concat(parts, " "))
end

local function switchWorkspace(targetKey)
  local screen = activeScreen()
  local state = getScreenState(screen)

  if targetKey == state.active then
    updateMenubar()
    return
  end

  state.slots[state.active] = snapshotScreen(screen)
  state.active = targetKey

  local targetSlot = state.slots[targetKey]
  if targetSlot then
    restoreSlot(screen, targetSlot)
  else
    hideOtherAppsOnScreen(screen, {})
  end

  updateMenubar()
end

local function sendWindowToWorkspace(targetKey)
  local win = hs.window.focusedWindow()
  if not win or not win:isStandard() then
    return
  end

  local screen = win:screen()
  local state = getScreenState(screen)
  if targetKey == state.active then
    return
  end

  local app = win:application()
  local appName = app and app:name()
  if not appName then
    return
  end

  if not state.slots[targetKey] then
    state.slots[targetKey] = { entries = {}, focusedWinId = nil }
  end

  local targetSlot = state.slots[targetKey]
  local winId = win:id()
  local updated = false

  for _, entry in ipairs(targetSlot.entries) do
    if entry.winId == winId then
      entry.frame = win:frame()
      updated = true
      break
    end
  end

  if not updated then
    table.insert(targetSlot.entries, 1, {
      winId = winId,
      app = appName,
      frame = win:frame(),
    })
  end
  targetSlot.focusedWinId = winId

  local hasOtherVisibleWindow = false
  for _, appWin in ipairs(app:visibleWindows()) do
    if appWin:isStandard() and appWin:id() ~= winId then
      hasOtherVisibleWindow = true
      break
    end
  end

  if hasOtherVisibleWindow then
    win:minimize()
  else
    app:hide()
  end

  hs.alert.show("-> WS " .. targetKey, 0.5)
end

local function buildMenubarMenu()
  local screen = activeScreen()
  local state = getScreenState(screen)
  local items = {}

  for _, key in ipairs(WORKSPACE_KEYS) do
    table.insert(items, {
      title = "Workspace " .. key,
      checked = state.active == key,
      fn = function() switchWorkspace(key) end,
    })
  end

  return items
end

function M.start()
  menubar = hs.menubar.new()
  if menubar then
    menubar:setMenu(buildMenubarMenu)
    updateMenubar()
  end

  local screenWatcher = hs.screen.watcher.new(updateMenubar):start()
  local appWatcher = hs.application.watcher.new(function(_, event)
    if event == hs.application.watcher.activated then
      updateMenubar()
    end
  end):start()

  local bindings = {}
  for _, key in ipairs(WORKSPACE_KEYS) do
    table.insert(bindings, hs.hotkey.bind(MOD, key, function()
      switchWorkspace(key)
    end))
    table.insert(bindings, hs.hotkey.bind(MOD_SHIFT, key, function()
      sendWindowToWorkspace(key)
    end))
  end

  return {
    menubar = menubar,
    screenWatcher = screenWatcher,
    appWatcher = appWatcher,
    bindings = bindings,
  }
end

return M
