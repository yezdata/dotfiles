local M = {}

local MIN_WIDTH = 200
local MIN_HEIGHT = 150
local DRAG_INTERVAL_NS = 16 * 1000 * 1000

local state = {
  active = false,
  window = nil,
  appElement = nil,
  hadEnhancedUI = false,
  startMouse = nil,
  startFrame = nil,
  resizeLeft = false,
  resizeTop = false,
  lastUpdateNs = 0,
}

local function windowUnderPoint(point)
  local elem = hs.axuielement.systemWideElement():elementAtPosition(point.x, point.y)
  if elem then
    local axWin = elem:attributeValue("AXWindow")
    if not axWin then
      local current = elem
      for _ = 1, 10 do
        if not current then
          break
        end
        if current:attributeValue("AXRole") == "AXWindow" then
          axWin = current
          break
        end
        current = current:attributeValue("AXParent")
      end
    end
    if axWin then
      local win = axWin:asHSWindow()
      if win then
        return win
      end
    end
  end
  return hs.window.focusedWindow()
end

local function finishResize()
  if state.appElement and state.hadEnhancedUI then
    state.appElement:setAttributeValue("AXEnhancedUserInterface", true)
  end
  state.active = false
  state.window = nil
  state.appElement = nil
  state.hadEnhancedUI = false
  state.startMouse = nil
  state.startFrame = nil
  state.lastUpdateNs = 0
end

local function applyResize(mousePos)
  local dx = mousePos.x - state.startMouse.x
  local dy = mousePos.y - state.startMouse.y

  local f = state.startFrame
  local newX, newY, newW, newH = f.x, f.y, f.w, f.h

  if state.resizeLeft then
    newW = math.max(MIN_WIDTH, f.w - dx)
    newX = f.x + (f.w - newW)
  else
    newW = math.max(MIN_WIDTH, f.w + dx)
  end

  if state.resizeTop then
    newH = math.max(MIN_HEIGHT, f.h - dy)
    newY = f.y + (f.h - newH)
  else
    newH = math.max(MIN_HEIGHT, f.h + dy)
  end

  state.window:setFrame(hs.geometry.rect(newX, newY, newW, newH), 0)
end

local function handleEvent(event)
  local eventType = event:getType()
  local flags = event:getFlags()

  if eventType == hs.eventtap.event.types.rightMouseDown then
    if not flags:containExactly({ "ctrl", "cmd" }) then
      return false
    end

    local mousePos = event:location()
    local win = windowUnderPoint(mousePos)
    if not win then
      return false
    end

    local frame = win:frame()
    local app = win:application()
    local appElement = app and hs.axuielement.applicationElement(app) or nil
    local hadEnhancedUI = false

    -- Chromium/Electron apps lag or snap back during rapid setFrame calls when AXEnhancedUserInterface is enabled.
    if appElement then
      hadEnhancedUI = appElement:attributeValue("AXEnhancedUserInterface") == true
      if hadEnhancedUI then
        appElement:setAttributeValue("AXEnhancedUserInterface", false)
      end
    end

    state.active = true
    state.window = win
    state.appElement = appElement
    state.hadEnhancedUI = hadEnhancedUI
    state.startMouse = mousePos
    state.startFrame = frame
    state.resizeLeft = mousePos.x < (frame.x + frame.w / 2)
    state.resizeTop = mousePos.y < (frame.y + frame.h / 2)
    state.lastUpdateNs = 0

    return true
  end

  if not state.active then
    return false
  end

  if eventType == hs.eventtap.event.types.flagsChanged then
    if not flags:containExactly({ "ctrl", "cmd" }) then
      finishResize()
    end
    return false
  end

  if eventType == hs.eventtap.event.types.rightMouseDragged then
    local now = hs.timer.absoluteTime()
    if (now - state.lastUpdateNs) >= DRAG_INTERVAL_NS then
      state.lastUpdateNs = now
      applyResize(event:location())
    end
    return true
  end

  if eventType == hs.eventtap.event.types.rightMouseUp then
    applyResize(event:location())
    finishResize()
    return true
  end

  return false
end

function M.start()
  local tap = hs.eventtap.new({
    hs.eventtap.event.types.rightMouseDown,
    hs.eventtap.event.types.rightMouseDragged,
    hs.eventtap.event.types.rightMouseUp,
    hs.eventtap.event.types.flagsChanged,
  }, handleEvent)
  tap:start()
  return tap
end

return M
