-- Fightcade Input Overlay v1.0.0 (persistent viewer settings)
-- Target: Fightcade FBNeo, Super Street Fighter II Turbo (ssf2xjr1).
-- Run manually from Game > Lua Scripting > New Lua Script Window
-- WHILE WATCHING a replay. Browse to this file, then Run.
-- No emulator files are modified. This script only reads inputs and draws.
-- It refuses to read inputs unless FBNeo confirms replay/spectator mode.
-- Quit/Stop the script to remove the overlay.

local VERSION = "1.0.0"
-- The separately packaged add-on uses the existing training-mode
-- callback list. Standalone loading continues to use gui.register.
local TRAINING_ADDON_ONLY = false
local settings = {
    persistSettings = true,
    -- Optional path override (use / in Windows paths, or double backslashes).
    -- nil uses %LOCALAPPDATA% on Windows, or the script/working directory.
    settingsPath = nil,
    -- Presets: "classic", "midnight", "competition", "original".
    skin = "classic",
    -- Optional Lua hotkey to cycle themes. Set 0 to disable.
    skinHotkey = 1,
    showButtonLabels = true,
    -- Cosmetic release fade; 0 disables it. Only currently held buttons
    -- have the fully illuminated cap, white rim and pressed-label style.
    afterglowFrames = 4,   -- 0-12 emulated frames, or draw ticks if unavailable
    afterglowStrength = 0.50, -- 0-0.85 blend toward the active button color
    punchRowOffset = 2, -- top row shifted right of the kick row, native pixels
    position = "bottom",  -- "top" or "bottom"
    margin = 4, -- top margin
    bottomClearance = 0, -- align panels with the bottom edge
    panelGap = 30, -- native pixels between P1 and P2, for spectator indicator
    offsetX = 0, -- from centered position; positive moves right
    positionHotkeys = true, -- optional Lua hotkeys 2-5 for positioning
    nudgeStep = 1, -- native emulator pixels per hotkey press
    -- 0-255 opacity for the panel background (not the controls).
    panelOpacity = 220,
    -- Whole-overlay alpha multiplier; 100 retains the approved look.
    overlayOpacity = 100, -- percent, 20-100
    opacityHotkey = 6, -- Alt+6 cycles opacity; 0 disables the shortcut
    -- Fine-tune button labels in native emulator pixels. Positive = right/down.
    buttonLabelOffsetX = 1,
    buttonLabelOffsetY = 0
}

local function message(s) print("[Input Overlay " .. VERSION .. "] " .. s) end
if TRAINING_ADDON_ONLY then message("Training Mode add-on file executed.") end
-- Plain-text, allowlisted preferences. Never execute the settings file.
local preferenceSpec = {
    {"skin", "choice", {classic=true, midnight=true, competition=true, original=true}},
    {"skinHotkey", "int", 0, 16},
    {"showButtonLabels", "bool"},
    {"afterglowFrames", "int", 0, 12},
    {"afterglowStrength", "number", 0, 0.85},
    {"punchRowOffset", "int", 0, 6},
    {"position", "choice", {top=true, bottom=true}},
    {"margin", "int", 0, 1000},
    {"bottomClearance", "int", 0, 1000},
    {"panelGap", "int", 0, 512},
    {"offsetX", "int", -2048, 2048},
    {"positionHotkeys", "bool"},
    {"nudgeStep", "int", 1, 16},
    {"panelOpacity", "int", 0, 255},
    {"overlayOpacity", "int", 20, 100},
    {"opacityHotkey", "int", 0, 9},
    {"buttonLabelOffsetX", "int", -4, 4},
    {"buttonLabelOffsetY", "int", -4, 4}
}
local preferenceLookup = {}
for _, spec in ipairs(preferenceSpec) do preferenceLookup[spec[1]] = spec end

local function preferenceValue(spec, value)
    local kind = spec[2]
    if kind == "choice" then
        if type(value) == "string" and spec[3][value] then return value end
    elseif kind == "bool" then
        if value == true or value == "true" or value == "1" then return true end
        if value == false or value == "false" or value == "0" then return false end
    else
        local n = tonumber(value)
        if n and n == n and n > -math.huge and n < math.huge and n >= spec[3] and n <= spec[4] then
            if kind ~= "int" or n == math.floor(n) then return n end
        end
    end
    return nil
end

local function pathJoin(directory, name)
    local sep = directory:find("\\",1,true) and "\\" or "/"
    if directory:sub(-1) == "/" or directory:sub(-1) == "\\" then return directory .. name end
    return directory .. sep .. name
end
local function findSettingsPath()
    if type(settings.settingsPath) == "string" and #settings.settingsPath > 0 then
        return settings.settingsPath, "custom"
    end
    -- Stable across versioned download folders on Windows.
    if os and type(os.getenv) == "function" then
        local ok, directory = pcall(os.getenv, "LOCALAPPDATA")
        if ok and type(directory) == "string" and #directory > 0 then
            return pathJoin(directory, "Fightcade_Input_Overlay.settings.ini"), "Windows profile"
        end
    end
    -- Fallback: put the file beside the Lua script if possible.
    if debug and type(debug.getinfo) == "function" then
        local ok, info = pcall(debug.getinfo, findSettingsPath, "S")
        local source = ok and type(info) == "table" and info.source or nil
        if type(source) == "string" and source:sub(1,1) == "@" then
            local directory = source:sub(2):match("^(.*[/\\])[^/\\]+$")
            if directory then return pathJoin(directory, "Fightcade_Input_Overlay.settings.ini"), "script folder" end
        end
    end
    return "Fightcade_Input_Overlay.settings.ini", "emulator working folder"
end

local configPath, configFound, savedContents, settingsChecked = nil, false, nil, false
local function openFile(path, mode)
    if not io or type(io.open) ~= "function" then return nil, "file I/O unavailable" end
    local ok, file, err = pcall(io.open, path, mode)
    if not ok then return nil, tostring(file) end
    return file, err
end
local function readSettingsFile(path)
    local file = openFile(path, "r")
    if not file then return nil end
    local ok, contents = pcall(function() return file:read(16385) end)
    pcall(function() file:close() end)
    if not ok or not contents or #contents > 16384 then
        message("Settings file unreadable or too large; ignoring it.")
        return nil
    end
    return contents
end
local function serializeSettings()
    local lines = {"# Fightcade Input Overlay preferences; edit values, then reload the Lua script."}
    for _, spec in ipairs(preferenceSpec) do
        local value = preferenceValue(spec, settings[spec[1]])
        if value ~= nil then lines[#lines+1] = spec[1] .. "=" .. tostring(value) end
    end
    return table.concat(lines, "\n") .. "\n"
end
local function loadSettings()
    if not settings.persistSettings then
        message("Persistent settings disabled; using Lua defaults.")
        return
    end
    if not io or type(io.open) ~= "function" then
        message("File I/O unavailable; using Lua defaults.")
        return
    end
    local location
    configPath, location = findSettingsPath()
    message("Settings file (" .. location .. "): " .. configPath)
    local contents = readSettingsFile(configPath)
    if not contents then
        -- Recover the previous known-good file if a Windows replacement
        -- was interrupted between moving the old file and installing the new one.
        contents = readSettingsFile(configPath .. ".bak")
        if contents then message("Recovered preferences from backup.") end
    end
    if not contents then
        message("No saved preferences found. Defaults will be saved when viewing starts.")
        return
    end
    local count, ignored = 0, 0
    for line in contents:gmatch("[^\r\n]+") do
        local key, raw = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if key then
            local spec = preferenceLookup[key]
            local value = spec and preferenceValue(spec, raw)
            if spec and value ~= nil then
                settings[key] = value
                count = count+1
            else
                ignored = ignored+1
            end
        end
    end
    local original = readSettingsFile(configPath)
    configFound = original ~= nil
    if configFound then savedContents = serializeSettings() end
    message("Loaded " .. count .. " saved preferences" .. (ignored > 0 and ("; ignored " .. ignored .. " invalid/unknown entries") or "") .. ".")
end

local function renameFile(from, to)
    if not os or type(os.rename) ~= "function" then return false end
    local ok, result = pcall(os.rename, from, to)
    return ok and not not result
end
local function removeFile(path)
    if os and type(os.remove) == "function" then pcall(os.remove, path) end
end
local function saveSettings()
    if not settings.persistSettings or not configPath then return end
    local contents = serializeSettings()
    if contents == savedContents then return end
    -- Write a complete temporary file first; never truncate the prior file.
    local temp, backup = configPath .. ".tmp", configPath .. ".bak"
    local file, err = openFile(temp, "w")
    if not file then message("Settings NOT saved: " .. tostring(err)); return end
    local okWrite, wrote = pcall(function() return file:write(contents) end)
    local okClose, closed = pcall(function() return file:close() end)
    if not okWrite or not wrote or not okClose or not closed then
        removeFile(temp)
        message("Settings NOT saved: write failed.")
        return
    end
    if not renameFile(temp, configPath) then
        -- On Windows, rename may refuse to replace an existing file.
        -- Preserve a backup and restore it if installation fails.
        local previous = openFile(configPath,"r")
        if previous then
            pcall(function() previous:close() end)
            removeFile(backup)
            if not renameFile(configPath,backup) then
                removeFile(temp)
                message("Settings NOT saved: could not preserve previous file.")
                return
            end
            if not renameFile(temp,configPath) then
                renameFile(backup,configPath)
                removeFile(temp)
                message("Settings NOT saved: could not replace file; prior preferences preserved in .bak.")
                return
            end
        else
            removeFile(temp)
            message("Settings NOT saved: could not create settings file.")
            return
        end
    end
    savedContents, configFound = contents, true
    message("Settings saved: " .. configPath)
end
local function ensureSettingsOnView()
    if settingsChecked then return end
    settingsChecked = true
    if not configFound then saveSettings() end
end
loadSettings()

local function modeFlag(name)
    local f = emu and emu[name]
    if type(f) ~= "function" then return false, "unavailable" end
    local ok, v = pcall(f)
    if not ok then return false, "error" end
    -- Some FBNeo builds appear to return the API function itself when
    -- the replay flag is true (rather than a boolean). This compatibility
    -- case is deliberately narrow: an unrelated function is not accepted.
    -- The offline Test Game negative control is required to confirm it.
    if name == "isreplay" and type(v) == "function" then
        if v == f then
            return true, "function (self; compatibility)"
        end
        return false, "function (unexpected; blocked)"
    end
    return v == true or v == 1, tostring(v)
end

local function isViewing()
    local replay, replayStatus = modeFlag("isreplay")
    local spectator, spectatorStatus = modeFlag("isspectator")
    return replay or spectator, "isreplay=" .. replayStatus ..
        ", isspectator=" .. spectatorStatus
end

local function supportedRom()
    if type(emu.romname) ~= "function" then return false, "unknown" end
    local rom = emu.romname()
    local parent = type(emu.parentname) == "function" and emu.parentname() or ""
    -- Limit the prototype to ST. Other titles need their own input mapping.
    return rom == "ssf2xjr1" or rom == "ssf2xj" or rom == "ssf2t" or
        rom == "ssf2tu" or rom == "ssf2tur1" or rom == "ssf2ta" or
        parent == "ssf2t", tostring(rom)
end

if not emu or not gui or not joypad or type(joypad.get) ~= "function" or
    type(gui.register) ~= "function" or type(gui.box) ~= "function" or
    type(gui.line) ~= "function" or type(gui.text) ~= "function" or
    type(emu.screenwidth) ~= "function" or type(emu.screenheight) ~= "function" then
    message("Required FBNeo Lua drawing/input functions are missing.")
    return
end

-- FBNeo's joypad.get() uses named digital inputs, normally P1 Up,
-- P1 Weak Punch, etc. Match common spelling variants without depending
-- on input enumeration order or Windows keyboard mappings.
local aliases = {
    up = {"up"}, down = {"down"}, left = {"left"}, right = {"right"},
    lp = {"weakpunch", "lightpunch", "jab", "lp", "button1", "fire1"},
    mp = {"mediumpunch", "strong", "mp", "button2", "fire2"},
    hp = {"heavypunch", "strongpunch", "hardpunch", "fierce", "hp", "button3", "fire3"},
    lk = {"weakkick", "lightkick", "short", "lk", "button4", "fire4"},
    mk = {"mediumkick", "forward", "mk", "button5", "fire5"},
    hk = {"heavykick", "strongkick", "roundhouse", "hk", "button6", "fire6"}
}
local buttonIds = {"lp", "mp", "hp", "lk", "mk", "hk"}
local labels = {"LP", "MP", "HP", "LK", "MK", "HK"}
local lookup = {}
for id, names in pairs(aliases) do
    for _, name in ipairs(names) do lookup[name] = id end
end
local function normalize(s) return string.lower(s):gsub("[^%w]", "") end
local function pressed(v) return v == true or (type(v) == "number" and v ~= 0) end

-- Keep mappings for keys discovered during the viewing session, but
-- never retain pressed states from earlier frames.
local seen = {{}, {}}
local function decode(raw)
    local state = {{}, {}}
    for key, val in pairs(raw) do
        if type(key) == "string" then
            local player, inputName = normalize(key):match("^p([12])(.+)$")
            local id = inputName and lookup[inputName]
            if player and id then
                local n = tonumber(player)
                seen[n][id] = true
                state[n][id] = state[n][id] or pressed(val)
            end
        end
    end
    return state
end
local function mappedCount(n)
    local count = 0
    for _ in pairs(seen[n]) do count = count + 1 end
    return count
end

-- Track only the visual time since the last observed held input.
-- This state is separate from the decoded current controller state.
local lastActive = {{}, {}}
local lastGlowClock, glowClockMode, drawTicks = nil, nil, 0
local function resetAfterglow()
    lastActive = {{}, {}}
    lastGlowClock, glowClockMode, drawTicks = nil, nil, 0
end
local function updateAfterglow(states)
    local weights = {{}, {}}
    local duration = math.max(0, math.min(12, math.floor(tonumber(settings.afterglowFrames) or 4)))
    local strength = math.max(0, math.min(0.85, tonumber(settings.afterglowStrength) or 0.50))
    if duration == 0 or strength == 0 then
        if glowClockMode then resetAfterglow() end
        return weights
    end

    drawTicks = drawTicks+1
    local now, mode = drawTicks, "draw callbacks"
    -- Prefer emulated time: redraws of the same paused frame should not
    -- deplete the afterglow. Some builds do not expose a valid counter.
    if type(emu.framecount) == "function" then
        local ok, count = pcall(emu.framecount)
        if ok and type(count) == "number" and count == count and count >= 0 and count < math.huge then
            now, mode = math.floor(count), "emulated frames"
        end
    end
    if mode ~= glowClockMode then
        lastActive = {{}, {}}
        message("Afterglow: " .. duration .. " " .. mode)
    elseif lastGlowClock and now < lastGlowClock then
        -- Seeking/rewinding/rollback: discard effects from future frames.
        lastActive = {{}, {}}
    end
    glowClockMode, lastGlowClock = mode, now

    for p=1,2 do
        for _, id in ipairs(buttonIds) do
            if states[p][id] == true then
                lastActive[p][id] = now
            else
                local last = lastActive[p][id]
                if last then
                    local age = math.max(1, now-last)
                    if age <= duration then
                        weights[p][id] = strength*(duration-age+1)/duration
                    else
                        lastActive[p][id] = nil
                    end
                end
            end
        end
    end
    return weights
end

-- Numeric FBNeo color blending without bit-library dependencies.
local function blendColor(from, to, amount)
    local result = 0
    for _, multiplier in ipairs({16777216, 65536, 256, 1}) do
        local a = math.floor(from/multiplier)%256
        local b = math.floor(to/multiplier)%256
        result = result+math.floor(a+(b-a)*amount+0.5)*multiplier
    end
    return result
end

-- Original arcade-deck skins. Colors are FBNeo 0xRRGGBBAA.
-- The original skin keeps the v0.1.3 palette and geometry.
local skins = {
    classic = {
        title = "Classic Arcade",
        panel = 0xD7DDD8FF, outline = 0x374B48FF, edge = 0xF8FAF3FF,
        trim = 0x6E9388FF, shade = 0x77908AFF, inner = 0x253B38FF,
        base = 0x223330FF, rim = 0x6E8480FF, metal = 0xA8B9B5FF,
        highlight = 0xF8FFFFFF, text = 0x1A302BFF, muted = 0x617D73FF, black = 0x071015FF,
        players = {
            {active=0x84F7AEFF, inactive=0x208C60FF, outer=0x156B49FF, ball=0x31A976FF, accent=0x136B46FF, gloss=0x79CCA2FF},
            {active=0xFFB4D2FF, inactive=0xBA4178FF, outer=0x8C2759FF, ball=0xD85894FF, accent=0x962A60FF, gloss=0xF8A8CEFF}
        }
    },
    midnight = {
        title = "Midnight Neon",
        panel = 0x101721FF, outline = 0x42536BFF, edge = 0x283E55FF,
        trim = 0x27495AFF, shade = 0x070D14FF, inner = 0x0B111CFF,
        base = 0x111B29FF, rim = 0x465B73FF, metal = 0xC1D6E9FF,
        highlight = 0xF4FCFFFF, text = 0xE7F5FFFF, muted = 0x97AFC2FF, black = 0x071015FF,
        players = {
            {active=0x68E9FFFF, inactive=0x214968FF, outer=0x297C94FF, ball=0x258AA7FF, accent=0x77E3FAFF, gloss=0x5DB2D1FF},
            {active=0xF9A1FFFF, inactive=0x502D67FF, outer=0x854AB8FF, ball=0x9E4DD0FF, accent=0xF7B6FFFF, gloss=0xC27FE7FF}
        }
    },
    competition = {
        title = "Competition",
        panel = 0x2B3035FF, outline = 0x68727CFF, edge = 0x4F5963FF,
        trim = 0x616D79FF, shade = 0x151A20FF, inner = 0x1A2027FF,
        base = 0x12171EFF, rim = 0x65717FFF, metal = 0xBDC8D3FF,
        highlight = 0xF7FBFFFF, text = 0xE7EDF4FF, muted = 0x9DA8B5FF, black = 0x071015FF,
        players = {
            {active=0xFF8C78FF, inactive=0x862C26FF, outer=0xB74938FF, ball=0xD74939FF, accent=0xFF9B8CFF, gloss=0xEE8274FF},
            {active=0x86C4FFFF, inactive=0x235A93FF, outer=0x3978B6FF, ball=0x3B83CBFF, accent=0x9FD2FFFF, gloss=0x77B4ECFF}
        }
    },
    original = {
        title = "Original",
        panel = 0x1C262EFF, outline = 0x65747DFF, dark = 0x10171DFF, base = 0x11191FFF,
        rim = 0x66747EFF, metal = 0xA9BAC6FF, highlight = 0xE8F4FFFF,
        text = 0xE5EFF5FF, muted = 0x9CAEB8FF, black = 0x071015FF,
        players = {
            {active=0x72E6A5FF, inactive=0x244D3DFF, outer=0x489C73FF},
            {active=0xFF96B9FF, inactive=0x563143FF, outer=0xBA608CFF}
        }
    }
}
local skinOrder = {"classic", "midnight", "competition", "original"}
local skinIndex = 1
for i, name in ipairs(skinOrder) do
    if name == settings.skin then skinIndex = i end
end
local colors = skins[skinOrder[skinIndex]]
local function changeSkin()
    skinIndex = skinIndex % #skinOrder + 1
    colors = skins[skinOrder[skinIndex]]
    settings.skin = skinOrder[skinIndex]
    message("Skin: " .. colors.title)
    saveSettings()
end
local function panelColor()
    local a = math.max(0, math.min(255, math.floor(tonumber(settings.panelOpacity) or 220)))
    return math.floor(colors.panel/256)*256+a
end
-- Scale each drawing primitive's existing alpha without changing FBNeo's
-- global gui.opacity state. This preserves RGB, geometry and button states.
local function applyOpacity(color)
    local percent = math.max(20, math.min(100, tonumber(settings.overlayOpacity) or 100))
    if percent == 100 then return color end
    local a = color % 256
    return color - a + math.floor(a * percent / 100 + 0.5)
end
local function drawLine(x1, y1, x2, y2, color)
    gui.line(x1, y1, x2, y2, applyOpacity(color))
end
local function drawBox(x1, y1, x2, y2, fill, outline)
    gui.box(x1, y1, x2, y2, applyOpacity(fill), applyOpacity(outline))
end
local function drawText(x, y, text, fg, bg)
    gui.text(x, y, text, applyOpacity(fg), applyOpacity(bg))
end
-- 0% is temporary visibility-off, not a persisted opacity preference.
-- New Lua sessions retain the last visible opacity rather than starting hidden.
local opacitySteps = {100, 80, 60, 40, 20, 0}
local overlayHidden = false
-- FBNeo retains the previous Lua GUI buffer if no primitive is drawn.
-- Clear only in standalone mode, where this script owns that entire buffer.
-- Native clear drops the buffer even if no new drawing is performed.
local function clearOverlayBuffer(allowFallback)
    if TRAINING_ADDON_ONLY then return end
    if type(gui.clearuncommitted) == "function" then
        local ok = pcall(gui.clearuncommitted)
        if ok then return end
    end
    -- Compatibility fallback: a transparent zero-length line invokes
    -- gui_prepare() and resets the previous frame's GUI alpha buffer.
    -- Only use this from the GUI callback, not from a hotkey callback.
    if allowFallback then gui.line(0, 0, 0, 0, 0x00000000) end
end
local function cycleOpacity()
    if not isViewing() or not supportedRom() then return end
    local current = overlayHidden and 0 or (tonumber(settings.overlayOpacity) or 100)
    local nextOpacity = 100
    for _, step in ipairs(opacitySteps) do
        if step < current then nextOpacity = step; break end
    end
    if nextOpacity == 0 then
        overlayHidden = true
        resetAfterglow()
        clearOverlayBuffer(false)
        message("Overlay opacity: 0% (OFF)")
        return -- retain last saved visible opacity
    end
    overlayHidden = false
    settings.overlayOpacity = nextOpacity
    message("Overlay opacity: " .. nextOpacity .. "%")
    saveSettings()
end
local function circle(cx, cy, r, color)
    for dy = -r, r do
        local dx = math.floor(math.sqrt(r*r - dy*dy))
        drawLine(cx-dx, cy+dy, cx+dx, cy+dy, color)
    end
end
local function framedCircle(x, y, r, fill, rim)
    circle(x, y, r, rim)
    circle(x, y, r-1, fill)
end
local function centerText(x, y, text, color, background)
    drawText(x - #text*2, y, text, color, background or colors.black)
end
local PANEL_WIDTH, PANEL_HEIGHT = 106, 38
local function drawPlayer(x, y, n, state, panelWidth, glow)
    local theme = colors.players[n]
    local original = skinOrder[skinIndex] == "original"
    drawBox(x, y, x+panelWidth-1, y+PANEL_HEIGHT-1, panelColor(), colors.outline)
    if original then
        drawLine(x+1, y+1, x+panelWidth-2, y+1, theme.outer)
    else
        -- A thin bevel and accent stripe, with no separate player-name header.
        drawLine(x+1, y+1, x+panelWidth-3, y+1, colors.edge)
        drawLine(x+1, y+2, x+1, y+PANEL_HEIGHT-3, colors.edge)
        drawLine(x+2, y+PANEL_HEIGHT-2, x+panelWidth-2, y+PANEL_HEIGHT-2, colors.shade)
        drawLine(x+panelWidth-2, y+2, x+panelWidth-2, y+PANEL_HEIGHT-3, colors.shade)
        drawLine(x+5, y+1, x+30, y+1, theme.outer)
    end
    -- A circular gate with eight direction ticks, a moving shaft and ball top.
    local cx, cy = x+20, y+19
    framedCircle(cx, cy, 15, colors.base, colors.rim)
    if not original then
        -- Recessed stick well and subtly highlighted steel ring.
        circle(cx, cy, 13, colors.inner)
        drawLine(cx-6, cy-13, cx+6, cy-13, colors.metal)
        drawLine(cx-6, cy+13, cx+6, cy+13, colors.shade)
    end
    local dx = (state.right and 1 or 0) - (state.left and 1 or 0)
    local dy = (state.down and 1 or 0) - (state.up and 1 or 0)
    for i = 0,7 do
        local a = i*math.pi/4
        local gx = math.floor(math.sin(a)*12+0.5)
        local gy = math.floor(-math.cos(a)*12+0.5)
        local dirX = math.floor(math.sin(a)+0.5)
        local dirY = math.floor(-math.cos(a)+0.5)
        circle(cx+gx, cy+gy, 1, (dx == dirX and dy == dirY) and theme.active or colors.rim)
    end
    -- Opposite directional presses are marked instead of pretending neutral.
    local conflict = (state.left and state.right) or (state.up and state.down)
    local distance = (dx ~= 0 and dy ~= 0) and 6 or 8
    local bx, by = cx+dx*distance, cy+dy*distance
    drawLine(cx-1, cy, bx-1, by, colors.metal)
    drawLine(cx, cy, bx, by, colors.metal)
    drawLine(cx+1, cy, bx+1, by, colors.metal)
    if original then
        framedCircle(bx, by, 6, conflict and 0xE9B253FF or theme.outer, colors.black)
        circle(bx-2, by-2, 2, colors.highlight)
    else
        -- Rounded ball top: bevel, colored resin and a specular highlight.
        framedCircle(bx, by, 6, conflict and 0xE9B253FF or theme.ball, colors.black)
        drawLine(bx-3, by+3, bx+3, by+3, theme.outer)
        circle(bx-2, by-2, 2, theme.gloss)
        circle(bx-3, by-3, 1, colors.highlight)
    end
    if conflict then drawText(x+2, y+28, "!", 0xFFCB7BFF, colors.black) end

    -- Two staggered rows of three standard arcade buttons.
    local spacing = 20
    local punchOffset = math.max(0, math.min(6, math.floor(tonumber(settings.punchRowOffset) or 2)))
    for i = 1,6 do
        local col, row = (i-1)%3, math.floor((i-1)/3)
        local px = x+49+col*spacing+(1-row)*punchOffset
        local py = y+10+row*17
        local id = buttonIds[i]
        local active = state[id] == true
        local capColor = active and theme.active or theme.inactive
        if not active and glow[id] then
            capColor = blendColor(theme.inactive, theme.active, glow[id])
        end
        if original then
            framedCircle(px, py, 8, capColor,
                active and colors.highlight or theme.outer)
            if active then drawLine(px-4, py-4, px+4, py-4, colors.highlight) end
        else
            -- Arcade button: dark mounting collar, colored bezel, polished cap.
            -- Pressed state is a bright filled cap with a white rim.
            circle(px, py+1, 8, colors.black)
            circle(px, py, 8, active and colors.highlight or theme.outer)
            circle(px, py, 6, capColor)
            drawLine(px-3, py-4, px+3, py-4, active and colors.highlight or theme.gloss)
            drawLine(px-3, py+4, px+3, py+4, theme.outer)
        end
        if settings.showButtonLabels then
            local fg = active and colors.black or (original and colors.text or 0xF5F9FCFF)
            centerText(px+settings.buttonLabelOffsetX, py-3+settings.buttonLabelOffsetY, labels[i], fg,
                active and theme.active or colors.black)
        end
    end
end

-- Geometry is measured in native emulated pixels, never desktop pixels.
local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end
local function layout(w, h)
    local gap = clamp(math.floor(tonumber(settings.panelGap) or 30), 0, w-PANEL_WIDTH*2)
    local totalWidth = PANEL_WIDTH*2+gap
    local centerX = math.floor((w-totalWidth)/2)
    local x = clamp(centerX+math.floor(tonumber(settings.offsetX) or 0), 0, w-totalWidth)
    local topMargin = clamp(math.floor(tonumber(settings.margin) or 4), 0, h-PANEL_HEIGHT-9)
    local clearance = clamp(math.floor(tonumber(settings.bottomClearance) or 0), 0, h-PANEL_HEIGHT-9)
    local y = settings.position == "top" and topMargin or h-PANEL_HEIGHT-clearance
    return x, y, centerX, gap, totalWidth
end
local lastPositionReport
local function reportPosition(w, h, force)
    local x, y, centerX, gap, totalWidth = layout(w, h)
    local report = string.format(
        "POSITION: resolution=%dx%d, x=%d, y=%d, width=%d, height=%d, offsetX=%d, bottomClearance=%d, topMargin=%d, panelGap=%d, p1X=%d, p2X=%d",
        w,h,x,y,totalWidth,PANEL_HEIGHT,x-centerX,h-y-PANEL_HEIGHT,y,gap,x,x+PANEL_WIDTH+gap)
    if force or report ~= lastPositionReport then
        message(report)
        lastPositionReport = report
    end
end
local function nudge(dx, dy)
    -- Cosmetic movement only. Do not call joypad.get or inject input here.
    local w, h = emu.screenwidth(), emu.screenheight()
    if type(w) ~= "number" or type(h) ~= "number" or w < 300 or h < 70 then
        return
    end
    local x, y, centerX, gap, totalWidth = layout(w, h)
    local step = math.max(1, math.floor(tonumber(settings.nudgeStep) or 1))
    settings.offsetX = clamp(x+dx*step, 0, w-totalWidth)-centerX
    if settings.position == "top" then
        settings.margin = clamp(y+dy*step, 0, h-PANEL_HEIGHT-9)
    else
        settings.bottomClearance = clamp(h-PANEL_HEIGHT-y-dy*step, 0, h-PANEL_HEIGHT-9)
    end
    reportPosition(w,h,true)
    saveSettings()
end

local lastStatus, printedKeys, announcedMapping = nil, false, false
local hadView = false
local function render()
    local viewing, modeInfo = isViewing()
    local supported, rom = supportedRom()
    local status = (viewing and supported and "VIEWING" or "BLOCKED") .. " / " .. rom .. " / " .. modeInfo
    if status ~= lastStatus then
        message(status)
        lastStatus = status
    end
    if not viewing or not supported then
        if hadView then
            clearOverlayBuffer(true)
            seen = {{}, {}}
            printedKeys, announcedMapping = false, false
            resetAfterglow()
        end
        hadView = false
        return -- Never read the players' inputs in an unconfirmed mode.
    end
    hadView = true
    ensureSettingsOnView()
    -- Explicitly discard the previous GUI frame. Merely skipping calls
    -- would let some FBNeo builds keep displaying the last overlay image.
    -- No input reads or visible primitives while hidden; Alt+6 stays active.
    if overlayHidden then
        clearOverlayBuffer(true)
        return
    end
    local w, h = emu.screenwidth(), emu.screenheight()
    if type(w) ~= "number" or type(h) ~= "number" or w < 300 or h < 70 then
        resetAfterglow()
        return
    end
    local raw = joypad.get()
    if type(raw) ~= "table" then
        resetAfterglow()
        return
    end
    if not printedKeys and next(raw) then
        local keys = {}
        for key in pairs(raw) do
            if type(key) == "string" then keys[#keys+1] = key end
        end
        table.sort(keys)
        message("Detected input keys: " .. table.concat(keys, " | "))
        printedKeys = true
    end
    local states = decode(raw)
    local afterglow = updateAfterglow(states)
    local m1, m2 = mappedCount(1), mappedCount(2)
    if not announcedMapping and m1 == 10 and m2 == 10 then
        message("All 20 standard ST inputs detected. Watch the controls to confirm accuracy.")
        announcedMapping = true
    end
    local x, y, centerX, gap = layout(w,h)
    local panelWidth = PANEL_WIDTH
    reportPosition(w,h,false)
    drawPlayer(x, y, 1, states[1], panelWidth, afterglow[1])
    drawPlayer(x+panelWidth+gap, y, 2, states[2], panelWidth, afterglow[2])
    if m1 < 10 or m2 < 10 then
        local msg = string.format("Mapping inputs: P1 %d/10  P2 %d/10", m1, m2)
        centerText(math.floor(w/2), settings.position == "top" and y+PANEL_HEIGHT+1 or y-9, msg, colors.highlight)
    end
end

if TRAINING_ADDON_ONLY then
    -- v0.22.10.28 uses guiregister; newer Training Mode uses
    -- interactiveguiregister. Append to exactly one active callback list.
    local hostCallbacks, hostHook
    if type(registers) == "table" then
        if type(registers.interactiveguiregister) == "table" then
            hostCallbacks, hostHook = registers.interactiveguiregister, "interactiveguiregister"
        elseif type(registers.guiregister) == "table" then
            hostCallbacks, hostHook = registers.guiregister, "guiregister"
        end
    end
    if not hostCallbacks then
        message("Training Mode add-on interface unavailable; overlay not registered. Use the standalone Lua file.")
        return
    end
    -- Do not call gui.register or bind Lua hotkeys in Training Mode:
    -- that would replace/interfere with its existing handlers.
    if type(_G) == "table" and _G.FightcadeInputOverlayAddonRegistered then
        message("Training Mode overlay already registered.")
        return
    end
    table.insert(hostCallbacks, render)
    if type(_G) == "table" then _G.FightcadeInputOverlayAddonRegistered = true end
    message("Loaded via Fightcade Training Mode add-on (registers." .. hostHook .. "). Existing Training Mode hotkeys retained.")
    message("Use the saved preferences file or standalone Lua to configure the overlay.")
    return
end

message("Loaded. Waiting for verified ST replay/spectator mode.")
message("Skin: " .. colors.title)
message("Overlay opacity: " .. settings.overlayOpacity .. "%")
if input and type(input.registerhotkey) == "function" and
    type(settings.skinHotkey) == "number" and settings.skinHotkey > 0 then
    local ok = pcall(input.registerhotkey, settings.skinHotkey, changeSkin)
    if ok then
        message("Lua hotkey " .. settings.skinHotkey .. ": cycle skins (usually Alt+" .. settings.skinHotkey .. ").")
    else
        message("Skin hotkey unavailable; change settings.skin in the Lua file.")
    end
else
    message("Change settings.skin in the Lua file to select another look.")
end
if settings.positionHotkeys and input and type(input.registerhotkey) == "function" then
    local entries = {
        {2, 0, -1, "up"}, {3, 0, 1, "down"},
        {4, -1, 0, "left"}, {5, 1, 0, "right"}
    }
    for _, entry in ipairs(entries) do
        local slot, dx, dy, direction = entry[1], entry[2], entry[3], entry[4]
        if slot ~= settings.skinHotkey then
            local ok, result = pcall(input.registerhotkey, slot, function() nudge(dx,dy) end)
            if ok and result ~= false then
                message("Lua hotkey " .. slot .. ": move overlay " .. direction .. " (usually Alt+" .. slot .. ").")
            else
                message("Position hotkey " .. slot .. " unavailable; edit offsetX/bottomClearance manually.")
            end
        else
            message("Position hotkey " .. slot .. " conflicts with skinHotkey; skipped.")
        end
    end
else
    message("Live position hotkeys unavailable or disabled; adjust offsetX/bottomClearance in the Lua file.")
end
if input and type(input.registerhotkey) == "function" and settings.opacityHotkey > 0 then
    local slot = settings.opacityHotkey
    if slot == settings.skinHotkey or (settings.positionHotkeys and slot >= 2 and slot <= 5) then
        message("Opacity hotkey " .. slot .. " conflicts with another shortcut; set opacityHotkey=6 in preferences.")
    else
        local ok, result = pcall(input.registerhotkey, slot, cycleOpacity)
        if ok and result ~= false then
            message("Lua hotkey " .. slot .. ": cycle overlay opacity including OFF (usually Alt+" .. slot .. ").")
        else
            message("Opacity hotkey unavailable; edit overlayOpacity in preferences.")
        end
    end
end
message("If BLOCKED or an error appears, send the Lua console text for diagnosis.")
gui.register(render)
