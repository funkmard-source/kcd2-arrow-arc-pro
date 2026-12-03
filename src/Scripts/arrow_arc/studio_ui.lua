-- 原生 Scaleform 鼠标交互准星设置面板桥接模块（零前置、100% 独占全屏可用！）
-- 按 ESC 暂停游戏 -> 左上角自动出现原版中世纪花边按钮「准星设置」-> 点击在左侧展开无畏契约式面板
-- 全程鼠标点击调节、面板顶部 2x 实时准星预览、实时生效、不依赖 KCSE/MCM/无边框/外部程序

local cam            = ArrowArc.cam
local log            = ArrowArc.log
local syncSway       = ArrowArc.syncSway
local drawImpactMark = ArrowArc.drawImpactMark
local fmt, floor     = string.format, math.floor

ArrowArc.studioOpen = false
local listenersBound = false
local previewBgFrame = 1

-- Matches ArrowArcStudio.gfx preview box center on 1920x1080 fullscreen stage:
-- OX=48, OY=42, W=504 -> PX=64, PY=96, PW=472, PH=132 -> CX=300, CY=162
local PV_CX = 300.0
local PV_CY = 162.0
local PV_ZOOM = 2.0

local UI_LANG = "zh" -- Patched automatically to "en" by build_release.py for the English edition

local L_ZH = {
    cross_zero   = "0.0 px (实交)",
    status_idle  = "修改立即生效 · 上方同步预览",
    status_open  = "点击按钮立即生效 · 上方实时预览",
    status_saved = "已写入 kcd.log！退游戏点保存脚本固化",
    preset_msg   = "已切换预设 #",
    color_msg    = "准星颜色已切换为 ",
}
local L_EN = {
    cross_zero   = "0.0 px (+)",
    status_idle  = "Changes apply live - preview above",
    status_open  = "Click controls to tune - live preview",
    status_saved = "Saved to kcd.log! Run Save .bat after exit",
    preset_msg   = "Switched to Preset #",
    color_msg    = "Crosshair color set to ",
}
local T = (UI_LANG == "en") and L_EN or L_ZH

local COLORS = {
    { hex = "#FFF014", rgb = { 1.0000, 0.9412, 0.0784 } },
    { hex = "#00FFFF", rgb = { 0.0000, 1.0000, 1.0000 } },
    { hex = "#00FF55", rgb = { 0.0000, 1.0000, 0.3333 } },
    { hex = "#FFFFFF", rgb = { 1.0000, 1.0000, 1.0000 } },
    { hex = "#FF3829", rgb = { 1.0000, 0.2196, 0.1608 } },
    { hex = "#FF4FD8", rgb = { 1.0000, 0.3098, 0.8471 } },
    { hex = "#FF9900", rgb = { 1.0000, 0.6000, 0.0000 } },
    { hex = "#A8FF00", rgb = { 0.6588, 1.0000, 0.0000 } },
}

local PRESETS = {
    { color = 1, xh = { outlineShow=false, outlineAlpha=0.70, dotShow=false, dotSize=2.0, dotAlpha=1.00,
                        innerShow=true, innerLength=4.5, innerThickness=2, innerOffset=0.0, innerAlpha=1.00,
                        outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.55 } },
    { color = 2, xh = { outlineShow=false, outlineAlpha=0.65, dotShow=false, dotSize=2.0, dotAlpha=1.00,
                        innerShow=true, innerLength=4.0, innerThickness=2, innerOffset=2.0, innerAlpha=1.00,
                        outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 } },
    { color = 1, xh = { outlineShow=true,  outlineAlpha=0.85, dotShow=true,  dotSize=3.0, dotAlpha=1.00,
                        innerShow=false, innerLength=3.0, innerThickness=1, innerOffset=2.0, innerAlpha=1.00,
                        outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 } },
    { color = 1, xh = { outlineShow=true,  outlineAlpha=0.60, dotShow=false, dotSize=2.0, dotAlpha=1.00,
                        innerShow=true, innerLength=4.0, innerThickness=2, innerOffset=1.5, innerAlpha=1.00,
                        outerShow=true, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.55 } },
    { color = 3, xh = { outlineShow=true,  outlineAlpha=0.85, dotShow=false, dotSize=2.0, dotAlpha=1.00,
                        innerShow=true, innerLength=5.0, innerThickness=2, innerOffset=0.0, innerAlpha=1.00,
                        outerShow=false, outerLength=3.0, outerThickness=1, outerOffset=8.0, outerAlpha=0.50 } },
}

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

local function hexOf(c)
    return fmt("#%02X%02X%02X", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5))
end

local function nearestColorIdx(rgb)
    local bestI, bestD = 1, 999
    for i = 1, #COLORS do
        local cr = COLORS[i].rgb
        local dr = rgb[1] - cr[1]
        local dg = rgb[2] - cr[2]
        local db = rgb[3] - cr[3]
        local d = dr * dr + dg * dg + db * db
        if d < bestD then bestD, bestI = d, i end
    end
    return bestI
end

local function setVar(name, val)
    if UIAction and UIAction.SetVariable then
        pcall(UIAction.SetVariable, "ArrowArcStudio", 0, name, tostring(val))
    end
end

local function setPreviewBar(mcFg, mcOl, vis, cx, cy, wPx, hPx, colorIdx, alpha01, olShow, olAlpha01)
    if not UIAction then return end
    if UIAction.SetVisible then
        pcall(UIAction.SetVisible, "ArrowArcStudio", 0, mcFg, vis)
        pcall(UIAction.SetVisible, "ArrowArcStudio", 0, mcOl, vis and olShow)
    end
    if not vis then return end

    if UIAction.GotoAndStop then
        pcall(UIAction.GotoAndStop, "ArrowArcStudio", 0, mcFg, colorIdx)
    end
    if UIAction.SetPos then
        pcall(UIAction.SetPos, "ArrowArcStudio", 0, mcFg, { x = cx, y = cy, z = 0 })
    end
    if UIAction.SetScale then
        pcall(UIAction.SetScale, "ArrowArcStudio", 0, mcFg, { x = wPx * 10.0, y = hPx * 10.0, z = 100.0 })
    end
    if UIAction.SetAlpha then
        pcall(UIAction.SetAlpha, "ArrowArcStudio", 0, mcFg, clamp(alpha01, 0.0, 1.0) * 100.0)
    end

    if olShow then
        local pad = 2.0 * PV_ZOOM
        if UIAction.SetPos then
            pcall(UIAction.SetPos, "ArrowArcStudio", 0, mcOl, { x = cx, y = cy, z = 0 })
        end
        if UIAction.SetScale then
            pcall(UIAction.SetScale, "ArrowArcStudio", 0, mcOl, { x = (wPx + pad) * 10.0, y = (hPx + pad) * 10.0, z = 100.0 })
        end
        if UIAction.SetAlpha then
            pcall(UIAction.SetAlpha, "ArrowArcStudio", 0, mcOl, clamp(olAlpha01, 0.0, 1.0) * 100.0)
        end
    end
end

local function updatePreview()
    if not (ArrowArc.studioOpen and UIAction) then return end
    local c = ArrowArc.cfg
    local x = c.crosshair
    local colIdx = nearestColorIdx(c.markColor)
    local olShow = x.outlineShow and true or false
    local olAlp = x.outlineAlpha or 0.70

    if UIAction.GotoAndStop then
        pcall(UIAction.GotoAndStop, "ArrowArcStudio", 0, "PvBg", previewBgFrame)
    end

    -- Inner 4 bars
    local inVis = x.innerShow and true or false
    local inLen = (x.innerLength or 4.5) * PV_ZOOM
    local inThk = (x.innerThickness or 2) * PV_ZOOM
    local inOff = (x.innerOffset or 0.0) * PV_ZOOM
    local inAlp = x.innerAlpha or 1.0
    local inMid = inOff + inLen * 0.5
    setPreviewBar("Pv_in_t", "PvOl_in_t", inVis, PV_CX, PV_CY - inMid, inThk, inLen, colIdx, inAlp, olShow, olAlp)
    setPreviewBar("Pv_in_b", "PvOl_in_b", inVis, PV_CX, PV_CY + inMid, inThk, inLen, colIdx, inAlp, olShow, olAlp)
    setPreviewBar("Pv_in_l", "PvOl_in_l", inVis, PV_CX - inMid, PV_CY, inLen, inThk, colIdx, inAlp, olShow, olAlp)
    setPreviewBar("Pv_in_r", "PvOl_in_r", inVis, PV_CX + inMid, PV_CY, inLen, inThk, colIdx, inAlp, olShow, olAlp)

    -- Center dot
    local dotVis = x.dotShow and true or false
    local dotSz = (x.dotSize or 2.0) * PV_ZOOM
    local dotAlp = x.dotAlpha or 1.0
    setPreviewBar("Pv_dot", "PvOl_dot", dotVis, PV_CX, PV_CY, dotSz, dotSz, colIdx, dotAlp, olShow, olAlp)

    -- Outer 4 bars
    local outVis = x.outerShow and true or false
    local outLen = (x.outerLength or 3.0) * PV_ZOOM
    local outThk = (x.outerThickness or 1) * PV_ZOOM
    local outOff = (x.outerOffset or 8.0) * PV_ZOOM
    local outAlp = x.outerAlpha or 0.55
    local outMid = outOff + outLen * 0.5
    setPreviewBar("Pv_out_t", "PvOl_out_t", outVis, PV_CX, PV_CY - outMid, outThk, outLen, colIdx, outAlp, olShow, olAlp)
    setPreviewBar("Pv_out_b", "PvOl_out_b", outVis, PV_CX, PV_CY + outMid, outThk, outLen, colIdx, outAlp, olShow, olAlp)
    setPreviewBar("Pv_out_l", "PvOl_out_l", outVis, PV_CX - outMid, PV_CY, outLen, outThk, colIdx, outAlp, olShow, olAlp)
    setPreviewBar("Pv_out_r", "PvOl_out_r", outVis, PV_CX + outMid, PV_CY, outLen, outThk, colIdx, outAlp, olShow, olAlp)
end

local function setBtnActive(btnId, active)
    if UIAction and UIAction.GotoAndStop then
        pcall(UIAction.GotoAndStop, "ArrowArcStudio", 0, "Btn_" .. btnId, active and 4 or 1)
    end
end

local function syncToggleHighlights()
    if not (ArrowArc.studioOpen and UIAction and UIAction.GotoAndStop) then return end
    local c = ArrowArc.cfg
    local x = c.crosshair

    -- Binary ON/OFF toggles: active side stays illuminated in full KCD2 gold filigree (frame 4),
    -- inactive side stays dimmed (frame 1)
    setBtnActive("in_show_0", not x.innerShow)
    setBtnActive("in_show_1", x.innerShow and true or false)
    setBtnActive("outline_0", not x.outlineShow)
    setBtnActive("outline_1", x.outlineShow and true or false)
    setBtnActive("dot_0",     not x.dotShow)
    setBtnActive("dot_1",     x.dotShow and true or false)
    setBtnActive("out_0",     not x.outerShow)
    setBtnActive("out_1",     x.outerShow and true or false)
    setBtnActive("tgt_0",     not c.targetHighlight)
    setBtnActive("tgt_1",     c.targetHighlight and true or false)
    setBtnActive("dist_0",    not c.distanceLabel)
    setBtnActive("dist_1",    c.distanceLabel and true or false)
    setBtnActive("sway_0",    not c.noSway)
    setBtnActive("sway_1",    c.noSway and true or false)

    -- Trajectory 3-way selector: 关 / 实线 / 虚线
    setBtnActive("traj_off",    not c.trajectory)
    setBtnActive("traj_solid",  c.trajectory and c.lineStyle == "solid")
    setBtnActive("traj_dashed", c.trajectory and c.lineStyle ~= "solid")

    -- Preview backdrop 3-way selector: 暗 / 亮 / 草
    setBtnActive("bg_1", previewBgFrame == 1)
    setBtnActive("bg_2", previewBgFrame == 2)
    setBtnActive("bg_3", previewBgFrame == 3)

    -- Active color swatch (golden octagonal frame)
    local colIdx = nearestColorIdx(c.markColor)
    for i = 1, #COLORS do
        setBtnActive("color_" .. i, i == colIdx)
    end
end

local function syncStudioVars(statusMsg)
    local c = ArrowArc.cfg
    local x = c.crosshair
    setVar("txt_color",   hexOf(c.markColor))
    setVar("txt_in_len",  fmt("%.1f px", x.innerLength))
    setVar("txt_in_thk",  fmt("%d px", x.innerThickness))
    setVar("txt_in_off",  x.innerOffset <= 0.05 and T.cross_zero or fmt("%.1f px", x.innerOffset))
    setVar("txt_in_alp",  fmt("%.2f", x.innerAlpha))
    setVar("txt_dot_sz",  fmt("%.1f px", x.dotSize))
    setVar("txt_out_len", fmt("%.1f px", x.outerLength))
    setVar("txt_out_off", fmt("%.1f px", x.outerOffset))
    if statusMsg then
        setVar("txt_status", statusMsg)
    else
        setVar("txt_status", T.status_idle)
    end
    updatePreview()
    syncToggleHighlights()
end

local function showPauseBtn()
    if not (UIAction and UIAction.ShowElement) then return end
    if ArrowArc.studioOpen then return end
    local ok, ret = pcall(UIAction.ShowElement, "ArrowArcBtn", 0)
    if not ok then
        log("showPauseBtn failed: " .. tostring(ret))
    end
end

local function hideAllStudioUI()
    ArrowArc.studioOpen = false
    if UIAction and UIAction.HideElement then
        pcall(UIAction.HideElement, "ArrowArcBtn", 0)
        pcall(UIAction.HideElement, "ArrowArcStudio", 0)
    end
end

local function openStudioPanel()
    if not (UIAction and UIAction.ShowElement) then return end
    pcall(UIAction.HideElement, "ArrowArcBtn", 0)
    local ok, ret = pcall(UIAction.ShowElement, "ArrowArcStudio", 0)
    if ok then
        ArrowArc.studioOpen = true
        syncStudioVars(T.status_open)
    else
        log("openStudioPanel failed: " .. tostring(ret))
    end
end

local function closeStudioPanel()
    ArrowArc.studioOpen = false
    if UIAction and UIAction.HideElement then
        pcall(UIAction.HideElement, "ArrowArcStudio", 0)
    end
    if ArrowArc.paused then
        showPauseBtn()
    end
end

local function extractBtnId(a1, a2, a3, a4)
    local function fromVal(v)
        if type(v) == "string" then return v end
        if type(v) == "table" then
            if type(v[1]) == "string" then return v[1] end
            if type(v[0]) == "string" then return v[0] end
            if type(v.Id) == "string" then return v.Id end
            for _, sv in pairs(v) do
                if type(sv) == "string" then return sv end
            end
        end
        return nil
    end
    return fromVal(a4) or fromVal(a3)
end

function ArrowArc:OnStudioBtn(a1, a2, a3, a4)
    local evtName
    if type(a2) == "number" then
        evtName = a3
    else
        evtName = a2
    end
    if evtName and evtName ~= "OnBtn" and evtName ~= "onBtn" then return end
    local id = extractBtnId(a1, a2, a3, a4)
    if type(id) ~= "string" then return end
    log("studio click: " .. id)

    local c = ArrowArc.cfg
    local x = c.crosshair
    local status = nil

    if id == "open_studio" then
        openStudioPanel()
        return
    elseif id == "close_studio" then
        closeStudioPanel()
        return
    elseif id == "save_cfg" then
        if ArrowArc.SaveToLog then ArrowArc.SaveToLog() end
        syncStudioVars(T.status_saved)
        return
    elseif id == "bg_1" then
        previewBgFrame = 1; updatePreview(); syncToggleHighlights(); return
    elseif id == "bg_2" then
        previewBgFrame = 2; updatePreview(); syncToggleHighlights(); return
    elseif id == "bg_3" then
        previewBgFrame = 3; updatePreview(); syncToggleHighlights(); return
    end

    -- Presets
    local pi = tonumber(string.match(id, "^preset_(%d+)$") or "")
    if pi and PRESETS[pi] then
        local p = PRESETS[pi]
        local rgb = COLORS[p.color].rgb
        c.markColor[1], c.markColor[2], c.markColor[3] = rgb[1], rgb[2], rgb[3]
        for k, v in pairs(p.xh) do x[k] = v end
        status = T.preset_msg .. pi
    end

    -- Color swatches
    local ci = tonumber(string.match(id, "^color_(%d+)$") or "")
    if ci and COLORS[ci] then
        local rgb = COLORS[ci].rgb
        c.markColor[1], c.markColor[2], c.markColor[3] = rgb[1], rgb[2], rgb[3]
        status = T.color_msg .. COLORS[ci].hex
    end

    -- Inner Lines
    if id == "in_show_0" then x.innerShow = false
    elseif id == "in_show_1" then x.innerShow = true
    elseif id == "in_len_m" then x.innerLength = clamp(floor((x.innerLength - 0.5) * 2 + 0.5) * 0.5, 1.0, 16.0)
    elseif id == "in_len_p" then x.innerLength = clamp(floor((x.innerLength + 0.5) * 2 + 0.5) * 0.5, 1.0, 16.0)
    elseif id == "in_thk_m" then x.innerThickness = clamp(x.innerThickness - 1, 1, 5)
    elseif id == "in_thk_p" then x.innerThickness = clamp(x.innerThickness + 1, 1, 5)
    elseif id == "in_off_m" then x.innerOffset = clamp(floor((x.innerOffset - 0.5) * 2 + 0.5) * 0.5, 0.0, 12.0)
    elseif id == "in_off_p" then x.innerOffset = clamp(floor((x.innerOffset + 0.5) * 2 + 0.5) * 0.5, 0.0, 12.0)
    elseif id == "in_alp_m" then x.innerAlpha = clamp(floor((x.innerAlpha - 0.1) * 10 + 0.5) * 0.1, 0.2, 1.0)
    elseif id == "in_alp_p" then x.innerAlpha = clamp(floor((x.innerAlpha + 0.1) * 10 + 0.5) * 0.1, 0.2, 1.0)
    -- Outline / Dot / Outer
    elseif id == "outline_0" then x.outlineShow = false
    elseif id == "outline_1" then x.outlineShow = true
    elseif id == "dot_0"     then x.dotShow = false
    elseif id == "dot_1"     then x.dotShow = true
    elseif id == "dot_sz_m"  then x.dotSize = clamp(floor((x.dotSize - 0.5) * 2 + 0.5) * 0.5, 1.0, 5.0)
    elseif id == "dot_sz_p"  then x.dotSize = clamp(floor((x.dotSize + 0.5) * 2 + 0.5) * 0.5, 1.0, 5.0)
    elseif id == "out_0"     then x.outerShow = false
    elseif id == "out_1"     then x.outerShow = true
    elseif id == "out_len_m" then x.outerLength = clamp(floor((x.outerLength - 0.5) * 2 + 0.5) * 0.5, 1.0, 10.0)
    elseif id == "out_len_p" then x.outerLength = clamp(floor((x.outerLength + 0.5) * 2 + 0.5) * 0.5, 1.0, 10.0)
    elseif id == "out_off_m" then x.outerOffset = clamp(x.outerOffset - 1.0, 2.0, 20.0)
    elseif id == "out_off_p" then x.outerOffset = clamp(x.outerOffset + 1.0, 2.0, 20.0)
    -- Ballistics & Sway
    elseif id == "traj_off"    then c.trajectory = false
    elseif id == "traj_solid"  then c.trajectory = true; c.lineStyle = "solid"
    elseif id == "traj_dashed" then c.trajectory = true; c.lineStyle = "dashed"
    elseif id == "tgt_0"       then c.targetHighlight = false
    elseif id == "tgt_1"       then c.targetHighlight = true
    elseif id == "dist_0"      then c.distanceLabel = false
    elseif id == "dist_1"      then c.distanceLabel = true
    elseif id == "sway_0"      then c.noSway = false; if syncSway then syncSway(true) end
    elseif id == "sway_1"      then c.noSway = true;  if syncSway then syncSway(true) end
    end

    syncStudioVars(status)
    if ArrowArc.SaveToLog then ArrowArc.SaveToLog() end
end

local function registerStudioUI()
    if listenersBound then return end
    if not (UIAction and UIAction.RegisterElementListener) then return end
    local ok1 = pcall(UIAction.RegisterElementListener, ArrowArc, "ArrowArcBtn",    -1, "", "OnStudioBtn")
    local ok2 = pcall(UIAction.RegisterElementListener, ArrowArc, "ArrowArcStudio", -1, "", "OnStudioBtn")
    if ok1 and ok2 then
        listenersBound = true
        log("native Scaleform studio UI listeners registered (wildcard OnBtn -> mouse panel)")
    end
end

-- 兼容保留：若非暂停状态下打开面板，仍在画面中央绘制 3D 实时预览
local function drawStudioPreview()
    if not ArrowArc.studioOpen then return end
    if not cam.valid and ArrowArc.updateCam then pcall(ArrowArc.updateCam) end
    if cam.valid and drawImpactMark then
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

ArrowArc.registerStudioUI  = registerStudioUI
ArrowArc.showPauseBtn      = showPauseBtn
ArrowArc.hideAllStudioUI   = hideAllStudioUI
ArrowArc.openStudioPanel   = openStudioPanel
ArrowArc.closeStudioPanel  = closeStudioPanel
ArrowArc.drawStudioPreview = drawStudioPreview
