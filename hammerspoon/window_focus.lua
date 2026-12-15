local M = {}

local MOD = { "ctrl", "cmd" }
local MIN_VISIBLE_SIDE = 30
local MIN_PERP_OVERLAP = 10
local EDGE_TOLERANCE = 12
local SCORE_TIE_TOLERANCE = 15

local function toRect(frame)
  return {
    x = frame.x,
    y = frame.y,
    x2 = frame.x + frame.w,
    y2 = frame.y + frame.h,
    cx = frame.x + frame.w / 2,
    cy = frame.y + frame.h / 2,
  }
end

local function appendIfLargeEnough(list, x, y, x2, y2)
  if (x2 - x) >= MIN_VISIBLE_SIDE and (y2 - y) >= MIN_VISIBLE_SIDE then
    list[#list + 1] = {
      x = x,
      y = y,
      x2 = x2,
      y2 = y2,
      cx = (x + x2) / 2,
      cy = (y + y2) / 2,
    }
  end
end

local function subtractRect(rects, occ)
  local remaining = {}
  for _, r in ipairs(rects) do
    if occ.x2 <= r.x or occ.x >= r.x2 or occ.y2 <= r.y or occ.y >= r.y2 then
      remaining[#remaining + 1] = r
    else
      local ix1 = math.max(r.x, occ.x)
      local iy1 = math.max(r.y, occ.y)
      local ix2 = math.min(r.x2, occ.x2)
      local iy2 = math.min(r.y2, occ.y2)

      appendIfLargeEnough(remaining, r.x, r.y, r.x2, iy1)
      appendIfLargeEnough(remaining, r.x, iy2, r.x2, r.y2)
      appendIfLargeEnough(remaining, r.x, iy1, ix1, iy2)
      appendIfLargeEnough(remaining, ix2, iy1, r.x2, iy2)
    end
  end
  return remaining
end

local function visibleCandidates(fromWin)
  local fromId = fromWin:id()
  local occluders = {}
  local candidates = {}

  -- Walk front-to-back so windows completely covered by foreground layouts are excluded.
  for z, win in ipairs(hs.window.orderedWindows()) do
    local id = win:id()
    local isFrom = fromId ~= nil and id == fromId

    if isFrom or (win:isStandard() and win:isVisible() and not win:isMinimized()) then
      local frame = win:frame()
      if frame.w > 0 and frame.h > 0 then
        local rect = toRect(frame)

        if not isFrom then
          local visible = { rect }
          for _, occ in ipairs(occluders) do
            visible = subtractRect(visible, occ)
            if #visible == 0 then
              break
            end
          end

          if #visible > 0 then
            candidates[#candidates + 1] = {
              win = win,
              z = z,
              rects = visible,
            }
          end
        end

        occluders[#occluders + 1] = rect
      end
    end
  end

  return candidates
end

local function axisMetrics(fromRect, r, direction)
  if direction == "west" then
    return fromRect.cx - r.cx,
      math.max(0, fromRect.x - r.x2),
      r.x2 <= fromRect.x + EDGE_TOLERANCE,
      math.max(0, math.min(fromRect.y2, r.y2) - math.max(fromRect.y, r.y)),
      math.max(0, math.max(fromRect.y - r.y2, r.y - fromRect.y2)),
      math.abs(r.cy - fromRect.cy)
  elseif direction == "east" then
    return r.cx - fromRect.cx,
      math.max(0, r.x - fromRect.x2),
      r.x >= fromRect.x2 - EDGE_TOLERANCE,
      math.max(0, math.min(fromRect.y2, r.y2) - math.max(fromRect.y, r.y)),
      math.max(0, math.max(fromRect.y - r.y2, r.y - fromRect.y2)),
      math.abs(r.cy - fromRect.cy)
  elseif direction == "north" then
    return fromRect.cy - r.cy,
      math.max(0, fromRect.y - r.y2),
      r.y2 <= fromRect.y + EDGE_TOLERANCE,
      math.max(0, math.min(fromRect.x2, r.x2) - math.max(fromRect.x, r.x)),
      math.max(0, math.max(fromRect.x - r.x2, r.x - fromRect.x2)),
      math.abs(r.cx - fromRect.cx)
  else
    return r.cy - fromRect.cy,
      math.max(0, r.y - fromRect.y2),
      r.y >= fromRect.y2 - EDGE_TOLERANCE,
      math.max(0, math.min(fromRect.x2, r.x2) - math.max(fromRect.x, r.x)),
      math.max(0, math.max(fromRect.x - r.x2, r.x - fromRect.x2)),
      math.abs(r.cx - fromRect.cx)
  end
end

local function isBetter(a, b)
  if not b then
    return true
  end
  if math.abs(a.score - b.score) > SCORE_TIE_TOLERANCE then
    return a.score < b.score
  end
  return a.z < b.z
end

local function findTarget(fromWin, direction)
  local fromRect = toRect(fromWin:frame())
  local bestStrict = nil
  local bestRelaxed = nil

  for _, candidate in ipairs(visibleCandidates(fromWin)) do
    local strictScore = nil
    local relaxedScore = nil

    for _, r in ipairs(candidate.rects) do
      local primaryCenterDist, primaryGap, beyondEdge, perpOverlap, perpGap, perpCenterDist =
        axisMetrics(fromRect, r, direction)

      if primaryCenterDist > 0 then
        if perpOverlap >= MIN_PERP_OVERLAP then
          local score = primaryGap * 4 + perpCenterDist
          if not strictScore or score < strictScore then
            strictScore = score
          end
        elseif beyondEdge or primaryCenterDist > perpCenterDist then
          local score = primaryGap * 2 + perpGap * 4 + perpCenterDist * 0.5
          if not relaxedScore or score < relaxedScore then
            relaxedScore = score
          end
        end
      end
    end

    if strictScore then
      local entry = { win = candidate.win, score = strictScore, z = candidate.z }
      if isBetter(entry, bestStrict) then
        bestStrict = entry
      end
    elseif relaxedScore then
      local entry = { win = candidate.win, score = relaxedScore, z = candidate.z }
      if isBetter(entry, bestRelaxed) then
        bestRelaxed = entry
      end
    end
  end

  if bestStrict then
    return bestStrict.win
  end
  if bestRelaxed then
    return bestRelaxed.win
  end
  return nil
end

local function focusDirection(direction)
  local win = hs.window.focusedWindow()
  if not win then
    return
  end

  local prevScreen = win:screen()
  local target = findTarget(win, direction)
  if not target then
    return
  end

  target:focus()

  local nextWin = hs.window.focusedWindow()
  if nextWin and nextWin:screen() ~= prevScreen then
    hs.mouse.absolutePosition(nextWin:frame().center)
  end
end

function M.start()
  local bindings = {
    hs.hotkey.bind(MOD, "h", function() focusDirection("west") end),
    hs.hotkey.bind(MOD, "j", function() focusDirection("south") end),
    hs.hotkey.bind(MOD, "k", function() focusDirection("north") end),
    hs.hotkey.bind(MOD, "l", function() focusDirection("east") end),
  }

  return bindings
end

return M
