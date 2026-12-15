local M = {}

local DEBOUNCE_SECONDS = 0.2
local SYNC_CMD = 'export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"; exec "$HOME/bin/theme" --sync-mode "$1"'

local lastMode = nil
local runningTask = nil

local function currentMode()
  return hs.host.interfaceStyle() == "Dark" and "dark" or "light"
end

local function syncTheme()
  local mode = currentMode()
  if mode == lastMode then
    return
  end
  lastMode = mode

  if runningTask and runningTask:isRunning() then
    runningTask:terminate()
  end

  runningTask = hs.task.new("/bin/sh", function()
    runningTask = nil
  end, { "-c", SYNC_CMD, "_", mode })

  if runningTask then
    runningTask:start()
  end
end

function M.start()
  local debouncedSync = hs.timer.delayed.new(DEBOUNCE_SECONDS, syncTheme)

  local watcher = hs.distributednotifications.new(function()
    debouncedSync:start()
  end, "AppleInterfaceThemeChangedNotification")
  watcher:start()

  -- Sync once on startup in case macOS appearance changed while Hammerspoon was not running.
  syncTheme()

  return {
    watcher = watcher,
    debouncedSync = debouncedSync,
  }
end

return M
