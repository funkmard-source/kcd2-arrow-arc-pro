-- 实时热重载模块：每 0.5 秒检查一次散落文件 scripts/arrow_arc/live_cfg.txt
-- 鼠标在「无畏契约准星面板」里每点一下按钮或拖一下滑块，游戏内准星 0.5 秒内自动同步，无需重启！

local log = ArrowArc.log
local syncSway = ArrowArc.syncSway
local floor = math.floor

local POLL_TICKS = 30
local LIVE_PATHS = {
    "scripts/arrow_arc/live_cfg.txt",
    "data/scripts/arrow_arc/live_cfg.txt",
}

local lastPollTick = -POLL_TICKS
local lastRev = nil
local workingPath = nil

local function parseBool(v)
    return (v == "1" or v == "true")
end

local function clamp(v, lo, hi)
    if not v or not (v >= lo) then return lo end
    if v > hi then return hi end
    return v
end

local function parseHexInto(hexStr, dst)
    if type(hexStr) ~= "string" then return end
    local r, g, b = string.match(hexStr, "#?(%x%x)(%x%x)(%x%x)")
    if not r then return end
    dst[1] = tonumber(r, 16) / 255.0
    dst[2] = tonumber(g, 16) / 255.0
    dst[3] = tonumber(b, 16) / 255.0
end

local function applyText(txt)
    local rev = string.match(txt, "rev=([^\r\n]+)")
    if not rev or rev == lastRev then return false end
    lastRev = rev

    local c = ArrowArc.cfg
    local x = c.crosshair
    local prevSway = c.noSway

    for k, v in string.gmatch(txt, "([%w_]+)=([^\r\n]+)") do
        if k == "trajectory"          then c.trajectory = parseBool(v)
        elseif k == "impactMark"      then c.impactMark = parseBool(v)
        elseif k == "distanceLabel"   then c.distanceLabel = parseBool(v)
        elseif k == "noSway"          then c.noSway = parseBool(v)
        elseif k == "targetHighlight" then c.targetHighlight = parseBool(v)
        elseif k == "previewWhileDrawing" then c.previewWhileDrawing = parseBool(v)
        elseif k == "boldLines"       then c.boldLines = parseBool(v)
        elseif k == "lineStyle"       then if v == "solid" or v == "dashed" then c.lineStyle = v end
        elseif k == "markScale"       then c.markScale = clamp(tonumber(v), 0.4, 3.0)
        elseif k == "lineColorHex"    then parseHexInto(v, c.lineColor)
        elseif k == "markColorHex"    then parseHexInto(v, c.markColor)
        elseif k == "targetColorHex"  then parseHexInto(v, c.targetColor)
        elseif k == "outlineShow"     then x.outlineShow = parseBool(v)
        elseif k == "outlineAlpha"    then x.outlineAlpha = clamp(tonumber(v), 0.05, 1.0)
        elseif k == "dotShow"         then x.dotShow = parseBool(v)
        elseif k == "dotSize"         then x.dotSize = clamp(tonumber(v), 1.0, 6.0)
        elseif k == "dotAlpha"        then x.dotAlpha = clamp(tonumber(v), 0.05, 1.0)
        elseif k == "innerShow"       then x.innerShow = parseBool(v)
        elseif k == "innerLength"     then x.innerLength = clamp(tonumber(v), 0.5, 20.0)
        elseif k == "innerThickness"  then x.innerThickness = floor(clamp(tonumber(v), 1, 5) + 0.5)
        elseif k == "innerOffset"     then x.innerOffset = clamp(tonumber(v), 0.0, 16.0)
        elseif k == "innerAlpha"      then x.innerAlpha = clamp(tonumber(v), 0.05, 1.0)
        elseif k == "outerShow"       then x.outerShow = parseBool(v)
        elseif k == "outerLength"     then x.outerLength = clamp(tonumber(v), 0.5, 20.0)
        elseif k == "outerThickness"  then x.outerThickness = floor(clamp(tonumber(v), 1, 5) + 0.5)
        elseif k == "outerOffset"     then x.outerOffset = clamp(tonumber(v), 0.0, 28.0)
        elseif k == "outerAlpha"      then x.outerAlpha = clamp(tonumber(v), 0.05, 1.0)
        end
    end

    if c.noSway ~= prevSway and syncSway then
        syncSway(true)
    end
    log("live_cfg synced (rev=" .. rev .. ") -> " .. ArrowArc.cfgSummary())
    return true
end

local function pollLiveCfg(force)
    if not (System and System.LoadTextFile) then return end
    if not force and (ArrowArc.tickCount - lastPollTick) < POLL_TICKS then
        return
    end
    lastPollTick = ArrowArc.tickCount

    if workingPath then
        local ok, txt = pcall(System.LoadTextFile, workingPath)
        if ok and type(txt) == "string" and #txt > 0 then
            applyText(txt)
            return
        end
    end

    for i = 1, #LIVE_PATHS do
        local p = LIVE_PATHS[i]
        local ok, txt = pcall(System.LoadTextFile, p)
        if ok and type(txt) == "string" and #txt > 0 then
            workingPath = p
            applyText(txt)
            return
        end
    end
end
ArrowArc.pollLiveCfg = pollLiveCfg
