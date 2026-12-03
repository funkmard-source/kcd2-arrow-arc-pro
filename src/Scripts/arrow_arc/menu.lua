-- 游戏内无畏契约式准星调教面板（按 F8 开启/关闭，实时屏幕中央预览，零前置 Mod）
-- 热键：F8 开关面板 | F6/F7 上下选项目 | F9/F10 减小/增大 | F11 导出配置到 kcd.log
-- 注意：CryEngine System.DrawText 仅支持纯 ASCII，因此面板文本使用简洁英文标签。

local cam = ArrowArc.cam
local log = ArrowArc.log
local syncSway = ArrowArc.syncSway
local drawImpactMark = ArrowArc.drawImpactMark
local fmt, floor = string.format, math.floor

ArrowArc.menuOpen = false

local selIdx = 1
local saveBannerUntil = 0
local bindsApplied = false

-- 8 种无畏契约经典高对比颜色
local COLORS = {
    { name = "BrightYellow", hex = "#FFF014", rgb = { 1.0000, 0.9412, 0.0784 } },
    { name = "Cyan",         hex = "#00FFFF", rgb = { 0.0000, 1.0000, 1.0000 } },
    { name = "NeonGreen",    hex = "#00FF55", rgb = { 0.0000, 1.0000, 0.3333 } },
    { name = "White",        hex = "#FFFFFF", rgb = { 1.0000, 1.0000, 1.0000 } },
    { name = "BrightRed",    hex = "#FF3829", rgb = { 1.0000, 0.2196, 0.1608 } },
    { name = "HotPink",      hex = "#FF4FD8", rgb = { 1.0000, 0.3098, 0.8471 } },
    { name = "VividOrange",  hex = "#FF9900", rgb = { 1.0000, 0.6000, 0.0000 } },
    { name = "Lime",         hex = "#A8FF00", rgb = { 0.6588, 1.0000, 0.0000 } },
}

-- 5 套一键预设
local PRESETS = {
    {
        name = "YellowCross-9px",
        color = 1,
        xh = { outlineShow=false, outlineAlpha=0.70, dotShow=false, dotSize=2.0, dotAlpha=1.00,
               innerShow=true, innerLength=4.5, innerThickness=2, innerOffset=0.0, innerAlpha=1.00,
               outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.55 },
    },
    {
        name = "TenZ-1-4-2-2",
        color = 2,
        xh = { outlineShow=false, outlineAlpha=0.65, dotShow=false, dotSize=2.0, dotAlpha=1.00,
               innerShow=true, innerLength=4.0, innerThickness=2, innerOffset=2.0, innerAlpha=1.00,
               outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 },
    },
    {
        name = "SniperDot",
        color = 1,
        xh = { outlineShow=true, outlineAlpha=0.85, dotShow=true, dotSize=3.0, dotAlpha=1.00,
               innerShow=false, innerLength=3.0, innerThickness=1, innerOffset=2.0, innerAlpha=1.00,
               outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 },
    },
    {
        name = "TacticalDual",
        color = 1,
        xh = { outlineShow=true, outlineAlpha=0.60, dotShow=false, dotSize=2.0, dotAlpha=1.00,
               innerShow=true, innerLength=4.0, innerThickness=2, innerOffset=1.5, innerAlpha=1.00,
               outerShow=true, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.55 },
    },
    {
        name = "GreenOutline",
        color = 3,
        xh = { outlineShow=true, outlineAlpha=0.85, dotShow=false, dotSize=2.0, dotAlpha=1.00,
               innerShow=true, innerLength=5.0, innerThickness=2, innerOffset=0.0, innerAlpha=1.00,
               outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 },
    },
}

local curPreset = 1
local curColor  = 1

local function colorHex(c)
    return fmt("#%02X%02X%02X", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5))
end

local function findNearestColor(c)
    local bestI, bestD = 1, 99
    for i = 1, #COLORS do
        local r = COLORS[i].rgb
        local d = (c[1] - r[1])^2 + (c[2] - r[2])^2 + (c[3] - r[3])^2
        if d < bestD then bestD, bestI = d, i end
    end
    return bestI
end

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

local function barStr(val, lo, hi)
    local frac = (hi > lo) and ((val - lo) / (hi - lo)) or 0
    local filled = floor(frac * 10 + 0.5)
    if filled < 0 then filled = 0 elseif filled > 10 then filled = 10 end
    return "[" .. string.rep("=", filled) .. string.rep("-", 10 - filled) .. "]"
end

local function applyColorIdx(idx)
    curColor = ((idx - 1) % #COLORS) + 1
    local rgb = COLORS[curColor].rgb
    local mc = ArrowArc.cfg.markColor
    mc[1], mc[2], mc[3] = rgb[1], rgb[2], rgb[3]
end

local function applyPresetIdx(idx)
    curPreset = ((idx - 1) % #PRESETS) + 1
    local p = PRESETS[curPreset]
    applyColorIdx(p.color)
    local dst = ArrowArc.cfg.crosshair
    for k, v in pairs(p.xh) do dst[k] = v end
end

local ITEMS = {
    {
        label = "Preset",
        get = function() return PRESETS[curPreset].name end,
        step = function(d) applyPresetIdx(curPreset + d) end,
    },
    {
        label = "Color",
        get = function() return COLORS[curColor].name .. " (" .. colorHex(ArrowArc.cfg.markColor) .. ")" end,
        step = function(d) applyColorIdx(curColor + d) end,
    },
    {
        label = "Inner Show",
        get = function() return ArrowArc.cfg.crosshair.innerShow and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.crosshair.innerShow = not ArrowArc.cfg.crosshair.innerShow end,
    },
    {
        label = "Inner Length",
        get = function()
            local v = ArrowArc.cfg.crosshair.innerLength
            return fmt("%-4.1fpx %s", v, barStr(v, 1.0, 16.0))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.innerLength = clamp(floor((x.innerLength + d * 0.5) * 2 + 0.5) * 0.5, 1.0, 16.0)
        end,
    },
    {
        label = "Inner Thick",
        get = function()
            local v = ArrowArc.cfg.crosshair.innerThickness
            return fmt("%dpx    %s", v, barStr(v, 1, 5))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.innerThickness = clamp(x.innerThickness + d, 1, 5)
        end,
    },
    {
        label = "Inner Offset",
        get = function()
            local v = ArrowArc.cfg.crosshair.innerOffset
            return fmt("%-4.1fpx %s%s", v, barStr(v, 0.0, 12.0), v == 0 and " (+)" or "")
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.innerOffset = clamp(floor((x.innerOffset + d * 0.5) * 2 + 0.5) * 0.5, 0.0, 12.0)
        end,
    },
    {
        label = "Inner Alpha",
        get = function()
            local v = ArrowArc.cfg.crosshair.innerAlpha
            return fmt("%.2f   %s", v, barStr(v, 0.2, 1.0))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.innerAlpha = clamp(floor((x.innerAlpha + d * 0.1) * 10 + 0.5) * 0.1, 0.2, 1.0)
        end,
    },
    {
        label = "Center Dot",
        get = function() return ArrowArc.cfg.crosshair.dotShow and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.crosshair.dotShow = not ArrowArc.cfg.crosshair.dotShow end,
    },
    {
        label = "Dot Size",
        get = function()
            local v = ArrowArc.cfg.crosshair.dotSize
            return fmt("%-4.1fpx %s", v, barStr(v, 1.0, 5.0))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.dotSize = clamp(floor((x.dotSize + d * 0.5) * 2 + 0.5) * 0.5, 1.0, 5.0)
        end,
    },
    {
        label = "Outline",
        get = function() return ArrowArc.cfg.crosshair.outlineShow and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.crosshair.outlineShow = not ArrowArc.cfg.crosshair.outlineShow end,
    },
    {
        label = "Outer Show",
        get = function() return ArrowArc.cfg.crosshair.outerShow and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.crosshair.outerShow = not ArrowArc.cfg.crosshair.outerShow end,
    },
    {
        label = "Outer Length",
        get = function()
            local v = ArrowArc.cfg.crosshair.outerLength
            return fmt("%-4.1fpx %s", v, barStr(v, 1.0, 14.0))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.outerLength = clamp(floor((x.outerLength + d * 0.5) * 2 + 0.5) * 0.5, 1.0, 14.0)
        end,
    },
    {
        label = "Outer Offset",
        get = function()
            local v = ArrowArc.cfg.crosshair.outerOffset
            return fmt("%-4.1fpx %s", v, barStr(v, 2.0, 20.0))
        end,
        step = function(d)
            local x = ArrowArc.cfg.crosshair
            x.outerOffset = clamp(x.outerOffset + d * 1.0, 2.0, 20.0)
        end,
    },
    {
        label = "Trajectory",
        get = function()
            if not ArrowArc.cfg.trajectory then return "OFF" end
            return ArrowArc.cfg.lineStyle == "solid" and "SOLID" or "DASHED"
        end,
        step = function(d)
            local c = ArrowArc.cfg
            if not c.trajectory then
                c.trajectory = true; c.lineStyle = (d > 0) and "solid" or "dashed"
            elseif c.lineStyle == "solid" then
                if d > 0 then c.lineStyle = "dashed" else c.trajectory = false end
            else
                if d > 0 then c.trajectory = false else c.lineStyle = "solid" end
            end
        end,
    },
    {
        label = "Target Red",
        get = function() return ArrowArc.cfg.targetHighlight and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.targetHighlight = not ArrowArc.cfg.targetHighlight end,
    },
    {
        label = "Dist Label",
        get = function() return ArrowArc.cfg.distanceLabel and "ON" or "OFF" end,
        step = function() ArrowArc.cfg.distanceLabel = not ArrowArc.cfg.distanceLabel end,
    },
    {
        label = "Zero Sway",
        get = function() return ArrowArc.cfg.noSway and "ON (Steady)" or "OFF (Vanilla)" end,
        step = function()
            ArrowArc.cfg.noSway = not ArrowArc.cfg.noSway
            if syncSway then syncSway(true) end
        end,
    },
}

-- 导出机器可读 JSON 行到 kcd.log，方便「保存游戏内准星.bat」一键持久化进 pak
function ArrowArc.SaveToLog()
    local c = ArrowArc.cfg
    local x = c.crosshair
    local function b(v) return v and "true" or "false" end
    local payload = fmt(
        '{"trajectory":%s,"impactMark":%s,"distanceLabel":%s,"noSway":%s,'
        .. '"targetHighlight":%s,"previewWhileDrawing":%s,"boldLines":%s,'
        .. '"lineStyle":"%s","markScale":%.2f,'
        .. '"lineColorHex":"%s","markColorHex":"%s","targetColorHex":"%s",'
        .. '"crosshair":{"outlineShow":%s,"outlineAlpha":%.2f,'
        .. '"dotShow":%s,"dotSize":%.2f,"dotAlpha":%.2f,'
        .. '"innerShow":%s,"innerLength":%.2f,"innerThickness":%d,"innerOffset":%.2f,"innerAlpha":%.2f,'
        .. '"outerShow":%s,"outerLength":%.2f,"outerThickness":%d,"outerOffset":%.2f,"outerAlpha":%.2f}}',
        b(c.trajectory), b(c.impactMark), b(c.distanceLabel), b(c.noSway),
        b(c.targetHighlight), b(c.previewWhileDrawing), b(c.boldLines),
        c.lineStyle, c.markScale or 1.0,
        colorHex(c.lineColor), colorHex(c.markColor), colorHex(c.targetColor),
        b(x.outlineShow), x.outlineAlpha,
        b(x.dotShow), x.dotSize, x.dotAlpha,
        b(x.innerShow), x.innerLength, x.innerThickness, x.innerOffset, x.innerAlpha,
        b(x.outerShow), x.outerLength, x.outerThickness, x.outerOffset, x.outerAlpha
    )
    log("SAVE_CONFIG " .. payload)
    saveBannerUntil = ArrowArc.tNow + 4.0
end

function ArrowArc.ToggleMenu()
    ArrowArc.menuOpen = not ArrowArc.menuOpen
    if ArrowArc.menuOpen then
        curColor = findNearestColor(ArrowArc.cfg.markColor)
    end
    log("in-game crosshair menu " .. (ArrowArc.menuOpen and "OPEN" or "CLOSED"))
end

function ArrowArc.MenuPrev()
    if not ArrowArc.menuOpen then return end
    selIdx = selIdx - 1
    if selIdx < 1 then selIdx = #ITEMS end
end

function ArrowArc.MenuNext()
    if not ArrowArc.menuOpen then return end
    selIdx = selIdx + 1
    if selIdx > #ITEMS then selIdx = 1 end
end

function ArrowArc.MenuDec()
    if not ArrowArc.menuOpen then return end
    ITEMS[selIdx].step(-1)
end

function ArrowArc.MenuInc()
    if not ArrowArc.menuOpen then return end
    ITEMS[selIdx].step(1)
end

-- Reserved hook (in-game editing is now handled primarily via the native ESC Scaleform UI)
local function ensureMenuBinds()
    bindsApplied = true
end
ArrowArc.ensureMenuBinds = ensureMenuBinds

-- 绘制左侧简洁菜单 + 屏幕正中实时准星预览（无需拉弓也能直接对着真实游戏场景调）
local function drawMenu()
    if not ArrowArc.menuOpen then return end
    local dt = System.DrawText
    if dt then
        local x, y = 36, 48
        local step = 22
        dt(x, y, "=== ARROW ARC CROSSHAIR STUDIO (v" .. ArrowArc.version .. ") ===", 1.55)
        y = y + 26
        dt(x, y, "[F8] Close  [F6/F7] Select  [F9/F10] Adjust  [F11] Save", 1.25)
        y = y + 26
        for i = 1, #ITEMS do
            local it = ITEMS[i]
            local mark = (i == selIdx) and ">> " or "   "
            local line = fmt("%s%-13s : %s", mark, it.label, it.get())
            dt(x, y, line, (i == selIdx) and 1.45 or 1.32)
            y = y + step
        end
        if ArrowArc.tNow < saveBannerUntil then
            y = y + 10
            dt(x, y, "SAVED TO kcd.log! Run 'Save Crosshair.bat' after exit.", 1.40)
        end
    end

    -- 当没有正在拉弓瞄准时，在视野正前方 15m 实时渲染准星预览（拉弓时直接看真实落点）
    if not ArrowArc.drawing and cam.valid and drawImpactMark then
        local dist = 15.0
        local px = cam.pos.x + cam.fwd.x * dist
        local py = cam.pos.y + cam.fwd.y * dist
        local pz = cam.pos.z + cam.fwd.z * dist
        local mc = ArrowArc.cfg.markColor
        drawImpactMark(px, py, pz, dist, false, false,
                       ArrowArc.cfg.distanceLabel, ArrowArc.cfg.markScale or 1.0,
                       mc[1], mc[2], mc[3])
    end
end
ArrowArc.drawMenu = drawMenu
