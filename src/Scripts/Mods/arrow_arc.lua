-- arrow_arc v2.0.0: KCD2 弓 / 弩 / 火枪 预测抛物线 + 强化 3D 落点准星 + 玩家专属零抖动
-- 入口文件（Scripts/Mods/arrow_arc.lua）

ArrowArc = ArrowArc or {}
ArrowArc.version = "2.7.2"

local MODULES = { "config", "core", "sway", "livecfg", "aim", "weapon", "render", "menu", "studio_ui", "commands" }
local USER_DIR = "scripts/arrow_arc/user/"

local function bootLog(msg)
    msg = tostring(msg)
    if string.find(msg, "[\128-\255]") then msg = string.gsub(msg, "[\128-\255]", "?") end
    if System and System.LogAlways then System.LogAlways("[arrow_arc] " .. msg) end
end

ArrowArc.overlays = {}
ArrowArc.overlayErrs = {}
ArrowArc.overlayScan = "notrun"

local function warnDupes(kind, names)
    if #names < 2 then return end
    bootLog("** " .. #names .. " " .. kind .. " colour packs installed ["
            .. table.concat(names, ", ") .. "] -- last one wins **")
end

local function loadOverlays()
    if not (System and System.ScanDirectory) then ArrowArc.overlayScan = "nofn" return end
    local ok, files = pcall(System.ScanDirectory, USER_DIR, SCANDIR_FILES)
    if not ok then ArrowArc.overlayScan = "error" return end
    if type(files) ~= "table" then ArrowArc.overlayScan = "nontable" return end

    local names = {}
    for i = 1, #files do
        local f = files[i]
        if type(f) == "string" and #f > 4 and string.lower(string.sub(f, -4)) == ".lua" then
            names[#names + 1] = f
        end
    end
    if #names == 0 then ArrowArc.overlayScan = "empty" return end
    table.sort(names)
    ArrowArc.overlayScan = "ok"

    if type(ArrowArc.cfg) ~= "table" then
        ArrowArc.cfg = {}
    end

    local loaded, errs = {}, {}
    local lineNames, markNames = {}, {}
    for i = 1, #names do
        local n = names[i]
        local pfx = string.lower(string.sub(n, 1, 5))
        if pfx == "line_" then lineNames[#lineNames + 1] = n
        elseif pfx == "mark_" then markNames[#markNames + 1] = n end
        local o, err = pcall(Script.ReloadScript, USER_DIR .. n)
        if o then loaded[#loaded + 1] = n
        else errs[#errs + 1] = n .. ": " .. tostring(err) end
    end
    ArrowArc.overlays, ArrowArc.overlayErrs = loaded, errs
    bootLog("config packs: " .. #loaded .. " loaded [" .. table.concat(loaded, ", ") .. "]")
    if #errs > 0 then
        bootLog("** config pack(s) failed: " .. table.concat(errs, " | ") .. " **")
    end
    warnDupes("line", lineNames)
    warnDupes("mark", markNames)
end

if not (Script and Script.ReloadScript) then
    bootLog("** Script.ReloadScript missing -- cannot load submodules **")
else
    for i = 1, #MODULES do
        local path = "scripts/arrow_arc/" .. MODULES[i] .. ".lua"
        local ok, err = pcall(Script.ReloadScript, path)
        if not ok then
            bootLog("** failed to load " .. path .. ": " .. tostring(err) .. " **")
        end
        if MODULES[i] == "config" then loadOverlays() end
    end
end

if not (ArrowArc.W and ArrowArc.syncSway and ArrowArc.pollLiveCfg and ArrowArc.resetAimGate and ArrowArc.solvePose
        and ArrowArc.drawHud and ArrowArc.drawMenu and ArrowArc.drawStudioPreview and ArrowArc.DumpBones) then
    bootLog("** submodules incomplete, arrow_arc is not running **")
    return
end

local W   = ArrowArc.W
local cam = ArrowArc.cam
local log, guard = ArrowArc.log, ArrowArc.guard
local tickClock = ArrowArc.tickClock
local syncSway, resetSwayState = ArrowArc.syncSway, ArrowArc.resetSwayState
local pollLiveCfg = ArrowArc.pollLiveCfg
local updateCam, updateAimGate = ArrowArc.updateCam, ArrowArc.updateAimGate
local resetAimGate = ArrowArc.resetAimGate
local nearScan, solvePose, recOf = ArrowArc.nearScan, ArrowArc.solvePose, ArrowArc.recOf
local releaseLock = ArrowArc.releaseLock
local drawArc, drawHud = ArrowArc.drawArc, ArrowArc.drawHud
local drawMenu, ensureMenuBinds = ArrowArc.drawMenu, ArrowArc.ensureMenuBinds
local registerStudioUI, showPauseBtn, hideAllStudioUI = ArrowArc.registerStudioUI, ArrowArc.showPauseBtn, ArrowArc.hideAllStudioUI
local drawStudioPreview = ArrowArc.drawStudioPreview
local devWatchStep = ArrowArc.devWatchStep

local fmt = string.format

ArrowArc.drawing = false

local function stepPose()
    solvePose()
end

local function stepSway()
    syncSway(false)
end

local function stepLiveCfg()
    pollLiveCfg(false)
end

local function stepDraw()
    local show, isCharging = updateAimGate()
    local cfg = ArrowArc.cfg
    if not (cfg.trajectory or cfg.impactMark) then show = false end
    ArrowArc.drawing = show
    if not show then
        ArrowArc.hitDist, ArrowArc.hitTarget, ArrowArc.raysUsed = nil, false, 0
        return
    end
    local r = recOf(W.wpnClass)
    ArrowArc.raysUsed = drawArc(W.pos.x, W.pos.y, W.pos.z,
                                W.fireDir.x, W.fireDir.y, W.fireDir.z,
                                r.K, isCharging)
end

local function idleState()
    ArrowArc.drawing = false
    ArrowArc.hitDist, ArrowArc.hitTarget, ArrowArc.raysUsed = nil, false, 0
    resetAimGate()
end

function ArrowArc.Draw()
    if not ArrowArc.running then return end
    ArrowArc.tickCount = ArrowArc.tickCount + 1

    if ArrowArc.paused then
        idleState()
        if ArrowArc.studioOpen then guard("studio", drawStudioPreview) end
        return
    end

    if not ArrowArc.enabled then
        idleState()
        guard("sway", stepSway)
        if ArrowArc.showHud then guard("hud", drawHud) end
        return
    end

    if not pcall(updateCam) then cam.valid = false end

    if cam.valid then
        tickClock()
        guard("livecfg", stepLiveCfg)
        guard("sway", stepSway)
        guard("scan", nearScan)
        guard("pose", stepPose)
        guard("draw", stepDraw)
        if ArrowArc.menuOpen then guard("menu", drawMenu) end
        if ArrowArc.devWatch then guard("devwatch", devWatchStep) end
    else
        idleState()
    end
    if ArrowArc.showHud then guard("hud", drawHud) end
end

local HB_EVERY = 1800
ArrowArc.hb = { fires = 0, armed = false }
ArrowArc.beats = 0

local armTimer
local curGen, curTickFn = 0, nil

local function beat()
    local m = ArrowArc.hb
    ArrowArc.beats = ArrowArc.beats + 1
    m.fires = m.fires + 1
    if m.fires == 1 or m.fires % HB_EVERY == 0 then
        log(fmt("heartbeat fires=%d  tick=%d  sway=%s", m.fires, ArrowArc.tickCount,
                ArrowArc.swayApplied and "zero" or "off"))
    end
end

armTimer = function()
    local ok = pcall(Script.SetTimer, ArrowArc.interval, curTickFn)
    ArrowArc.hb.armed = ok
end

function ArrowArc.Tick(g)
    if not ArrowArc.running then return end
    if g ~= nil and g ~= curGen then return end
    if g ~= nil then armTimer() end
    beat()
    ArrowArc.Draw()
end

function ArrowArc:OnUIEvent(actionName, eventName, argTable)
    if actionName ~= "System" then return end
    if eventName == "OnGameplayStarted" or eventName == "OnLoadingComplete" then
        ArrowArc.paused = false
        ArrowArc.playerId = (player and player.id) or nil
        resetSwayState()
        if pollLiveCfg then pollLiveCfg(true) end
        syncSway(true)
        if registerStudioUI then registerStudioUI() end
        if hideAllStudioUI then hideAllStudioUI() end
        if ensureMenuBinds then ensureMenuBinds() end
        log("world ready (" .. eventName .. ") -> re-arming. player.id = "
            .. tostring(ArrowArc.playerId) .. "  swayApplied = " .. tostring(ArrowArc.swayApplied))
        ArrowArc.Start()
    elseif eventName == "OnGamePause" then
        ArrowArc.paused = true
        ArrowArc.drawing = false
        ArrowArc.hitDist, ArrowArc.hitTarget, ArrowArc.raysUsed = nil, false, 0
        if registerStudioUI then registerStudioUI() end
        if showPauseBtn then showPauseBtn() end
    elseif eventName == "OnGameResume" then
        ArrowArc.paused = false
        if hideAllStudioUI then hideAllStudioUI() end
    elseif eventName == "OnGameplayEnded" or eventName == "OnUnloadStart" then
        ArrowArc.paused = false
        if hideAllStudioUI then hideAllStudioUI() end
        releaseLock()
        resetSwayState()
        W.lastErr = "not run"
        ArrowArc.drawing = false
        ArrowArc.hitDist, ArrowArc.hitTarget, ArrowArc.raysUsed = nil, false, 0
        resetAimGate()
    end
end

local function registerListener()
    if not UIAction or not UIAction.RegisterEventSystemListener then
        log("** UIAction.RegisterEventSystemListener missing **")
        return false
    end
    local ok, err = pcall(UIAction.RegisterEventSystemListener, ArrowArc, "", "", "OnUIEvent")
    if not ok then log("event listener registration failed: " .. tostring(err)) end
    return ok
end

function ArrowArc.Start()
    ArrowArc.running = true
    ArrowArc.stat = {}
    curGen = curGen + 1
    local g = curGen
    curTickFn = function() ArrowArc.Tick(g) end
    armTimer()
end

function ArrowArc.Stop()
    ArrowArc.running = false
    if ArrowArc.removeSwayBuff then ArrowArc.removeSwayBuff() end
    log("stopped after " .. ArrowArc.tickCount .. " ticks")
end

function ArrowArc.Toggle()
    ArrowArc.enabled = not ArrowArc.enabled
    syncSway(true)
    log("master switch " .. (ArrowArc.enabled and "on" or "off"))
    log(ArrowArc.cfgSummary())
end

log("========== arrow_arc v" .. ArrowArc.version .. " loaded ==========")

registerListener()
ArrowArc.Start()
