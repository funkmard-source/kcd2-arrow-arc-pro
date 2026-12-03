-- 消除射箭抖动（仅玩家生效，非持久化，不污染存档，不影响 NPC）
-- 依赖 Libs/Tables/rpg/buff__arrow_arc.xml 定义的隐藏常量 Buff (was*0, ard=0)

local log = ArrowArc.log
local fmt = string.format

local SWAY_BUFF_ID = "a7f3c910-4b2e-4d8a-9c61-7e5a0b2d4f11"
local RETRY_TICKS  = 120

ArrowArc.swayBuffHandle = nil
ArrowArc.swayApplied    = false
local lastAttemptTick   = -RETRY_TICKS

local function getSoul()
    if player and player.soul then return player.soul end
    return nil
end

local function applySwayBuff()
    local soul = getSoul()
    if not soul or type(soul.AddBuff) ~= "function" then
        return false
    end
    local ok, handle = pcall(soul.AddBuff, soul, SWAY_BUFF_ID)
    if ok and handle ~= nil then
        ArrowArc.swayBuffHandle = handle
        ArrowArc.swayApplied = true
        log("zero-sway buff applied to player (was*0, ard=0)")
        return true
    end
    return false
end

local function removeSwayBuff()
    local soul = getSoul()
    if soul then
        if ArrowArc.swayBuffHandle ~= nil and type(soul.RemoveBuff) == "function" then
            pcall(soul.RemoveBuff, soul, ArrowArc.swayBuffHandle)
        end
        if type(soul.RemoveAllBuffsByGuid) == "function" then
            pcall(soul.RemoveAllBuffsByGuid, soul, SWAY_BUFF_ID)
        end
    end
    local wasApplied = ArrowArc.swayApplied
    ArrowArc.swayBuffHandle = nil
    ArrowArc.swayApplied = false
    if wasApplied then
        log("zero-sway buff removed from player")
    end
end

-- 按需同步状态：每帧调用开销极低（已同步时仅 2 次布尔判断，零 API 调用）
local function syncSway(force)
    local want = ArrowArc.enabled and (ArrowArc.cfg.noSway ~= false)
    if want then
        if ArrowArc.swayApplied and not force then return end
        if not force and (ArrowArc.tickCount - lastAttemptTick) < RETRY_TICKS then
            return
        end
        lastAttemptTick = ArrowArc.tickCount
        applySwayBuff()
    else
        if ArrowArc.swayApplied or ArrowArc.swayBuffHandle ~= nil or force then
            removeSwayBuff()
        end
    end
end

local function resetSwayState()
    ArrowArc.swayBuffHandle = nil
    ArrowArc.swayApplied = false
    lastAttemptTick = -RETRY_TICKS
end

ArrowArc.syncSway       = syncSway
ArrowArc.resetSwayState = resetSwayState
ArrowArc.removeSwayBuff = removeSwayBuff
