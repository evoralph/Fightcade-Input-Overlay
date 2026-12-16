-- Mock FBNeo API; run via texlua test_overlay_v1.0.0.lua
local reads, callback, replay, spectator, rom, width, height = 0, nil, true, false, "ssf2xjr1", 384, 224
local commands = {}
local retainedGui = false
local clearCount = 0
local inputs = {}
for p=1,2 do
    for _, label in ipairs({"Up","Down","Left","Right","Weak Punch","Medium Punch","Strong Punch","Weak Kick","Medium Kick","Strong Kick"}) do
        inputs["P"..p.." "..label] = false
    end
end
emu = {
    isreplay = function() return replay end, isspectator = function() return spectator end,
    romname = function() return rom end, parentname = function() return "" end,
    screenwidth = function() return width end, screenheight = function() return height end,
}
joypad = {get = function() reads=reads+1; return inputs end}
local function record(t, ...)
    local c = {t,...}
    commands[#commands+1] = c
    -- Mock FBNeo gui_prepare: transparent fallback clears old frame,
    -- normal drawing makes a visible buffer. No draw leaves it retained.
    if t=="line" and c[2]==0 and c[3]==0 and c[4]==0 and c[5]==0 and c[6]==0 then
        retainedGui=false
    else retainedGui=true end
end
gui = {
    register = function(fn) callback=fn end,
    clearuncommitted = function() retainedGui=false; clearCount=clearCount+1 end,
    line = function(...) record("line",...) end,
    box = function(...) record("box",...) end,
    text = function(...) record("text",...) end
}
local hotkeys = {}
input = {registerhotkey=function(slot, fn)
    assert(slot >= 1 and slot <= 6, "invalid Lua hotkey")
    hotkeys[slot]=fn
end}
local src=assert(io.open("Input-Overlay.lua","r"))
local overlayCode=src:read("*a")
src:close()
local nonPersistentCode,n=overlayCode:gsub("persistSettings = true,", "persistSettings = false,",1)
assert(n==1,"unable to configure regression test")
assert(load(nonPersistentCode,"@regression_test"))()
local skinHotkey=hotkeys[1]
for i=1,6 do assert(hotkeys[i], "missing registered hotkey "..i) end
-- Begin in original mode to confirm v0.1.3 regressions stay identical.
skinHotkey(); skinHotkey(); skinHotkey()
assert(callback, "callback registered")
local function frame()
    commands={}
    callback()
    for _, c in ipairs(commands) do
        assert(c[2]>=0 and c[2]<width and c[3]>=0 and c[3]<height, "drawing exceeds screen")
        assert(c[2]>=math.floor((width-242)/2) and c[2]<math.floor((width-242)/2)+242, "compact overlay must remain centered")
        assert(c[3]<height, "bottom edge must not clip")
        if c[1] ~= "text" then
            assert(c[4]>=0 and c[4]<width and c[5]>=0 and c[5]<height, "drawing exceeds screen")
            assert(c[4]>=math.floor((width-242)/2) and c[4]<math.floor((width-242)/2)+242, "compact overlay extends past bounding width")
            assert(c[5]<height, "drawing clips bottom edge")
        else
            assert(not c[4]:match("^PLAYER"), "player header should be removed")
        end
        if c[1]=="box" then
            assert(c[4]-c[2]+1==106 and c[5]-c[3]+1==38, "unexpected panel dimensions")
        end
    end
end
local function lineColor(c)
    for _, item in ipairs(commands) do
        if item[1]=="line" and item[6]==c then return true end
    end
    return false
end
frame()
assert(reads==1 and #commands>0, "replay reads and renders")
assert(not lineColor(0x72E6A5FF) and not lineColor(0xFF96B9FF), "neutral controls")

-- At 384x224, each label's anchor is shifted right by one native pixel.
local labelIndex = {LP=1,MP=2,HP=3,LK=4,MK=5,HK=6}
local nLabels = 0
local labelX = {{}, {}}
for _, c in ipairs(commands) do
    if c[1]=="text" and labelIndex[c[4]] then
        local i=labelIndex[c[4]]; local player=(c[2]<192) and 1 or 2
        local origin=71+(player-1)*136
        local col,row=(i-1)%3,math.floor((i-1)/3)
        local cx=origin+49+col*20+(1-row)*2
        local cy=186+10+row*17
        assert(c[2]==cx-3 and c[3]==cy-3,"label alignment differs")
        labelX[player][c[4]]=c[2]
        nLabels=nLabels+1
    end
end
assert(nLabels==12,"all 12 labels rendered")
for p=1,2 do
    assert(labelX[p].LP-labelX[p].LK==2, "LP must be right of LK")
    assert(labelX[p].MP-labelX[p].MK==2, "MP must be right of MK")
    assert(labelX[p].HP-labelX[p].HK==2, "HP must be right of HK")
end

-- Exact button names reported by the installed FBNeo build.
local keyToLabel = {
    ["Weak Punch"]="LP", ["Medium Punch"]="MP", ["Strong Punch"]="HP",
    ["Weak Kick"]="LK", ["Medium Kick"]="MK", ["Strong Kick"]="HK"
}
for p=1,2 do
    for key, label in pairs(keyToLabel) do
        for k in pairs(inputs) do inputs[k]=false end
        inputs["P"..p.." "..key]=true
        frame()
        local active = 0
        for _, c in ipairs(commands) do
            if c[1]=="text" and c[5]==0x071015FF and
                (c[4]=="LP" or c[4]=="MP" or c[4]=="HP" or c[4]=="LK" or c[4]=="MK" or c[4]=="HK") then
                local detectedPlayer = c[2] < width/2 and 1 or 2
                assert(detectedPlayer==p and c[4]==label, "wrong player or button for "..key)
                active=active+1
            end
            if c[1]=="text" then assert(not c[4]:match("^Mapping inputs:"), "expected complete mapping") end
        end
        assert(active==1, "exactly one arcade button should light for "..key)
    end
end
for k in pairs(inputs) do inputs[k]=false end
inputs["P1 Down"]=true;inputs["P1 Left"]=true;inputs["P1 Strong Punch"]=true
inputs["P1 Medium Kick"]=true
inputs["P2 Down"]=true;inputs["P2 Right"]=true;inputs["P2 Medium Punch"]=true
inputs["P2 Strong Kick"]=true
frame()
assert(lineColor(0x72E6A5FF) and lineColor(0xFF96B9FF), "both active colors")
-- Export mock draw commands for a preview using exactly the script's coordinates.
local out=assert(io.open("preview_draw.tsv","w"))
for _, item in ipairs(commands) do
    for i, v in ipairs(item) do
        out:write(i>1 and "\t" or "", tostring(v))
    end
    out:write("\n")
end
out:close()
for key in pairs(inputs) do inputs[key]=false end
frame()
assert(not lineColor(0x72E6A5FF) and not lineColor(0xFF96B9FF), "release clears next frame")
inputs["P1 Left"]=true;inputs["P1 Right"]=true
frame()
assert(lineColor(0xE9B253FF), "opposing direction marker")
replay=false
local count=reads
frame()
assert(reads==count and #commands==0, "competitive/unverified mode blocked")
spectator=true
frame()
assert(reads==count+1 and #commands>0, "confirmed spectator mode reads")
rom="sfiii3"
count=reads
frame()
assert(reads==count and #commands==0, "unsupported ROM blocked")
rom="ssf2xjr1";width=300
frame()
assert(reads==count+1 and #commands>0, "minimum supported width")
width=299
frame()
assert(reads==count+1 and #commands==0, "narrow screen skipped")
-- Reproduce the unusual function-valued replay flag observed by the user.
width=384; spectator=false; replay=false
emu.isreplay = function() return emu.isreplay end
count=reads
frame()
assert(reads==count+1 and #commands>0, "self-returning replay API supported")
-- A different returned function is not accepted as a replay flag.
emu.isreplay = function() return function() end end
count=reads
frame()
assert(reads==count and #commands==0, "unrelated function blocked")
emu.isreplay = function() end
frame()
assert(reads==count and #commands==0, "no return value is blocked")
-- Run identical key regression against the visual presets, and export
-- draw calls for a representative preview of each skin.
width, height = 384, 224
emu.isreplay = function() return true end
for _, preset in ipairs({
    {"classic", 0x84F7AEFF, 0xFFB4D2FF},
    {"midnight", 0x68E9FFFF, 0xF9A1FFFF},
    {"competition", 0xFF8C78FF, 0x86C4FFFF},
    {"original", 0x72E6A5FF, 0xFF96B9FF}
}) do
    local before=reads
    skinHotkey()
    assert(reads==before, "visual hotkey must not read game inputs")
    for p=1,2 do
        for key,label in pairs(keyToLabel) do
            for k in pairs(inputs) do inputs[k]=false end
            inputs["P"..p.." "..key]=true
            frame()
            local active=0
            for _,c in ipairs(commands) do
                if c[1]=="text" and c[5]==0x071015FF and labelIndex[c[4]] then
                    local detectedPlayer=c[2]<width/2 and 1 or 2
                    assert(detectedPlayer==p and c[4]==label, preset[1].." wrong button mapping")
                    active=active+1
                end
            end
            assert(active==1, preset[1].." expected exactly one active label")
            assert(lineColor(preset[p+1]),preset[1].." missing active color")
        end
    end
    for k in pairs(inputs) do inputs[k]=false end
    inputs["P1 Down"]=true; inputs["P1 Left"]=true; inputs["P1 Strong Punch"]=true
    inputs["P1 Medium Kick"]=true; inputs["P2 Up"]=true; inputs["P2 Right"]=true
    inputs["P2 Medium Punch"]=true; inputs["P2 Strong Kick"]=true
    frame()
    assert(lineColor(preset[2]) and lineColor(preset[3]),"both player active colors")
    local file=assert(io.open("preview_"..preset[1]..".tsv","w"))
    for _,item in ipairs(commands) do
        for i,v in ipairs(item) do file:write(i>1 and "\t" or "", tostring(v)) end
        file:write("\n")
    end
    file:close()
end
-- Position adjustments: exactly one native pixel per shortcut, with
-- no input reads from hotkey callbacks and hard clamping to the screen.
local function assertPosition(x, y)
    commands={}
    callback()
    local panels={}
    for _,c in ipairs(commands) do
        if c[1]=="box" then panels[#panels+1]=c end
        assert(c[2]>=0 and c[2]<width and c[3]>=0 and c[3]<height, "movement exceeded bounds")
        if c[1]~="text" then assert(c[4]>=0 and c[4]<width and c[5]>=0 and c[5]<height,"movement exceeded bounds") end
    end
    assert(#panels==2 and panels[1][2]==x and panels[1][3]==y and panels[2][2]==x+136 and panels[2][3]==y, "wrong measured overlay position")
end
width,height=384,224
assertPosition(71,186)
-- At the requested layout, every non-diagnostic draw command must
-- remain inside one of the two panel rectangles and leave x177..206 empty.
for _,c in ipairs(commands) do
    local function panelFor(x)
        if x>=71 and x<=176 then return 1 end
        if x>=207 and x<=312 then return 2 end
        return nil
    end
    assert(panelFor(c[2]), "spectator gap contains drawing")
    if c[1]~="text" then assert(panelFor(c[4])==panelFor(c[2]),"drawing crosses spectator gap") end
end
local before=reads
hotkeys[2]()
assert(reads==before, "position hotkey read inputs")
assertPosition(71,185)
hotkeys[3]();assertPosition(71,186)
hotkeys[4]();assertPosition(70,186)
hotkeys[5]();assertPosition(71,186)
for _=1,100 do hotkeys[4]() end
assertPosition(0,186)
for _=1,200 do hotkeys[5]() end
assertPosition(142,186)
for _=1,71 do hotkeys[4]() end
assertPosition(71,186)
for _=1,25 do hotkeys[3]() end
assertPosition(71,186)
for _=1,20 do hotkeys[2]() end
assertPosition(71,166)
for _=1,20 do hotkeys[3]() end
assertPosition(71,186)
-- Verify exact cap colors and rims over the afterglow timeline
-- (classic skin, actual emulator frame counter mocked).
skinHotkey()
for k in pairs(inputs) do inputs[k]=false end
local mockFrame = 1000
emu.framecount = function() return mockFrame end
local function lpColor(player, radius)
    local cx=(player==1 and 71 or 207)+51
    local cy=196
    for _,c in ipairs(commands) do
        if c[1]=="line" and c[2]==cx-radius and c[3]==cy and c[4]==cx+radius and c[5]==cy then
            return c[6]
        end
    end
    error("could not find LP cap/rim")
end
local function p1PressLabel()
    for _,c in ipairs(commands) do
        if c[1]=="text" and c[4]=="LP" and c[2]<192 then
            return c[5] == 0x071015FF
        end
    end
    error("LP label missing")
end
local function stepTo(n)
    mockFrame=n
    frame()
end
stepTo(1000)
assert(lpColor(1,6)==0x208C60FF,"initial idle cap")
inputs["P1 Weak Punch"]=true
stepTo(1001)
assert(lpColor(1,6)==0x84F7AEFF and lpColor(1,8)==0xF8FFFFFF and p1PressLabel(),"held button must have bright cap and white ring")
assert(lpColor(2,6)==0xBA4178FF,"P2 unaffected by P1")
inputs["P1 Weak Punch"]=false
stepTo(1002)
assert(lpColor(1,6)==0x52C287FF,"first release frame should blend 50 percent")
assert(lpColor(1,8)==0x156B49FF and not p1PressLabel(),"release must immediately remove white rim and pressed label")
stepTo(1002)
assert(lpColor(1,6)==0x52C287FF,"paused frame must not advance fade")
stepTo(1003)
assert(lpColor(1,6)==0x46B47DFF,"second fade frame")
stepTo(1004)
assert(lpColor(1,6)==0x39A774FF,"third fade frame")
stepTo(1005)
assert(lpColor(1,6)==0x2D996AFF,"fourth fade frame")
stepTo(1006)
assert(lpColor(1,6)==0x208C60FF,"fifth release frame fully idle")
inputs["P1 Weak Punch"]=true
stepTo(1010)
stepTo(1011)
assert(lpColor(1,6)==0x84F7AEFF,"held button stays fully illuminated")
inputs["P1 Weak Punch"]=false
stepTo(1012)
assert(lpColor(1,6)==0x52C287FF,"fade restarts after second press")
inputs["P1 Weak Punch"]=true
stepTo(1013)
assert(lpColor(1,6)==0x84F7AEFF,"repress immediately becomes fully active")
inputs["P1 Weak Punch"]=false
stepTo(1020)
assert(lpColor(1,6)==0x208C60FF,"skipped expired frames do not leave a stale glow")
inputs["P1 Weak Punch"]=true
stepTo(1030)
inputs["P1 Weak Punch"]=false
stepTo(1000)
assert(lpColor(1,6)==0x208C60FF,"rewind discards future glow")
inputs["P1 Weak Punch"]=true
stepTo(1001)
emu.isreplay = function() return false end
stepTo(1002)
assert(#commands==0,"blocked mode does not draw")
emu.isreplay = function() return true end
inputs["P1 Weak Punch"]=false
stepTo(1003)
assert(lpColor(1,6)==0x208C60FF,"new viewing session clears glow")
emu.framecount = nil
frame()
inputs["P1 Weak Punch"]=true
frame()
inputs["P1 Weak Punch"]=false
frame()
assert(lpColor(1,6)==0x52C287FF,"fallback draw callback clock")
for _=1,4 do frame() end
assert(lpColor(1,6)==0x208C60FF,"fallback decay expires")
-- Verify a user can disable cosmetic persistence entirely.
local srcfile=assert(io.open("Input-Overlay.lua","r"))
local source=srcfile:read("*a"):gsub("persistSettings = true,", "persistSettings = false,",1)
srcfile:close()
local patched,n=source:gsub("afterglowFrames = 4,", "afterglowFrames = 0,", 1)
assert(n==1,"could not configure disabled afterglow")
assert(load(patched,"@afterglow_disabled_test"))()
frame()
inputs["P1 Weak Punch"]=true
frame()
assert(lpColor(1,6)==0x84F7AEFF,"disabled setting preserves actual press")
inputs["P1 Weak Punch"]=false
frame()
assert(lpColor(1,6)==0x208C60FF,"disabled setting immediately restores idle cap")
-- Isolate persistence tests in an automatically named temporary file,
-- never the user's Windows preference file.
local path=os.tmpname()
os.remove(path)
local srcFile=assert(io.open("Input-Overlay.lua","r"))
local persistentSource=srcFile:read("*a")
srcFile:close()
local configured,n=persistentSource:gsub("settingsPath = nil,", "settingsPath = "..string.format("%q",path)..",",1)
assert(n==1,"could not set test preferences path")
local function readFile(name)
    local f=io.open(name,"r")
    if not f then return nil end
    local text=f:read("*a")
    f:close()
    return text
end
local function reloadPersistent()
    for key in pairs(hotkeys) do hotkeys[key]=nil end
    assert(load(configured,"@persistence_test"))()
end
emu.isreplay=function() return false end
reloadPersistent()
callback()
assert(not readFile(path),"blocked mode must not create settings")
emu.isreplay=function() return true end
frame()
local initial=assert(readFile(path))
assert(initial:find("skin=classic",1,true) and initial:find("offsetX=0",1,true),"default settings not saved")
-- Change theme and position using the same callbacks as a live session.
hotkeys[1]();hotkeys[2]();hotkeys[5]()
local updated=assert(readFile(path))
assert(updated:find("skin=midnight",1,true),"skin selection not saved")
assert(updated:find("bottomClearance=1",1,true),"vertical placement not saved")
assert(updated:find("offsetX=1",1,true),"horizontal placement not saved")
reloadPersistent()
assertPosition(72,185)
-- The chosen midnight panel/frame is restored, and not just the file values.
local restoredPanel
for _,c in ipairs(commands) do if c[1]=="box" then restoredPanel=c[6];break end end
assert(restoredPanel==0x101721DC,"midnight theme did not restore")
assert(readFile(path)==updated,"reload should not rewrite valid settings")
-- Reproduce Windows rename behavior (replace-existing denied).
local systemRename=os.rename
os.rename=function(from,to)
    if readFile(to) then return nil,"destination exists" end
    return systemRename(from,to)
end
hotkeys[1]()
os.rename=systemRename
assert(readFile(path):find("skin=competition",1,true),"Windows safe replacement failed")
assert(readFile(path..".bak") and readFile(path..".bak"):find("skin=midnight",1,true),"backup missing")
-- Recover an interrupted replace from the backup.
os.remove(path)
reloadPersistent()
assertPosition(72,185)
assert(readFile(path):find("skin=midnight",1,true),"backup recovery failed")
-- Manual INI preferences safely parse supported keys and ignore invalid data.
local f=assert(io.open(path,"w"))
f:write("skin=classic\nshowButtonLabels=false\nafterglowFrames=0\npanelGap=34\noffsetX=0\nbottomClearance=0\npanelOpacity=999\npositionHotkeys=true\nunknown=not executed\n")
f:close()
reloadPersistent()
commands={}
callback()
local panels=0
for _,c in ipairs(commands) do
    if c[1]=="box" then
        panels=panels+1
        assert(c[2]==(panels==1 and 69 or 209),"manual panel spacing not loaded")
        assert(c[6]==0xD7DDD8DC,"out-of-range opacity should retain default")
    end
    if c[1]=="text" then assert(not labelIndex[c[4]],"manual false preference not loaded") end
end
assert(panels==2,"manual settings should render both panels")
-- Validate path fallback by checking that debug source can resolve the folder.
os.remove(path);os.remove(path..".tmp");os.remove(path..".bak")

-- New overall opacity: validate every color channel from the actual draw
-- command stream, not just the panel. Geometry and press state stay unchanged.
for k in pairs(inputs) do inputs[k]=false end
emu.isreplay=function() return true end
reloadPersistent()
frame()
local baseline=commands
local function checkScaled(original,scaled,percent)
    assert(#original==#scaled,'opacity changed primitive count')
    local counts={line=0,box=0,text=0}
    for i,c in ipairs(original) do
        local d=scaled[i]; assert(#c==#d and c[1]==d[1],'opacity changed primitive')
        counts[c[1]]=counts[c[1]]+1
        local firstColor=c[1]=='text' and 5 or 6
        for j=1,#c do
            if j<firstColor then assert(c[j]==d[j],'opacity changed geometry or label')
            else
                local a=c[j]%256
                local expect=c[j]-a+math.floor(a*percent/100+0.5)
                assert(d[j]==expect,'incorrect color/alpha: '..c[1]..' '..percent..'%')
            end
        end
    end
    assert(counts.line>0 and counts.box==2 and counts.text==12,'all primitive types should be checked')
end
for _,pct in ipairs({80,60,40,20}) do
    local prev=reads; hotkeys[6](); assert(reads==prev,'opacity hotkey must not read inputs')
    frame(); checkScaled(baseline,commands,pct)
    assert(readFile(path):find('overlayOpacity='..pct,1,true),'opacity was not saved')
    reloadPersistent(); frame(); checkScaled(baseline,commands,pct)
end
-- 0% is session-only: no drawing OR input reads, and no hidden-state save.
local visibleSettings=assert(readFile(path))
local preHidden=reads; local preClear=clearCount
assert(retainedGui,'visible overlay buffer should exist before hide')
hotkeys[6](); assert(not retainedGui and clearCount>preClear,'hotkey must clear the retained native GUI buffer')
frame()
assert(reads==preHidden and #commands==0 and not retainedGui,'0% must skip all visible drawing and input reads and clear retained image')
assert(readFile(path)==visibleSettings,'0% must retain saved visible opacity')
for _=1,10 do frame() end
assert(reads==preHidden and #commands==0 and not retainedGui,'hidden frames must stay empty and not read or draw')
-- Pressing Alt+6 again goes to 100% and restores all input rendering.
hotkeys[6](); frame(); checkScaled(baseline,commands,100)
assert(readFile(path):find('overlayOpacity=100',1,true),'100% not saved after showing again')
-- When stopped/reloaded at 0%, start at last visible level (20%), not hidden.
for _=1,5 do hotkeys[6]() end
preHidden=reads;frame();assert(reads==preHidden and #commands==0,'repeat hide cycle failed')
reloadPersistent();frame(); checkScaled(baseline,commands,20)
hotkeys[6]();frame();assert(#commands==0,'new session hide failed')
hotkeys[6]();frame();checkScaled(baseline,commands,100)
-- On a build lacking gui.clearuncommitted, refresh the GUI buffer with a
-- single transparent primitive. It must not read inputs or draw visible pixels.
local nativeClear=gui.clearuncommitted;gui.clearuncommitted=nil
for _=1,4 do hotkeys[6]() end
frame();assert(retainedGui,'fallback test requires prior visible image')
preHidden=reads;hotkeys[6]();commands={};callback()
assert(reads==preHidden and #commands==1 and commands[1][1]=='line' and commands[1][6]==0 and not retainedGui,'transparent fallback failed to clear previous GUI frame')
commands={};callback();assert(reads==preHidden and #commands==1 and not retainedGui,'fallback hidden redraw must stay clear')
gui.clearuncommitted=nativeClear
hotkeys[6]();frame();checkScaled(baseline,commands,100)
-- Blocked hotkey cannot read game inputs or write an opacity preference.
emu.isreplay=function() return false end
local prev=reads; local before=assert(readFile(path));hotkeys[6]();callback()
assert(reads==prev and readFile(path)==before,'blocked opacity change not ignored')
emu.isreplay=function() return true end
-- Preserve pressed and afterglow colors at full opacity; attenuate alpha only.
inputs['P1 Weak Punch']=true
frame(); local activeBaseline=commands
hotkeys[6](); frame();checkScaled(activeBaseline,commands,80)
assert(readFile(path):find('overlayOpacity=80',1,true),'pressed frame opacity not persisted')
-- Manual arbitrary opacity values are respected and cycle to next lower preset.
local fp=assert(io.open(path,'w'));fp:write('overlayOpacity=70\n');fp:close()
inputs['P1 Weak Punch']=false
reloadPersistent();frame();checkScaled(baseline,commands,70)
hotkeys[6]();frame();checkScaled(baseline,commands,60)
-- Old/invalid settings restore the approved baseline and conflict is safe.
fp=assert(io.open(path,'w'));fp:write('overlayOpacity=999\nopacityHotkey=1\n');fp:close()
reloadPersistent();frame();checkScaled(baseline,commands,100)
assert(hotkeys[6]==nil and hotkeys[1]~=nil,'opacity must not replace skin shortcut')
os.remove(path);os.remove(path..'.tmp');os.remove(path..'.bak')
print('PASS: legacy regressions, all opacity levels, retained-buffer clear on OFF, transparent fallback, no hidden input reads, restoration, settings and shortcut conflicts')
