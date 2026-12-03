-- 相机基向量与显示门控：什么时候算在瞄准、什么时候处于蓄力预览/满拉锁定

local cam = ArrowArc.cam
local W   = ArrowArc.W

local sqrt = math.sqrt
local fmt  = string.format

local AIM_DEV_MAX = 15.0        -- 度
ArrowArc.AIM_DEV_MAX = AIM_DEV_MAX

local AIM_CAM_DIST_MAX  = 5.0
local AIM_CAM_DIST_MAX2 = AIM_CAM_DIST_MAX * AIM_CAM_DIST_MAX

-- 优化响应用于更跟手：5 帧点亮（约 80ms，依然过滤跑动瞬时扫过），8 帧熄灭防边缘闪断
local AIM_ON_FRAMES     = 5
local AIM_OFF_FRAMES    = 8
local AIM_DELAY_BOW_MAX = 2.6
local AIM_DELAY_OTHER   = 0.10  -- 弩 / 火枪预装填

local function updateCam()
    local p = System.GetViewCameraPos()
    local f = System.GetViewCameraDir()
    cam.pos.x, cam.pos.y, cam.pos.z = p.x, p.y, p.z
    cam.fwd.x, cam.fwd.y, cam.fwd.z = f.x, f.y, f.z

    local fLen2 = f.x * f.x + f.y * f.y + f.z * f.z

    local rx, ry, rz = f.y, -f.x, 0
    local rl = sqrt(rx * rx + ry * ry + rz * rz)
    if rl < 1e-6 then rx, ry, rz, rl = 1, 0, 0, 1 end
    rx, ry, rz = rx / rl, ry / rl, rz / rl
    cam.right.x, cam.right.y, cam.right.z = rx, ry, rz

    local ux = ry * f.z - rz * f.y
    local uy = rz * f.x - rx * f.z
    local uz = rx * f.y - ry * f.x
    local ul = sqrt(ux * ux + uy * uy + uz * uz)
    if ul > 1e-9 then ux, uy, uz = ux / ul, uy / ul, uz / ul end
    cam.up.x, cam.up.y, cam.up.z = ux, uy, uz

    cam.valid = fLen2 > 1e-6
        and (p.x * p.x + p.y * p.y + p.z * p.z) > 1e-4
end
ArrowArc.updateCam = updateCam

local aimOn, aimOff, aimSince = 0, 0, nil
ArrowArc.aiming = false

-- 拉满检测：2 帧停稳即确认满拉，比原版快一倍且无闪烁
local DRAW_EPS            = 0.004
local DRAW_SETTLE         = 2
local DRAW_RELEASE        = 0.10
local DRAW_RELEASE_FRAMES = 3
local drawMinF, drawSettle, drawReady = nil, 0, false
local drawRelHold = 0
local drawSince   = nil
local drawRearmed = false

local function resetDrawTracker()
    drawMinF, drawSettle, drawReady, drawRearmed = nil, 0, false, false
    drawRelHold = 0
    drawSince = nil
end
ArrowArc.resetDrawTracker = resetDrawTracker

local function aimMetrics()
    if not (W.pos and cam.valid) then return nil, nil end
    local vx = W.pos.x - cam.pos.x
    local vy = W.pos.y - cam.pos.y
    local vz = W.pos.z - cam.pos.z
    local f = vx * cam.fwd.x + vy * cam.fwd.y + vz * cam.fwd.z
    local sq = vx * vx + vy * vy + vz * vz - f * f
    return f, (sq > 0) and sqrt(sq) or 0.0
end
ArrowArc.aimMetrics = aimMetrics

local G_OK, G_NO, G_SKIP, G_NA = "ok", "no", "-", "n/a"
local gate = { dev = G_SKIP, drawn = G_SKIP, dist = G_SKIP, d2 = -1 }
ArrowArc.gate = gate

local DRAWN_RETRY = 300
local drawnFailTick = nil

local function queryDrawn()
    return player.human:IsWeaponDrawn()
end

local function weaponDrawn()
    if drawnFailTick and (ArrowArc.tickCount - drawnFailTick) < DRAWN_RETRY then
        return true, G_NA
    end
    local ok, v = pcall(queryDrawn)
    if not ok or type(v) ~= "boolean" then
        drawnFailTick = ArrowArc.tickCount
        return true, G_NA
    end
    drawnFailTick = nil
    return v, v and G_OK or G_NO
end

local function gateSummary()
    local d2 = gate.d2
    return fmt("gate: dev=%s drawn=%s dist=%s  camdist=%s (max %.2f)",
               gate.dev, gate.drawn, gate.dist,
               (d2 >= 0) and fmt("%.2f", sqrt(d2)) or "n/a", AIM_CAM_DIST_MAX)
end
ArrowArc.gateSummary = gateSummary

-- 返回两个值：shouldShow (boolean), isCharging (boolean)
--   isCharging=true 表示弓正在拉弓蓄力中（用柔和预览线提示，拉满瞬间变全亮）
local function updateAimGate()
    local havePose = (W.pos ~= nil) and (W.fireDir ~= nil) and (W.devDeg ~= nil)
    local devOk = havePose and (W.devDeg < AIM_DEV_MAX)
    gate.dev = devOk and G_OK or G_NO

    local distOk = true
    if havePose then
        local dx = W.pos.x - cam.pos.x
        local dy = W.pos.y - cam.pos.y
        local dz = W.pos.z - cam.pos.z
        local d2 = dx * dx + dy * dy + dz * dz
        gate.d2 = d2
        distOk = d2 <= AIM_CAM_DIST_MAX2
        gate.dist = distOk and G_OK or G_NO
    else
        gate.d2, gate.dist = -1, G_SKIP
    end

    local drawnOk = true
    if devOk then
        drawnOk, gate.drawn = weaponDrawn()
    else
        gate.drawn = G_SKIP
    end

    local ok = devOk and distOk and drawnOk
    if ok then
        aimOn, aimOff = aimOn + 1, 0
        if not ArrowArc.aiming and aimOn >= AIM_ON_FRAMES then
            ArrowArc.aiming = true
            aimSince = ArrowArc.tNow
            resetDrawTracker()
        end
    else
        aimOff, aimOn = aimOff + 1, 0
        if ArrowArc.aiming and aimOff >= AIM_OFF_FRAMES then
            ArrowArc.aiming = false
            aimSince = nil
            resetDrawTracker()
        end
    end
    if not ArrowArc.aiming or not havePose then return false, false end

    -- 弩与手铳预装填，瞄准即满亮度显示
    if not W.isBow then
        local ready = (ArrowArc.tNow - (aimSince or ArrowArc.tNow)) >= AIM_DELAY_OTHER
        return ready, false
    end

    local f = (W.pos.x - cam.pos.x) * cam.fwd.x
            + (W.pos.y - cam.pos.y) * cam.fwd.y
            + (W.pos.z - cam.pos.z) * cam.fwd.z

    local isNewLow = (drawMinF == nil) or (f < drawMinF - DRAW_EPS)
    local pulling  = (drawMinF ~= nil) and (f < drawMinF - DRAW_EPS)

    if drawMinF and (f > drawMinF + DRAW_RELEASE) then
        drawRelHold = drawRelHold + 1
    else
        drawRelHold = 0
    end

    if drawRelHold >= DRAW_RELEASE_FRAMES then
        drawMinF, drawSettle, drawRearmed, drawRelHold = f, 0, true, 0
        drawSince = nil
    elseif (drawMinF == nil) or (f < drawMinF) then
        drawMinF = f
    end

    if drawReady and drawRearmed and isNewLow then
        drawReady = false
    end
    if drawSince == nil and pulling then drawSince = ArrowArc.tNow end

    if not drawReady then
        if isNewLow then
            drawSettle = 0
        else
            drawSettle = drawSettle + 1
            if drawSettle >= DRAW_SETTLE then drawReady, drawRearmed = true, false end
        end
        if not drawReady and drawSince
           and (ArrowArc.tNow - drawSince) >= AIM_DELAY_BOW_MAX then
            drawReady, drawRearmed = true, false
        end
    end

    if drawReady then
        return true, false
    end
    if ArrowArc.cfg.previewWhileDrawing then
        return true, true
    end
    return false, false
end
ArrowArc.updateAimGate = updateAimGate

local function resetAimGate()
    ArrowArc.aiming = false
    aimOn, aimOff, aimSince = 0, 0, nil
    drawnFailTick = nil
    gate.dev, gate.drawn, gate.dist, gate.d2 = G_SKIP, G_SKIP, G_SKIP, -1
    resetDrawTracker()
end
ArrowArc.resetAimGate = resetAimGate
