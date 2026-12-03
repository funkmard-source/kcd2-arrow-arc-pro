-- 控制台命令（需 -devmode）：保留原版全部 11 条命令 + 新增 aa_sway / aa_style / aa_target

local W   = ArrowArc.W
local cam = ArrowArc.cam
local log, ascii = ArrowArc.log, ArrowArc.ascii
local known = ArrowArc.known
local entOf        = ArrowArc.entOf
local ensureWpnDb  = ArrowArc.ensureWpnDb
local resetKnown   = ArrowArc.resetKnown
local aimMetrics   = ArrowArc.aimMetrics
local AIM_DEV_MAX  = ArrowArc.AIM_DEV_MAX
local gateSummary  = ArrowArc.gateSummary
local stepTuning   = ArrowArc.stepTuning
local syncSway     = ArrowArc.syncSway
local DEG = ArrowArc.DEG

local sqrt = math.sqrt
local fmt = string.format
local atan2 = math.atan2 or math.atan

function ArrowArc.Status()
    log(fmt("v%s running=%s tick=%d fires=%d armed=%s enabled=%s swayApplied=%s",
        ArrowArc.version, tostring(ArrowArc.running), ArrowArc.tickCount,
        ArrowArc.hb.fires, tostring(ArrowArc.hb.armed), tostring(ArrowArc.enabled),
        tostring(ArrowArc.swayApplied)))
    log(fmt("weapon=%s class=%s bone=%s err=%s", W.entName, tostring(W.wpnClass),
        tostring(W.boneName), tostring(W.lastErr)))
    log(fmt("lock=%s hand=%s bridge=%s", tostring(W.lockVia or "-"),
        tostring(ArrowArc.handState), ArrowArc.handProven and "proven" or "unproven"))
    log(fmt("DEV=%s ortho=%.2e det=%.4f aiming=%s drawing=%s hitTarget=%s",
        W.devDeg and fmt("%.2f", W.devDeg) or "n/a", W.ortho or -1, W.det or -1,
        tostring(ArrowArc.aiming), tostring(ArrowArc.drawing), tostring(ArrowArc.hitTarget)))
    log(gateSummary())
    log(fmt("powerdb=%s(%d)", ArrowArc.wpnDbSrc, ArrowArc.wpnDbN))
    log(ArrowArc.cfgSummary())
end

local SCAN_WHY = {
    ok        = "the directory listed .lua files (they are the ones above)",
    empty     = "Scripts/arrow_arc/user/ scanned clean -- no .lua in it",
    nontable  = "System.ScanDirectory returned non-table",
    ["error"] = "System.ScanDirectory raised an error",
    nofn      = "System.ScanDirectory does not exist",
}

function ArrowArc.Overlays()
    local ov, er = ArrowArc.overlays, ArrowArc.overlayErrs
    local n = (type(ov) == "table") and #ov or 0
    if n == 0 then
        log("config packs: none picked up from Scripts/arrow_arc/user/")
    else
        log(fmt("config packs: %d loaded, in this order", n))
        for i = 1, n do log("   " .. i .. ". " .. ascii(ov[i])) end
    end
    local st = ArrowArc.overlayScan
    log("scan: " .. ascii(st) .. " -- " .. (SCAN_WHY[st] or "loadOverlays never ran"))
    local m = (type(er) == "table") and #er or 0
    if m > 0 then
        log(fmt("** %d config pack(s) failed to load **", m))
        for i = 1, m do log("   " .. ascii(er[i])) end
    end
    log(ArrowArc.cfgSummary())
end

local function toggleCfg(key)
    local c = ArrowArc.cfg
    c[key] = not c[key]
    log(ArrowArc.cfgSummary())
end

function ArrowArc.ToggleLine()   toggleCfg("trajectory") end
function ArrowArc.ToggleMark()   toggleCfg("impactMark") end
function ArrowArc.ToggleDist()   toggleCfg("distanceLabel") end
function ArrowArc.ToggleTarget() toggleCfg("targetHighlight") end

function ArrowArc.ToggleStyle()
    local c = ArrowArc.cfg
    c.lineStyle = (c.lineStyle == "solid") and "dashed" or "solid"
    log(ArrowArc.cfgSummary())
end

function ArrowArc.ToggleSway()
    ArrowArc.cfg.noSway = not ArrowArc.cfg.noSway
    if syncSway then syncSway(true) end
    log(ArrowArc.cfgSummary())
end

local SIZE_STEPS = { 0.8, 1.0, 1.35, 1.75 }
function ArrowArc.CycleSize()
    local cur = ArrowArc.cfg.markScale or 1.0
    local nextVal = SIZE_STEPS[1]
    for i = 1, #SIZE_STEPS do
        if SIZE_STEPS[i] > cur + 0.05 then
            nextVal = SIZE_STEPS[i]
            break
        end
    end
    ArrowArc.cfg.markScale = nextVal
    log(ArrowArc.cfgSummary())
end

function ArrowArc.Report()
    log("================ v0 per weapon ================")
    local pwr, ratio, limb = ArrowArc.pwrToEnergy, ArrowArc.apsMul, ArrowArc.limbEffect
    log(ascii(ArrowArc.tuningSummary()))
    for w, r in pairs(known) do
        log(fmt("%s: v0=%.2f%s", w, r.K,
            r.theory and fmt("  P=%g L=%g  theory=%.2f  ratio=%.2f",
                             r.P or -1, r.L or -1, r.theory, ratio)
                     or "  (not in power table, fallback)"))
    end
    log("===============================================")
end

function ArrowArc.Diagnose()
    log("================ environment check v" .. ArrowArc.version .. " ================")
    local function isFn(path)
        local obj = _G
        for part in string.gmatch(path, "[^%.]+") do
            if type(obj) ~= "table" then return false end
            obj = obj[part]
            if obj == nil then return false end
        end
        return type(obj) == "function"
    end

    local need = { "System.DrawLine", "System.DrawLabel", "System.DrawText",
                   "System.GetViewCameraPos", "System.GetViewCameraDir",
                   "System.GetEntitiesInSphere", "Script.SetTimer" }
    local miss = {}
    for i = 1, #need do
        if not isFn(need[i]) then miss[#miss + 1] = need[i] end
    end
    log(#miss == 0 and "all required APIs present"
                   or ("** missing APIs: " .. table.concat(miss, ", ") .. " **"))
    stepTuning(true)
    log(ascii(ArrowArc.tuningSummary()))
    ArrowArc.wpnDb = nil
    ensureWpnDb()
    resetKnown()
    local bc = ArrowArc.wpnDb["bow_c"]
    log(fmt("item.xml read: source=%s entries=%d  bow_c=%s  swayApplied=%s",
        ArrowArc.wpnDbSrc, ArrowArc.wpnDbN,
        bc and fmt("P=%g L=%g", bc.P, bc.L) or "MISS",
        tostring(ArrowArc.swayApplied)))
    log("==========================================================")
end

ArrowArc.devWatch = false
local devWatchLast = 0
local function devWatchStep()
    if not ArrowArc.devWatch then return end
    if (ArrowArc.tickCount - devWatchLast) < 30 then return end
    devWatchLast = ArrowArc.tickCount
    local fwd, lateral = aimMetrics()
    local pitchGap = "n/a"
    if W.fireDir and cam.valid then
        local A = sqrt(W.fireDir.x ^ 2 + W.fireDir.y ^ 2)
        local Ac = sqrt(cam.fwd.x ^ 2 + cam.fwd.y ^ 2)
        if A > 1e-6 and Ac > 1e-6 then
            pitchGap = fmt("%+.2f", (atan2(cam.fwd.z, Ac) - atan2(W.fireDir.z, A)) * DEG)
        end
    end
    log(fmt("AIM: pitchGap=%s deg | dev=%-6s lateral=%-6s fwd=%-6s | %s bone=%s",
        pitchGap,
        W.devDeg and fmt("%.2f", W.devDeg) or "n/a",
        lateral and fmt("%.3f", lateral) or "n/a",
        fwd and fmt("%.3f", fwd) or "n/a",
        ArrowArc.drawing and "draw" or (ArrowArc.aiming and "aiming" or "off"),
        tostring(W.boneName)))
end
ArrowArc.devWatchStep = devWatchStep

function ArrowArc.DumpBones()
    local e = entOf(W.entId)
    if not e then log("no weapon entity locked yet") return end
    local f = e.GetBoneNameFromTable
    if not f then log("** GetBoneNameFromTable missing **") return end
    local names = {}
    for i = 0, 63 do
        local ok, nm = pcall(f, e, i)
        if not ok then ok, nm = pcall(f, e, 0, i) end
        if ok and type(nm) == "string" and #nm > 0 then names[#names + 1] = i .. ":" .. nm end
    end
    if #names == 0 then log("** bone enumeration failed **") return end
    log("bones: " .. #names .. " total")
    for i = 1, #names, 6 do
        log("   " .. table.concat(names, "  ", i, math.min(i + 5, #names)))
    end
end

local function cc(name, cmd, help)
    if not (System and System.AddCCommand) then return end
    pcall(System.AddCCommand, name, cmd, help)
end

cc("aa_toggle",   "ArrowArc.Toggle()",       "master switch for trajectory, impact mark, and zero sway")
cc("aa_line",     "ArrowArc.ToggleLine()",   "toggle the parabolic trajectory line")
cc("aa_mark",     "ArrowArc.ToggleMark()",   "toggle the 3D impact reticle")
cc("aa_dist",     "ArrowArc.ToggleDist()",   "toggle the distance readout")
cc("aa_sway",     "ArrowArc.ToggleSway()",   "toggle player-only zero aim sway")
cc("aa_style",    "ArrowArc.ToggleStyle()",  "switch trajectory style between solid and dashed")
cc("aa_target",   "ArrowArc.ToggleTarget()", "toggle live target / archery target highlight color")
cc("aa_size",     "ArrowArc.CycleSize()",    "cycle impact point reticle size (0.8 / 1.0 / 1.35 / 1.75)")
cc("aa_menu",     "ArrowArc.ToggleMenu()",   "open/close in-game Valorant crosshair editor (F8)")
cc("aa_prev",     "ArrowArc.MenuPrev()",     "in-game crosshair menu: previous item (F6)")
cc("aa_next",     "ArrowArc.MenuNext()",     "in-game crosshair menu: next item (F7)")
cc("aa_dec",      "ArrowArc.MenuDec()",      "in-game crosshair menu: decrease / prev option (F9)")
cc("aa_inc",      "ArrowArc.MenuInc()",      "in-game crosshair menu: increase / next option (F10)")
cc("aa_save",     "ArrowArc.SaveToLog()",    "dump current crosshair config to kcd.log")
cc("aa_studio",   "ArrowArc.openStudioPanel()", "open native Scaleform mouse crosshair panel")
cc("aa_hud",      "ArrowArc.showHud = not ArrowArc.showHud", "toggle diagnostic HUD")
cc("aa_status",   "ArrowArc.Status()",       "print current state")
cc("aa_overlays", "ArrowArc.Overlays()",     "print loaded config packs")
cc("aa_diag",     "ArrowArc.Diagnose()",     "environment and DB check")
cc("aa_report",   "ArrowArc.Report()",       "print v0 per weapon")
cc("aa_bones",    "ArrowArc.DumpBones()",    "enumerate weapon bone names")
cc("aa_devwatch", "ArrowArc.devWatch = not ArrowArc.devWatch", "log aim metrics every 30 ticks")
