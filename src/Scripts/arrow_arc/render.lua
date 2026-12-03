-- 绘制：纯净丝滑预测抛物线 + 无畏契约式完全自定义落点准星 + 活体目标高亮 + 诊断 HUD
-- 全程零每帧内存分配（预分配平面数组 + 共享向量池 SV），2560x1440 精确 1:1 像素标定

local cam = ArrowArc.cam
local W   = ArrowArc.W
local SV  = ArrowArc.SV
local log, ascii = ArrowArc.log, ArrowArc.ascii
local known = ArrowArc.known
local AIM_DEV_MAX = ArrowArc.AIM_DEV_MAX
local gateSummary = ArrowArc.gateSummary

local sqrt, floor = math.sqrt, math.floor
local fmt = string.format

local G           = -9.0        -- KCD2 箭矢重力加速度
local SEG_M       = 2.0         -- 2m 步长，抛物线顺滑自然
local MAX_R       = 160.0       -- 最大预测射程（米）
local ARC_N       = floor(MAX_R / SEG_M)   -- 80 段
local NEAR_SKIP_M = 1.6         -- 近端留空，不遮挡箭羽与手部

-- 2560x1440 @ 75deg VFOV 精确像素→世界单位比例：1px ≈ d * 0.001066
local PX_TO_WORLD = 0.001066
local PX_MIN      = 0.0055      -- 极近距离防缩成看不见
local PX_MAX      = 0.075       -- 极远距离上限
local LABEL_SIZE  = 1.15

-- 预分配轨迹点平面缓冲区（零 GC 分配）
local ptX, ptY, ptZ, ptD = {}, {}, {}, {}
for i = 0, ARC_N do ptX[i], ptY[i], ptZ[i], ptD[i] = 0, 0, 0, 0 end

-- 复用的射线工作向量
local rayStart = { x = 0, y = 0, z = 0 }
local rayDir   = { x = 0, y = 0, z = 0 }
local arcHits  = { {}, {} }

local distLabel, distLabelKey, distLabelTgt = "", -1, false

-- 判断命中实体是否为活体目标（敌人 / NPC / 猎物）或箭靶
local function isTargetHit(hit)
    if not hit then return false end
    local ent = hit.entity
    if not ent then return false end
    if ent.soul ~= nil or ent.actor ~= nil then
        if type(ent.IsDead) == "function" then
            local ok, dead = pcall(ent.IsDead, ent)
            if ok and dead then return false end
        end
        return true
    end
    if type(ent.GetName) == "function" then
        local ok, nm = pcall(ent.GetName, ent)
        if ok and type(nm) == "string" then
            local low = string.lower(nm)
            if string.find(low, "target", 1, true)
               or string.find(low, "archery", 1, true) then
                return true
            end
        end
    end
    return false
end

-- 2K 视觉加粗轨迹线
local function drawLineBold(drawLine, x1, y1, z1, x2, y2, z2, r, g, b, a, bold)
    drawLine(SV(4, x1, y1, z1), SV(5, x2, y2, z2), r, g, b, a)
    if not bold then return end
    local mx = (x1 + x2) * 0.5 - cam.pos.x
    local my = (y1 + y2) * 0.5 - cam.pos.y
    local mz = (z1 + z2) * 0.5 - cam.pos.z
    local d = sqrt(mx * mx + my * my + mz * mz)
    local w = d * 0.00045
    if w < 0.0018 then w = 0.0018 elseif w > 0.045 then w = 0.045 end
    local ux, uy, uz = cam.up.x * w, cam.up.y * w, cam.up.z * w
    drawLine(SV(4, x1 + ux, y1 + uy, z1 + uz),
             SV(5, x2 + ux, y2 + uy, z2 + uz),
             r, g, b, a * 0.55)
end

-- 绘制指定像素厚度的单条线段（对称居中偏移，thk = 1..5 层）
local function drawThickSeg(drawLine, x1, y1, z1, x2, y2, z2, pxo, pyo, pzo, thk, pxUnit, r, g, b, a)
    if thk <= 1 then
        drawLine(SV(25, x1, y1, z1), SV(26, x2, y2, z2), r, g, b, a)
        return
    end
    local half = (thk - 1) * 0.5
    local step = pxUnit * 0.85
    for k = 0, thk - 1 do
        local off = (k - half) * step
        drawLine(SV(25, x1 + pxo * off, y1 + pyo * off, z1 + pzo * off),
                 SV(26, x2 + pxo * off, y2 + pyo * off, z2 + pzo * off),
                 r, g, b, a)
    end
end

-- 绘制一层无畏契约式十字线（支持 offset=0 实交 或 offset>0 四臂镂空）
local function drawCrossLayer(drawLine, cx, cy, cz, rx, ry, rz, ux, uy, uz,
                              lenPx, thkPx, offPx, pxUnit, r, g, b, a)
    local lenW = lenPx * pxUnit
    local offW = offPx * pxUnit
    if offPx <= 0.05 then
        -- 实心交叉十字（一条完整横线 + 一条完整竖线直接穿过精确落点）
        drawThickSeg(drawLine,
            cx - rx * lenW, cy - ry * lenW, cz - rz * lenW,
            cx + rx * lenW, cy + ry * lenW, cz + rz * lenW,
            ux, uy, uz, thkPx, pxUnit, r, g, b, a)
        drawThickSeg(drawLine,
            cx - ux * lenW, cy - uy * lenW, cz - uz * lenW,
            cx + ux * lenW, cy + uy * lenW, cz + uz * lenW,
            rx, ry, rz, thkPx, pxUnit, r, g, b, a)
    else
        local gIn  = offW
        local gOut = offW + lenW
        -- 右 / 左 / 上 / 下 四臂
        drawThickSeg(drawLine,
            cx + rx * gIn, cy + ry * gIn, cz + rz * gIn,
            cx + rx * gOut, cy + ry * gOut, cz + rz * gOut,
            ux, uy, uz, thkPx, pxUnit, r, g, b, a)
        drawThickSeg(drawLine,
            cx - rx * gIn, cy - ry * gIn, cz - rz * gIn,
            cx - rx * gOut, cy - ry * gOut, cz - rz * gOut,
            ux, uy, uz, thkPx, pxUnit, r, g, b, a)
        drawThickSeg(drawLine,
            cx + ux * gIn, cy + uy * gIn, cz + uz * gIn,
            cx + ux * gOut, cy + uy * gOut, cz + uz * gOut,
            rx, ry, rz, thkPx, pxUnit, r, g, b, a)
        drawThickSeg(drawLine,
            cx - ux * gIn, cy - uy * gIn, cz - uz * gIn,
            cx - ux * gOut, cy - uy * gOut, cz - uz * gOut,
            rx, ry, rz, thkPx, pxUnit, r, g, b, a)
    end
end

-- 绘制实心方形中心点（按 dotSize px 填充水平扫描线）
local function drawCenterDot(drawLine, cx, cy, cz, rx, ry, rz, ux, uy, uz, sizePx, pxUnit, r, g, b, a)
    local halfW = sizePx * 0.5 * pxUnit
    local rows = floor(sizePx + 0.5)
    if rows < 1 then rows = 1 end
    drawThickSeg(drawLine,
        cx - rx * halfW, cy - ry * halfW, cz - rz * halfW,
        cx + rx * halfW, cy + ry * halfW, cz + rz * halfW,
        ux, uy, uz, rows, pxUnit, r, g, b, a)
end

-- 无畏契约式完全自定义落点准星渲染入口
local function drawImpactMark(px, py, pz, dist, isTarget, isCharging,
                              showLabel, scaleMul, cr, cg, cb)
    local ex, ey, ez = px - cam.pos.x, py - cam.pos.y, pz - cam.pos.z
    local d = sqrt(ex * ex + ey * ey + ez * ez)
    if d < 1e-3 then return end

    local drawLine = System.DrawLine
    local xh = ArrowArc.cfg.crosshair

    -- 1px 对应的 3D 世界长度（乘上整体倍率）
    local pxUnit = d * PX_TO_WORLD * scaleMul
    if pxUnit < PX_MIN then pxUnit = PX_MIN elseif pxUnit > PX_MAX then pxUnit = PX_MAX end
    if isCharging then pxUnit = pxUnit * 0.82 end

    -- 计算最大准星半径以确定最小防遮挡回拉量
    local maxPx = 4.0
    if xh.innerShow then
        local m = xh.innerOffset + xh.innerLength
        if m > maxPx then maxPx = m end
    end
    if xh.outerShow then
        local m = xh.outerOffset + xh.outerLength
        if m > maxPx then maxPx = m end
    end
    local pull = maxPx * pxUnit * 1.15
    local ivx, ivy, ivz = ex / d, ey / d, ez / d
    local cx = px - ivx * pull
    local cy = py - ivy * pull
    local cz = pz - ivz * pull

    local r, u = cam.right, cam.up
    local rx, ry, rz = r.x, r.y, r.z
    local ux, uy, uz = u.x, u.y, u.z

    local aMul = isCharging and 0.45 or 1.0

    -- 1. 轮廓黑边层（可选，略微靠后防深度冲突）
    if xh.outlineShow and not isCharging then
        local oa = xh.outlineAlpha * aMul
        local bx = cx + ivx * (pxUnit * 0.8)
        local by = cy + ivy * (pxUnit * 0.8)
        local bz = cz + ivz * (pxUnit * 0.8)
        if xh.outerShow then
            drawCrossLayer(drawLine, bx, by, bz, rx, ry, rz, ux, uy, uz,
                           xh.outerLength + 1.4, xh.outerThickness + 2,
                           xh.outerOffset > 0.05 and (xh.outerOffset - 0.7) or 0,
                           pxUnit, 0.02, 0.02, 0.02, oa)
        end
        if xh.innerShow then
            drawCrossLayer(drawLine, bx, by, bz, rx, ry, rz, ux, uy, uz,
                           xh.innerLength + 1.4, xh.innerThickness + 2,
                           xh.innerOffset > 0.05 and (xh.innerOffset - 0.7) or 0,
                           pxUnit, 0.02, 0.02, 0.02, oa)
        end
        if xh.dotShow then
            drawCenterDot(drawLine, bx, by, bz, rx, ry, rz, ux, uy, uz,
                          xh.dotSize + 1.8, pxUnit, 0.02, 0.02, 0.02, oa)
        end
    end

    -- 2. 外线层（可选）
    if xh.outerShow then
        drawCrossLayer(drawLine, cx, cy, cz, rx, ry, rz, ux, uy, uz,
                       xh.outerLength, xh.outerThickness, xh.outerOffset,
                       pxUnit, cr, cg, cb, xh.outerAlpha * aMul)
    end

    -- 3. 内线层
    if xh.innerShow then
        drawCrossLayer(drawLine, cx, cy, cz, rx, ry, rz, ux, uy, uz,
                       xh.innerLength, xh.innerThickness, xh.innerOffset,
                       pxUnit, cr, cg, cb, xh.innerAlpha * aMul)
    end

    -- 4. 中心点（可选）
    if xh.dotShow then
        drawCenterDot(drawLine, cx, cy, cz, rx, ry, rz, ux, uy, uz,
                      xh.dotSize, pxUnit, cr, cg, cb, xh.dotAlpha * aMul)
    end

    -- 5. 距离标签
    if not showLabel or not System.DrawLabel or isCharging then return end
    local key = floor(dist * 2 + 0.5)
    if key ~= distLabelKey or isTarget ~= distLabelTgt then
        distLabelKey = key
        distLabelTgt = isTarget
        if isTarget then
            distLabel = fmt("[%.1f m]", key * 0.5)
        else
            distLabel = fmt("%.1f m", key * 0.5)
        end
    end
    local offR = (maxPx + 6.0) * pxUnit
    local offU = (maxPx + 3.0) * pxUnit
    System.DrawLabel(SV(24, cx + rx * offR + ux * offU,
                            cy + ry * offR + uy * offU,
                            cz + rz * offR + uz * offU),
                     LABEL_SIZE, distLabel, cr, cg, cb, 1)
end
ArrowArc.drawImpactMark = drawImpactMark

ArrowArc.hitDist   = nil
ArrowArc.hitTarget = false
ArrowArc.raysUsed  = 0

local function drawArc(x0, y0, z0, dx, dy, dz, v0, isCharging)
    local vx, vy, vz = dx * v0, dy * v0, dz * v0
    local halfG = 0.5 * G
    local dt    = SEG_M / v0
    local mask  = ent_all
    local rayFn = Physics and Physics.RayWorldIntersection
    local canRay = rayFn and mask

    local cfg = ArrowArc.cfg
    local wantLine  = cfg.trajectory
    local wantMark  = cfg.impactMark
    local wantDist  = wantMark and cfg.distanceLabel
    local wantBold  = cfg.boldLines and not isCharging
    local dashed    = (cfg.lineStyle == "dashed")
    local wantTgtHl = cfg.targetHighlight
    local scaleMul  = cfg.markScale or 1.0

    local lc, mc, tc = cfg.lineColor, cfg.markColor, cfg.targetColor
    local lr, lg, lb = lc[1], lc[2], lc[3]
    local mr, mg, mb = mc[1], mc[2], mc[3]
    local tr, tg, tb = tc[1], tc[2], tc[3]

    local skipId   = ArrowArc.playerId
    local drawLine = System.DrawLine

    ptX[0], ptY[0], ptZ[0], ptD[0] = x0, y0, z0, 0.0
    local rays, travelled = 0, 0.0
    local segCount = 0
    local hitFound = false
    local hitX, hitY, hitZ = 0, 0, 0
    local hitIsTarget = false

    for i = 1, ARC_N do
        local t = i * dt
        local cx = x0 + vx * t
        local cy = y0 + vy * t
        local cz = z0 + vz * t + halfG * t * t

        local px, py, pz = ptX[i - 1], ptY[i - 1], ptZ[i - 1]
        local sx, sy, sz = cx - px, cy - py, cz - pz

        if canRay then
            rays = rays + 1
            rayStart.x, rayStart.y, rayStart.z = px, py, pz
            rayDir.x,   rayDir.y,   rayDir.z   = sx, sy, sz
            local n = rayFn(rayStart, rayDir, 1, mask, skipId, nil, arcHits)
            if n and n > 0 and arcHits[1].pos then
                local hit = arcHits[1]
                local hp  = hit.pos
                local hx, hy, hz = hp.x - px, hp.y - py, hp.z - pz
                local hLen = sqrt(hx * hx + hy * hy + hz * hz)
                local totalD = travelled + hLen
                if totalD < NEAR_SKIP_M then
                    ArrowArc.hitDist   = nil
                    ArrowArc.hitTarget = false
                    ArrowArc.drawing   = false
                    return rays
                end
                hitFound = true
                hitX, hitY, hitZ = hp.x, hp.y, hp.z
                hitIsTarget = wantTgtHl and isTargetHit(hit)
                segCount = i
                ptX[i], ptY[i], ptZ[i], ptD[i] = hitX, hitY, hitZ, totalD
                break
            end
        end

        local segLen = sqrt(sx * sx + sy * sy + sz * sz)
        travelled = travelled + segLen
        segCount = i
        ptX[i], ptY[i], ptZ[i], ptD[i] = cx, cy, cz, travelled
    end

    if hitFound then
        local ex, ey, ez = hitX - x0, hitY - y0, hitZ - z0
        ArrowArc.hitDist = sqrt(ex * ex + ey * ey + ez * ez)
        ArrowArc.hitTarget = hitIsTarget
    else
        ArrowArc.hitDist = nil
        ArrowArc.hitTarget = false
    end

    local alphaMul = isCharging and 0.36 or 1.0
    local aNear    = 0.88 * alphaMul
    local aFar     = 0.38 * alphaMul
    local invSeg   = (segCount > 0) and (1.0 / segCount) or 1.0

    if wantLine and segCount > 0 then
        for i = 1, segCount do
            local d0, d1 = ptD[i - 1], ptD[i]
            if d1 > NEAR_SKIP_M then
                local x1, y1, z1 = ptX[i - 1], ptY[i - 1], ptZ[i - 1]
                local x2, y2, z2 = ptX[i],     ptY[i],     ptZ[i]
                if d0 < NEAR_SKIP_M then
                    local span = d1 - d0
                    if span > 1e-6 then
                        local f = (NEAR_SKIP_M - d0) / span
                        x1 = x1 + (x2 - x1) * f
                        y1 = y1 + (y2 - y1) * f
                        z1 = z1 + (z2 - z1) * f
                    end
                end

                local frac = i * invSeg
                local a = aNear - (aNear - aFar) * frac

                local r, g, b = lr, lg, lb
                if hitIsTarget then
                    local mix = frac * frac
                    r = lr + (tr - lr) * mix
                    g = lg + (tg - lg) * mix
                    b = lb + (tb - lb) * mix
                end

                local drawThis = true
                if dashed then
                    drawThis = (i == segCount) or (((i - 1) % 3) ~= 2)
                end

                if drawThis then
                    drawLineBold(drawLine, x1, y1, z1, x2, y2, z2, r, g, b, a, wantBold)
                end
            end
        end
    end

    if hitFound and wantMark then
        local imr, img, imb = mr, mg, mb
        if hitIsTarget then imr, img, imb = tr, tg, tb end
        drawImpactMark(hitX, hitY, hitZ, ArrowArc.hitDist, hitIsTarget, isCharging,
                       wantDist, scaleMul, imr, img, imb)
    end

    return rays
end
ArrowArc.drawArc = drawArc

local HUD_EVERY = 6
local hudLines, hudN = {}, 0

local function rebuildHud()
    local n = 0
    local function put(s) n = n + 1; hudLines[n] = s end
    put(fmt("arrow_arc v%s  tick=%d  cam=%s  sway=%s  %s", ArrowArc.version, ArrowArc.tickCount,
        cam.valid and "ok" or "NOT-READY",
        ArrowArc.swayApplied and "ZERO" or "vanilla",
        ArrowArc.enabled and "" or "[DISABLED]"))
    put(fmt("weapon=%s  class=%s  bone=%s(%s)  lock=%s hand=%s", ascii(W.entName or "-"),
        ascii(W.wpnClass), ascii(W.boneName or "-"), W.isBow and "bow" or "xbow/gun",
        W.lockVia or "-", ArrowArc.handState or "-"))
    if W.lastErr then put("ERR: " .. ascii(W.lastErr)) end
    put(fmt("ortho=%.2e det=%.4f  DEV=%s deg (gate<%.0f)", W.ortho or -1, W.det or -1,
        W.devDeg and fmt("%.2f", W.devDeg) or "n/a", AIM_DEV_MAX))
    put(fmt("aiming=%s  drawing=%s  target=%s", tostring(ArrowArc.aiming),
        tostring(ArrowArc.drawing), tostring(ArrowArc.hitTarget)))
    put(gateSummary())
    put(ArrowArc.cfgSummary())
    local r = W.wpnClass and known[W.wpnClass]
    if r then
        put(fmt("v0=%.2f  theory=%s", r.K, r.theory and fmt("%.2f", r.theory) or "-"))
    end
    put(fmt("powerdb=%s(%d)  rays=%d", ArrowArc.wpnDbSrc, ArrowArc.wpnDbN, ArrowArc.raysUsed))
    if ArrowArc.hitDist then put(fmt("impact = %.2f m", ArrowArc.hitDist)) end
    hudN = n
end

local function drawHud()
    if (ArrowArc.tickCount % HUD_EVERY) == 0 or hudN == 0 then rebuildHud() end
    local y = 20
    for i = 1, hudN do
        System.DrawText(20, y, hudLines[i], 1.3)
        y = y + 15
    end
end
ArrowArc.drawHud = drawHud
