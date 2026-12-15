local M = {}

local GAP = 2
local SIZE_STEP = 30
local MIN_WIDTH = 200
local MIN_HEIGHT = 150
local FRAME_TOLERANCE = 12

local MOD = { "ctrl", "alt" }
local MOD_SHIFT = { "ctrl", "alt", "shift" }
local MOD_CMD = { "ctrl", "alt", "cmd" }

local previousFrames = {}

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

local function savePreviousFrame(win)
  local id = win:id()
  if id then
    previousFrames[id] = win:frame()
  end
end

local function usableFrameForScreen(screen)
  local sf = screen:frame()
  return {
    x = sf.x + GAP,
    y = sf.y + GAP,
    w = sf.w - (GAP * 2),
    h = sf.h - (GAP * 2),
  }
end

local function framesMatch(a, b)
  return math.abs(a.x - b.x) <= FRAME_TOLERANCE
    and math.abs(a.y - b.y) <= FRAME_TOLERANCE
    and math.abs(a.w - b.w) <= FRAME_TOLERANCE
    and math.abs(a.h - b.h) <= FRAME_TOLERANCE
end

local function halfRect(screen, edge)
  local f = usableFrameForScreen(screen)
  local halfW = math.floor((f.w - GAP) / 2)
  local halfH = math.floor((f.h - GAP) / 2)

  if edge == "left" then
    return hs.geometry.rect(f.x, f.y, halfW, f.h)
  elseif edge == "right" then
    return hs.geometry.rect(f.x + halfW + GAP, f.y, f.w - halfW - GAP, f.h)
  elseif edge == "top" then
    return hs.geometry.rect(f.x, f.y, f.w, halfH)
  elseif edge == "bottom" then
    return hs.geometry.rect(f.x, f.y + halfH + GAP, f.w, f.h - halfH - GAP)
  end
end

local ADJACENT_SCREEN = {
  left = { method = "toWest", opposite = "right" },
  right = { method = "toEast", opposite = "left" },
  top = { method = "toNorth", opposite = "bottom" },
  bottom = { method = "toSouth", opposite = "top" },
}

local function snapHalf(edge)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local screen = win:screen()
  local targetRect = halfRect(screen, edge)

  -- Repeating the same half shortcut moves the window to the opposite half on the adjacent monitor.
  if framesMatch(win:frame(), targetRect) then
    local adj = ADJACENT_SCREEN[edge]
    local nextScreen = screen[adj.method](screen, nil, true)
    if nextScreen and nextScreen ~= screen then
      savePreviousFrame(win)
      local nextRect = halfRect(nextScreen, adj.opposite)
      setFrameClean(win, nextRect)
      hs.mouse.absolutePosition(nextRect.center)
    end
    return
  end

  savePreviousFrame(win)
  setFrameClean(win, targetRect)
end

local function snapCorner(corner)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  savePreviousFrame(win)
  local f = usableFrameForScreen(win:screen())
  local halfW = math.floor((f.w - GAP) / 2)
  local halfH = math.floor((f.h - GAP) / 2)
  local rect

  if corner == "topLeft" then
    rect = hs.geometry.rect(f.x, f.y, halfW, halfH)
  elseif corner == "topRight" then
    rect = hs.geometry.rect(f.x + halfW + GAP, f.y, f.w - halfW - GAP, halfH)
  elseif corner == "bottomLeft" then
    rect = hs.geometry.rect(f.x, f.y + halfH + GAP, halfW, f.h - halfH - GAP)
  elseif corner == "bottomRight" then
    rect = hs.geometry.rect(f.x + halfW + GAP, f.y + halfH + GAP, f.w - halfW - GAP, f.h - halfH - GAP)
  end

  setFrameClean(win, rect)
end

local function columnRect(screen, startCol, spanCols, totalCols)
  local f = usableFrameForScreen(screen)
  local colW = (f.w - (GAP * (totalCols - 1))) / totalCols
  local x = math.floor(f.x + (startCol - 1) * (colW + GAP))
  local rightEdge = math.floor(f.x + (startCol - 1 + spanCols) * colW + (startCol - 1 + spanCols - 1) * GAP)
  if startCol - 1 + spanCols == totalCols then
    rightEdge = f.x + f.w
  end

  return hs.geometry.rect(x, f.y, rightEdge - x, f.h)
end

local function cycleColumns(positions, spanCols, totalCols)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local screen = win:screen()
  local current = win:frame()
  local nextIndex = 1

  for i, startCol in ipairs(positions) do
    if framesMatch(current, columnRect(screen, startCol, spanCols, totalCols)) then
      nextIndex = (i % #positions) + 1
      break
    end
  end

  savePreviousFrame(win)
  setFrameClean(win, columnRect(screen, positions[nextIndex], spanCols, totalCols))
end

local function maximize()
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  savePreviousFrame(win)
  local f = usableFrameForScreen(win:screen())
  setFrameClean(win, hs.geometry.rect(f.x, f.y, f.w, f.h))
end

local function almostMaximize()
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  savePreviousFrame(win)
  local f = usableFrameForScreen(win:screen())
  local w = math.floor(f.w * 0.9)
  local h = math.floor(f.h * 0.9)
  local x = f.x + math.floor((f.w - w) / 2)
  local y = f.y + math.floor((f.h - h) / 2)
  setFrameClean(win, hs.geometry.rect(x, y, w, h))
end

local function adjustSize(delta)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  savePreviousFrame(win)
  local f = usableFrameForScreen(win:screen())
  local wf = win:frame()

  local newW = math.max(MIN_WIDTH, math.min(f.w, wf.w + (delta * 2)))
  local newH = math.max(MIN_HEIGHT, math.min(f.h, wf.h + (delta * 2)))
  local newX = wf.x - math.floor((newW - wf.w) / 2)
  local newY = wf.y - math.floor((newH - wf.h) / 2)

  newX = math.max(f.x, math.min(f.x + f.w - newW, newX))
  newY = math.max(f.y, math.min(f.y + f.h - newH, newY))

  setFrameClean(win, hs.geometry.rect(newX, newY, newW, newH))
end

local function center()
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  savePreviousFrame(win)
  local f = usableFrameForScreen(win:screen())
  local wf = win:frame()
  local x = f.x + math.floor((f.w - wf.w) / 2)
  local y = f.y + math.floor((f.h - wf.h) / 2)
  setFrameClean(win, hs.geometry.rect(x, y, wf.w, wf.h))
end

local function restore()
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local id = win:id()
  if id and previousFrames[id] then
    setFrameClean(win, previousFrames[id])
    previousFrames[id] = nil
  end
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

local function moveToScreen(direction)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local screens = screensOrderedByX()
  if #screens < 2 then
    return
  end

  local current = win:screen()
  local currentIndex = 1
  for i, s in ipairs(screens) do
    if s == current then
      currentIndex = i
      break
    end
  end

  local nextIndex = direction == "next"
    and ((currentIndex % #screens) + 1)
    or (((currentIndex - 2) % #screens) + 1)

  local target = screens[nextIndex]
  if target and target ~= current then
    savePreviousFrame(win)
    win:moveToScreen(target, false, true, 0)
    hs.mouse.absolutePosition(win:frame().center)
  end
end

function M.start()
  local bindings = {
    hs.hotkey.bind(MOD, "h", function() snapHalf("left") end),
    hs.hotkey.bind(MOD, "j", function() snapHalf("bottom") end),
    hs.hotkey.bind(MOD, "k", function() snapHalf("top") end),
    hs.hotkey.bind(MOD, "l", function() snapHalf("right") end),

    hs.hotkey.bind(MOD, "u", function() snapCorner("topLeft") end),
    hs.hotkey.bind(MOD, "i", function() snapCorner("topRight") end),
    hs.hotkey.bind(MOD, "o", function() snapCorner("bottomLeft") end),
    hs.hotkey.bind(MOD, "p", function() snapCorner("bottomRight") end),

    hs.hotkey.bind(MOD, "g", function() cycleColumns({ 1, 2, 3 }, 1, 3) end),
    hs.hotkey.bind(MOD, "e", function() cycleColumns({ 1, 1.5, 2 }, 2, 3) end),

    hs.hotkey.bind(MOD, "delete", maximize),
    hs.hotkey.bind(MOD, "return", almostMaximize),
    hs.hotkey.bind(MOD, "=", function() adjustSize(SIZE_STEP) end),
    hs.hotkey.bind(MOD, "-", function() adjustSize(-SIZE_STEP) end),
    hs.hotkey.bind(MOD, "c", center),
    hs.hotkey.bind(MOD_SHIFT, "delete", restore),

    hs.hotkey.bind(MOD_CMD, "right", function() moveToScreen("next") end),
    hs.hotkey.bind(MOD_CMD, "left", function() moveToScreen("previous") end),
  }

  return bindings
end

return M
