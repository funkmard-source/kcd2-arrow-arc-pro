-- arrow_arc v2.3.0 地基：共享状态表、日志、guard、向量池、无畏契约准星配置校验

local sqrt, acos, floor = math.sqrt, math.acos, math.floor
local fmt = string.format

ArrowArc.interval = 1

ArrowArc.running   = false
ArrowArc.tickCount = 0
ArrowArc.tNow      = 0
ArrowArc.playerId  = nil
ArrowArc.showHud   = false
ArrowArc.paused    = false

local DEG = 180.0 / math.pi
ArrowArc.DEG = DEG

local function ascii(s)
    s = tostring(s)
    if string.find(s, "[\128-\255]") then s = string.gsub(s, "[\128-\255]", "?") end
    return s
end
ArrowArc.ascii = ascii

local function log(msg)
    if System and System.LogAlways then
        System.LogAlways("[arrow_arc] " .. tostring(msg))
    end
end
ArrowArc.log = log

-- 向量池：1..2 weapon.lua | 4..5 render.lua(轨迹) | 20..32 render.lua(准星)
local POOL = 64
local vpool = {}
for i = 1, POOL do vpool[i] = { x = 0, y = 0, z = 0 } end
local function SV(i, x, y, z)
    local v = vpool[i]
    v.x, v.y, v.z = x, y, z
    return v
end
ArrowArc.SV = SV

local cam = {
    pos = { x = 0, y = 0, z = 0 }, fwd = { x = 0, y = 0, z = 0 },
    right = { x = 0, y = 0, z = 0 }, up = { x = 0, y = 0, z = 0 },
    valid = false,
}
ArrowArc.cam = cam

local ERR_LOG_EVERY = 900
ArrowArc.stat = {}
local function guard(key, fn)
    local st = ArrowArc.stat[key]
    if not st then st = { fails = 0, everOk = false }; ArrowArc.stat[key] = st end
    local ok, err = pcall(fn)
    if ok then
        if st.fails > 0 then
            log(fmt("%s recovered (after %d consecutive failures)", key, st.fails))
            st.fails = 0
        end
        if not st.everOk then st.everOk = true end
    else
        st.fails = st.fails + 1
        st.lastErr = tostring(err)
        if st.fails == 1 or st.fails % ERR_LOG_EVERY == 0 then
            log(fmt("%s raised an error (failure #%d, will keep retrying): %s",
                    key, st.fails, st.lastErr))
        end
    end
end
ArrowArc.guard = guard

local function angleDeg(ax, ay, az, bx, by, bz)
    local la = sqrt(ax * ax + ay * ay + az * az)
    local lb = sqrt(bx * bx + by * by + bz * bz)
    if la < 1e-9 or lb < 1e-9 then return nil end
    local c = (ax * bx + ay * by + az * bz) / (la * lb)
    if c > 1 then c = 1 elseif c < -1 then c = -1 end
    return acos(c) * DEG
end
ArrowArc.angleDeg = angleDeg

local function tickClock()
    local dt = 0.016
    if System.GetFrameTime then
        local ok, v = pcall(System.GetFrameTime)
        if ok and type(v) == "number" and v > 0 and v < 1 then dt = v end
    end
    ArrowArc.tNow = ArrowArc.tNow + dt
end
ArrowArc.tickClock = tickClock

local DEFAULT_CFG = {
    enabled             = true,
    trajectory          = true,
    impactMark          = true,
    distanceLabel       = true,
    noSway              = true,
    targetHighlight     = true,
    previewWhileDrawing = true,
    boldLines           = true,
    lineStyle           = "solid",
    markScale           = 1.0,
    lineColor           = { 0.30, 0.88, 1.00 },
    markColor           = { 1.00, 0.94, 0.08 },
    targetColor         = { 1.00, 0.22, 0.16 },
}

local DEFAULT_XH = {
    outlineShow    = false,
    outlineAlpha   = 0.70,
    dotShow        = false,
    dotSize        = 2.0,
    dotAlpha       = 1.00,
    innerShow      = true,
    innerLength    = 4.5,
    innerThickness = 2,
    innerOffset    = 0.0,
    innerAlpha     = 1.00,
    outerShow      = false,
    outerLength    = 3.0,
    outerThickness = 1,
    outerOffset    = 8.0,
    outerAlpha     = 0.55,
}

local CFG_BOOLS = {
    "enabled", "trajectory", "impactMark", "distanceLabel",
    "noSway", "targetHighlight", "previewWhileDrawing", "boldLines",
}
local CFG_COLORS = { "lineColor", "markColor", "targetColor" }

if type(ArrowArc.cfg) ~= "table" then
    ArrowArc.cfg = {}
end

for i = 1, #CFG_BOOLS do
    local k = CFG_BOOLS[i]
    if ArrowArc.cfg[k] == nil then ArrowArc.cfg[k] = DEFAULT_CFG[k] end
end

if ArrowArc.cfg.lineStyle ~= "solid" and ArrowArc.cfg.lineStyle ~= "dashed" then
    ArrowArc.cfg.lineStyle = DEFAULT_CFG.lineStyle
end

local function clampNum(v, lo, hi, def)
    if type(v) ~= "number" or not (v >= lo) then return def end
    if v > hi then return hi end
    return v
end

ArrowArc.cfg.markScale = clampNum(ArrowArc.cfg.markScale, 0.4, 3.0, DEFAULT_CFG.markScale)

local function fixColor(key)
    local d = DEFAULT_CFG[key]
    local c = ArrowArc.cfg[key]
    if type(c) == "table" and type(c[1]) == "number"
       and type(c[2]) == "number" and type(c[3]) == "number" then
        for i = 1, 3 do
            if not (c[i] >= 0) then c[i] = 0.0
            elseif c[i] > 1 then c[i] = 1.0 end
        end
        return
    end
    ArrowArc.cfg[key] = { d[1], d[2], d[3] }
end
for i = 1, #CFG_COLORS do fixColor(CFG_COLORS[i]) end

-- 校验无畏契约式准星参数表
if type(ArrowArc.cfg.crosshair) ~= "table" then
    ArrowArc.cfg.crosshair = {}
end
local xh = ArrowArc.cfg.crosshair
local XH_BOOLS = { "outlineShow", "dotShow", "innerShow", "outerShow" }
for i = 1, #XH_BOOLS do
    local k = XH_BOOLS[i]
    if xh[k] == nil then xh[k] = DEFAULT_XH[k] else xh[k] = (xh[k] ~= false) end
end
xh.outlineAlpha   = clampNum(xh.outlineAlpha,   0.05, 1.0,  DEFAULT_XH.outlineAlpha)
xh.dotSize        = clampNum(xh.dotSize,        1.0,  6.0,  DEFAULT_XH.dotSize)
xh.dotAlpha       = clampNum(xh.dotAlpha,       0.05, 1.0,  DEFAULT_XH.dotAlpha)
xh.innerLength    = clampNum(xh.innerLength,    0.5,  20.0, DEFAULT_XH.innerLength)
xh.innerThickness = floor(clampNum(xh.innerThickness, 1, 5, DEFAULT_XH.innerThickness) + 0.5)
xh.innerOffset    = clampNum(xh.innerOffset,    0.0,  16.0, DEFAULT_XH.innerOffset)
xh.innerAlpha     = clampNum(xh.innerAlpha,     0.05, 1.0,  DEFAULT_XH.innerAlpha)
xh.outerLength    = clampNum(xh.outerLength,    0.5,  20.0, DEFAULT_XH.outerLength)
xh.outerThickness = floor(clampNum(xh.outerThickness, 1, 5, DEFAULT_XH.outerThickness) + 0.5)
xh.outerOffset    = clampNum(xh.outerOffset,    0.0,  28.0, DEFAULT_XH.outerOffset)
xh.outerAlpha     = clampNum(xh.outerAlpha,     0.05, 1.0,  DEFAULT_XH.outerAlpha)

if ArrowArc.cfg.masterFletcher ~= nil and type(ArrowArc.cfg.masterFletcher) ~= "boolean" then
    ArrowArc.cfg.masterFletcher = nil
end

ArrowArc.enabled = (ArrowArc.cfg.enabled ~= false)

local function hex(c)
    return fmt("#%02X%02X%02X", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5),
               floor(c[3] * 255 + 0.5))
end

local function cfgSummary()
    local c = ArrowArc.cfg
    local x = c.crosshair
    local dist = c.distanceLabel and (c.impactMark and "on" or "on(hidden)") or "off"
    return fmt("draw: line=%s(%s) mark=%s(in=%.1f/%d/%.1f dot=%s out=%s) dist=%s sway=%s tgt=%s col:%s/%s/%s",
               c.trajectory and "on" or "off", c.lineStyle,
               c.impactMark and "on" or "off",
               x.innerLength, x.innerThickness, x.innerOffset,
               x.dotShow and "on" or "off", x.outerShow and "on" or "off",
               dist, c.noSway and "off(steady)" or "vanilla",
               c.targetHighlight and "on" or "off",
               hex(c.lineColor), hex(c.markColor), hex(c.targetColor))
end
ArrowArc.cfgSummary = cfgSummary

log(cfgSummary())

local W = {
    entId = nil, entName = "-", wpnClass = nil,
    lockVia = nil,
    boneName = nil, posForm = nil, localForm = nil,
    scanTried = false, enumTried = false,
    pos = nil, fireDir = nil,
    ortho = nil, det = nil, devDeg = nil,
    isBow = true,
    lastErr = "not run",
}
ArrowArc.W = W
