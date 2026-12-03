-- 武器：Power 表、v0 模型、锁定手里那把、挂点骨骼与发射方向重建

local W   = ArrowArc.W
local cam = ArrowArc.cam
local SV  = ArrowArc.SV
local log, ascii, angleDeg = ArrowArc.log, ArrowArc.ascii, ArrowArc.angleDeg
local AIM_DEV_MAX = ArrowArc.AIM_DEV_MAX
-- 这两个都实现在 aim，所以 aim 必须比本模块先加载
local resetDrawTracker = ArrowArc.resetDrawTracker

local sqrt, abs = math.sqrt, math.abs
local fmt = string.format
-- 扫目录拿回来的文件名一律先小写再比。CryPak 的查找本来就大小写不敏感（入口那边
-- 加载配置包时就是这么写的），所以 pak 里叫 Buff__Perk__MyMod.XML 的表照样读得到，
-- 敏感比较只会让它**静默**漏掉一个装着的平衡 mod
local lower = string.lower

-- 逆向的 RPG_CalcProjectileSpeed：
--   E = charge*Power*PwrToEnergy ; m = (L*LimbResistance + RpgWeight)/1000
--   v = sqrt(2*(E/m)*((L+1)/2))
--
-- 四个参数分两类：
--   * 有表可读的 -> 运行时读，跟改平衡的 mod 走。Power / LimbResistance 来自 item.xml
--     （下面那台机器），PwrToEnergy / LimbResistanceEffect / aps 倍率来自 libs/tables/rpg/
--     （本文件后半段那台）。⚠️ L = LimbResistanceEffect **出厂的 rpg_param.xml 里没有这一行**
--     （引擎用内置默认 0.8），但 RangedWpnLimbResistanceEffect 这个键在二进制里是有效的，
--     和已知有效的 RangedWpnPwrToEnergy 一样各一处 —— 也就是说平衡 mod 可以补它，
--     所以这里是"读得到就用、读不到才退 0.8"，不是硬编
--   * 没表可读的 -> 只能硬编，下面这一个就是
-- RPG_WEIGHT = 弹药的 RpgWeight：它是**弹药**属性，硬编意味着不跟改弹药的平衡 mod。
-- 要跟得先能问出"当前装填的是哪一种弹药"，那不是加一行判断的事，这一轮不做
local RPG_WEIGHT    = 50

-- 运行时读 item.xml，跟着平衡 mod 的覆盖走。不用 Database.GetTableLine，没有 item.tbl
local ITEM_DIR  = "libs/tables/item/"
local ITEM_MAIN = "libs/tables/item/item.xml"

ArrowArc.wpnDb     = nil        -- name -> {P=, L=}
ArrowArc.wpnDbSrc  = "-"
ArrowArc.wpnDbN    = 0

-- 兜底种子表，只列玩家能拿到的
local WPN_FALLBACK = {
    bow_a = { P = 145, L = 45 }, bow_d = { P = 215, L = 45 }, bow_d_a = { P = 230, L = 45 },
    crossbowLightFancy01 = { P = 210, L = 45 }, crossbowLightArtemis01 = { P = 230, L = 45 },
    zachranaPtacka_caponRewardBow = { P = 205, L = 45 },
    bow_b = { P = 105, L = 50 }, bow_b_a = { P = 110, L = 50 }, bow_b_b = { P = 115, L = 50 },
    -- 任务 / 剧情里发的空弓，item.xml 里真实存在
    bow_a_empty = { P = 110, L = 50 }, bow_b_empty = { P = 70, L = 50 },
    bow_b_b_empty = { P = 90, L = 50 },
    bow_e_a = { P = 120, L = 50 }, cuman_bow_b = { P = 125, L = 50 },
    bow_c_b = { P = 130, L = 50 }, bow_c_c = { P = 140, L = 50 },
    prepadeni_banditBow = { P = 150, L = 50 }, bow_c = { P = 155, L = 50 },
    bow_e = { P = 160, L = 50 }, crossbowLightCheap01 = { P = 165, L = 50 },
    poi_skrysStarehoPytlaka_poachersBow = { P = 170, L = 50 },
    cuman_bow_a_b = { P = 170, L = 50 }, crossbowLightNormal01 = { P = 180, L = 50 },
    cuman_bow_a = { P = 185, L = 50 }, sedmStatecnych2_raneksBow = { P = 200, L = 50 },
    cuman_bow_a_a = { P = 200, L = 50 }, magickySip_pechCrossbow = { P = 240, L = 50 },
    crossbowMediumCheap01 = { P = 300, L = 50 }, zbranePanaSemina_sukCrossbow = { P = 330, L = 50 },
    crossbowMediumNormal01 = { P = 350, L = 50 }, havirskyTurnajMediumCrossbow = { P = 360, L = 50 },
    archery_bloodTrail_kafkaCrossbow = { P = 380, L = 50 }, crossbowMediumFancy01 = { P = 380, L = 50 },
    crossbowHeavyCheap01 = { P = 480, L = 50 }, crossbowHeavyNormal01 = { P = 550, L = 50 },
    hookgunNormal01 = { P = 620, L = 50 }, handgonneNormal01 = { P = 620, L = 50 },
    handgunFancy01 = { P = 635, L = 50 }, hookgunFancy01 = { P = 640, L = 50 },
    hookgunPushek = { P = 655, L = 50 },
}

-- [^>]- 不能换成 .-：属性值里不会出现 ">"（合法 XML 要写 &gt;），所以它把匹配锁在单条
-- 记录内；裸的 .- 碰上非自闭合标签会跨过那个 ">" 一路吞掉后面整条记录连同 Name
local function parseMissileWeapons(path, out)
    local ok, xml = pcall(System.LoadTextFile, path)
    if not ok or type(xml) ~= "string" or #xml == 0 then return 0 end
    local n = 0
    for a in string.gmatch(xml, "<MissileWeapon%s([^>]-)/>") do
        -- 属性名前面必须要求空白：Lua 没有单词边界，而真实的行里 UIName="ui_nm_bow_c_b"
        -- 含 Name=，直接匹配会先撞上它，症状是"读到 38 把武器却一把都查不到"
        local at = " " .. a
        local nm = string.match(at, '%sName="([^"]*)"')
        local p  = tonumber(string.match(at, '%sPower="([^"]*)"') or "")
        if nm and p and p > 0 then
            -- 同样要求前置空白。⚠️ 这里原来写的理由是"不加的话 MaxLimbResistance=\"99\"
            -- 会被当成 LimbResistance" —— 那是**编的**：MaxLimbResistance 这个属性名在全部
            -- 游戏表里出现 0 次。真实的理由和上面 Name 那条一模一样：Lua 没有单词边界，
            -- 任何以 LimbResistance 结尾的属性名都会先撞上来，而这一类事**真的发生过**
            -- （UIName 含 Name，38 把武器全部静默退到兜底值 68）。所以前缀留着，它防的是
            -- 同一类真实存在的问题；桩件里那条 MaxLimbResistance 记录也留着 —— 属性名虽然
            -- 是造的，它是这条防御唯一的咬合点
            local l = tonumber(string.match(at, '%sLimbResistance="([^"]*)"') or "") or 50
            if not out[nm] then n = n + 1 end
            out[nm] = { P = p, L = l }
        end
    end
    return n
end

-- 懒加载：别在 mod init 里读。读成功就永久上闩，退到内置表却可能只是这一瞬间读不到，
-- 永久上闩等于一次瞬时失败换整局不跟平衡 mod，所以按 tick 冷却重试
local WPN_DB_RETRY = 300        -- tick
local wpnDbTick = nil

local function ensureWpnDb()
    if ArrowArc.wpnDb and (ArrowArc.wpnDbSrc == "item.xml"
       or (wpnDbTick and (ArrowArc.tickCount - wpnDbTick) < WPN_DB_RETRY)) then
        return ArrowArc.wpnDb
    end
    local db, n = {}, 0
    if System.LoadTextFile then
        n = parseMissileWeapons(ITEM_MAIN, db)
        -- item__dlc.xml 之类，没有也不要紧
        if n > 0 and System.ScanDirectory then
            local ok, files = pcall(System.ScanDirectory, ITEM_DIR, SCANDIR_FILES)
            if ok and type(files) == "table" then
                for i = 1, #files do
                    local f = files[i]
                    -- 前缀和后缀都按小写比，理由见文件头 lower 那段。**喂给
                    -- parseMissileWeapons 的仍然是原名** —— CryPak 两种拼法都打得开，
                    -- 但日志和诊断里该出现的是磁盘上真实的那个名字
                    local lf = type(f) == "string" and lower(f) or ""
                    if lf ~= "item.xml" and string.sub(lf, 1, 6) == "item__"
                       and string.sub(lf, -4) == ".xml" then
                        n = n + parseMissileWeapons(ITEM_DIR .. f, db)
                    end
                end
            end
        end
    end
    if n > 0 then
        ArrowArc.wpnDb, ArrowArc.wpnDbSrc, ArrowArc.wpnDbN = db, "item.xml", n
        wpnDbTick = nil
        log(fmt("read Power for %d missile weapons from item.xml (follows balance mods)", n))
    else
        ArrowArc.wpnDb, ArrowArc.wpnDbSrc = WPN_FALLBACK, "builtin"
        local c = 0
        for _ in pairs(WPN_FALLBACK) do c = c + 1 end
        ArrowArc.wpnDbN = c
        wpnDbTick = ArrowArc.tickCount
        log(fmt("item.xml read failed, falling back to the built-in table (%d entries). "
                .. "Everything still works, it just will not follow balance mods", c))
    end
    return ArrowArc.wpnDb
end
ArrowArc.ensureWpnDb = ensureWpnDb          -- aa_diag 要强制重读一遍

local K_DEFAULT = 68.0          -- 表里查不到时的兜底（弓的量级）

-- pwrToEnergy / limbEffect / apsMul **每次现读**，不许在模块顶上 hoist 成 local：三个都是
-- 运行时从游戏表 + 配置 + 技能等级解出来的，会在游戏中途变（等级会涨）。hoist 一次就等于
-- 把加载那一刻的值焊死，症状是 aa_report 说变了、画线还是旧的
local function seedK(wpnClass)
    local row = wpnClass and ensureWpnDb()[wpnClass]
    if not row then return K_DEFAULT, nil end
    local limb = ArrowArc.limbEffect
    local denom = limb * row.L + RPG_WEIGHT
    if denom <= 0 then return K_DEFAULT, nil end
    local theory = sqrt(1000.0 * row.P * ArrowArc.pwrToEnergy * (limb + 1.0) / denom)
    return theory * ArrowArc.apsMul, theory, row.P, row.L
end

local known = {}                -- wpnClass -> { K = , theory = }
ArrowArc.known = known

local UNKNOWN_WPN = "?"

local function recOf(wpnClass)
    if wpnClass == nil then wpnClass = UNKNOWN_WPN end     -- known[nil] 会直接报错
    local r = known[wpnClass]
    if not r then
        local k, theory, p, l = seedK(wpnClass)
        r = { K = k, theory = theory, P = p, L = l }
        known[wpnClass] = r
        log(fmt("weapon %s: v0 = %.2f%s", tostring(wpnClass), k,
            theory and fmt(" (P=%g L=%g -> sqrt(1000*P*%g*%g/(%g*L+%g))=%.2f x aps %.2f)",
                           p, l, ArrowArc.pwrToEnergy, ArrowArc.limbEffect + 1.0,
                           ArrowArc.limbEffect, RPG_WEIGHT, theory, ArrowArc.apsMul)
                    or " (not in the power table, using the fallback value)"))
    end
    return r
end
ArrowArc.recOf = recOf

-- 重读武器表之后必须连这张缓存一起清，否则 recOf 命中缓存、画线和 aa_report 还用旧 v0
-- 只能就地清空：render 和 commands 在加载期就把这张表 local 住了，换成新表它们看不见
local function resetKnown()
    for k in pairs(known) do known[k] = nil end
    if W.wpnClass then recOf(W.wpnClass) end
end
ArrowArc.resetKnown = resetKnown

-- ═══ aps 倍率 / PwrToEnergy / LimbResistanceEffect：三个原本硬编的常数，现在读表 ═══════
--
-- 1.0.2 之前这里写着 `STAT93_RATIO = 1.10 -- stat #93 的修正倍率，实测反推`，当作普适的
-- 物理修正在用。**那是错的**，反汇编已经证实：
--   * aps 就是 soul property 93（枚举注册函数里 103 条步长 0x10 的表，aps 是第 0x5d 条）；
--   * RPG_CalcProjectileSpeed 里带 id=93 的修正器入口全二进制**只有一处**，
--     无匹配 modifier 时精确原值透传；
--   * 原版整张表里唯一碰 aps 的是 buff__perk.xml 的 perk_master_fletcher（aps*1.1）。
-- 也就是说那 10% 是 **Master Fletcher 这个 perk 的加成**。它要 Survival 14 级 + 手动点
-- （autolearnable="false"），所以 **Survival < 14 的玩家 100% 没有它** —— 对这批人我们
-- 一直高估 10%（bow_c 100 m 落点低 210 cm）。
--
-- ⚠️⚠️ **"这个人到底点没点"在 Lua 侧问不出来，这是结构性的，不是我们调用错了。**
-- Soul::HasPerk 遍历 perk 节点时先 `node->vf58(C_ScriptPerk)` 按**类**取视图、成功才比 GUID，
-- 而节点的类由 kind-dispatcher 按固定顺序查十张 perk 子表、先命中者胜决定：perk_buff 在
-- 第 3 位、perk_script 在第 10 位，两表交集为空（147 / 255 行，是设计上的分区）。
-- Master Fletcher 只在 perk_buff 里 -> 拿到的是 C_BuffPerk -> **HasPerk 恒返回 false**。
-- 实机复现过：玩家确实点了，返回的仍是引擎算出来的真 false。自己补一行 perk_script
-- 也没用（仍然先命中 perk_buff），而唯一真测得出来的 RemoveAllBuffsByGuid 会改存档
-- （重加的 buff 丢失"来源 = 该 perk"，洗点之后留下一个永久的孤儿 +10%），已否决。
-- **所以别再去试 HasPerk。** 这一条改成"配置项优先、没配就按 Survival 等级推断"。
--
-- 于是四步：① buff 表读倍率；② perk 表读这条 perk 要求的等级（RBMF 那个 mod 就把它
-- 从 14 改成了 2，硬编 14 跟不上）；③ cfg.masterFletcher 说了算，没说就拿 Survival 等级
-- 和 ② 比；④ 相乘。PwrToEnergy / LimbResistanceEffect 同理从 rpg_param 表读。
local RPG_DIR      = "libs/tables/rpg/"
local BUFF_MAIN    = "buff__perk.xml"
local BUFF_PREFIX  = "buff__"
local PARAM_MAIN   = "rpg_param.xml"
local PARAM_PREFIX = "rpg_param"
-- perk 定义表。前缀写足 "perk__kcd2" 而不是 "perk"：同目录下还有 perk_script.xml /
-- perk_buff.xml 等一堆别的 perk 表，"perk" 会把它们全扫进来白读一遍
local PERK_MAIN    = "perk__kcd2.xml"
local PERK_PREFIX  = "perk__kcd2"
local PWR_KEY      = "RangedWpnPwrToEnergy"
local LIMB_KEY     = "RangedWpnLimbResistanceEffect"
local MF_BUFF_NAME = "perk_master_fletcher"
-- Master Fletcher 的 perk GUID。**现在只用来在 perk__kcd2*.xml 里认出那一行**
-- （读它的 level），不再喂给 HasPerk —— 上面说了那条路是死的
local MF_PERK_ID   = "c016b259-1aac-4d08-90fb-72b9c769fcbe"
-- perk__kcd2.xml 里那行写的是 skill_selector="14"，而 skill.xml 里 skill_id="14" 的
-- skill_name 就是 "survival"。这一步的反查是常量对常量，为它多读一张表不值当，
-- 所以技能名直接写死；真要改的话把 skill_selector 反查 skill.xml 也是可以的
local MF_SKILL     = "survival"

local APS_DEFAULT   = 1.1       -- 原版 buff__perk.xml 的值
local PWR_DEFAULT   = 1.2       -- 原版 rpg_param.xml 的值
local LIMB_DEFAULT  = 0.8       -- 出厂 rpg_param.xml 里**没有**这一行，这是引擎的内置默认
local LEVEL_DEFAULT = 14        -- 原版 perk__kcd2.xml 里那行的 level

ArrowArc.apsBase = APS_DEFAULT  -- 表里读到的倍率，还没决定乘不乘
ArrowArc.apsSrc  = "default"    -- 读它的那个文件名，aa_report 要打
ArrowArc.pwrToEnergy = PWR_DEFAULT
ArrowArc.pwrSrc      = "default"
ArrowArc.limbEffect  = LIMB_DEFAULT
ArrowArc.limbSrc     = "default"
ArrowArc.mfLevel     = LEVEL_DEFAULT
ArrowArc.mfLevelSrc  = "default"
ArrowArc.survival    = nil      -- 上一次读到的 Survival 等级，读不到就是 nil
-- 四态，诊断里必须分得开（aim.lua 门 1 的 G_NA 是同一套约定）：
--   on      cfg 里写了 true
--   off     cfg 里写了 false
--   auto    cfg 没写，等级读到了，拿它和 mfLevel 比出来的
--   auto-na cfg 没写，而且**等级根本没读成**（player 没就绪 / soul 不在 / 绑定缺失 /
--           返回值不是数字）—— 这一条按"有"处理，但绝不许在诊断里伪装成正常的 auto
ArrowArc.mfState = "auto-na"
-- ⚠️ **fail-open 的方向是"假定有 perk"，别改成假定没有。** 1.0.2 及以前所有人都按 x1.10
-- 算，假定"没有"会让**现在准的那批人**（真有这个 perk 的）变不准 —— 那是净损失，而且是
-- 一个新引入的回归。假定"有"则和 1.0.2 逐位相同：最坏情况是维持现状
ArrowArc.mfOn = (ArrowArc.cfg.masterFletcher ~= false)
if ArrowArc.cfg.masterFletcher ~= nil then
    ArrowArc.mfState = ArrowArc.cfg.masterFletcher and "on" or "off"
end
-- 最终倍率 = mfOn and apsBase or 1.0。加载这一刻还没查过等级，走的正是 fail-open 那一支，
-- 所以"表还没读到 / player 还没就绪"的那些帧不会突然换一个 v0
ArrowArc.apsMul = ArrowArc.mfOn and APS_DEFAULT or 1.0

-- ScanDirectory 返回的是纯文件名字符串数组、不含路径（钉死事实 15）。
-- 主表名**无条件补进去**：ScanDirectory 抛错、或者这一版压根没这个绑定时，主表照样要读到。
-- 排字母序是为了"装了两个 mod 时谁覆盖谁"确定 —— 那个 10 倍 mod 的文件叫
-- buff__perk__rbmasterfletcher_ten.xml，"." = 0x2E < "_" = 0x5F，它排在 buff__perk.xml
-- 之后，正好是我们要的"后者胜"
--
-- ⚠️ **三处比较全部按小写**（前缀 / 后缀、去重、排序），三处缺一不可，而且各自坏得不一样：
--   * 前缀 / 后缀：敏感的话 Buff__Perk__MyMod.xml 或者 .XML 这种 pak 直接**静默漏掉**；
--   * 排序：ASCII 里大写全排在小写前面（"B" = 0x42 < "b" = 0x62），敏感排序会让
--     Buff__Perk__MyMod.xml 排到 buff__perk.xml **前面**去，于是这个 mod 反而输给主表 ——
--     和"后来的应该赢"正好反过来；
--   * 去重：ScanDirectory 报的要是 Buff__Perk.xml（和常量 mainName 只差大小写），
--     敏感的 seen 去不掉它，主表就被读两遍。
-- 存进 names 的仍然是**原名**：CryPak 两种拼法都打得开，而诊断里该出现的是真名字
local function byLowerName(a, b) return lower(a) < lower(b) end

local function tableFiles(dir, prefix, mainName)
    local names, seen = { mainName }, { [lower(mainName)] = true }
    if System.ScanDirectory then
        local ok, files = pcall(System.ScanDirectory, dir, SCANDIR_FILES)
        if ok and type(files) == "table" then
            for i = 1, #files do
                local f = files[i]
                local lf = type(f) == "string" and lower(f) or ""
                if not seen[lf] and string.sub(lf, 1, #prefix) == prefix
                   and string.sub(lf, -4) == ".xml" then
                    seen[lf] = true
                    names[#names + 1] = f
                end
            end
        end
    end
    table.sort(names, byLowerName)
    return names
end

-- buff_params 是逗号分隔的子句串（真数据里也出现过分号，两个都当分隔符）。
-- ⚠️ **匹配必须锚在子句开头。** asp（攻速）和 aps 只差一个字母，原版表里 asp 有 6 处，
-- 而 Lua 没有单词边界 —— 不锚的话任何以 aps 结尾的键（"xaps*2"）都会被当成我们要的这条。
-- 这和 UIName 撞 Name 是**同一型的坑**，那次 38 把武器全部静默退到兜底值 68。
-- 只认乘性的 "*"：aps 是修正器、加法 / 百分比那几种写法我们没有对应的模型，
-- 认不出来就当没写，退回默认值，好过按一个猜出来的语义去改 v0
local function apsOf(params)
    local v
    for clause in string.gmatch("," .. params, "[,;]([^,;]*)") do
        local n = tonumber(string.match(clause, "^%s*aps%s*%*%s*([%d%.]+)") or "")
        if n and n > 0 then v = n end
    end
    return v
end

-- [^>]- 的理由和 parseMissileWeapons 一样：属性值里不会出现 ">"（合法 XML 要写 &gt;），
-- 所以它把匹配锁死在单条记录内。属性名前置空白同理
local function parseApsBuff(path)
    local ok, xml = pcall(System.LoadTextFile, path)
    if not ok or type(xml) ~= "string" or #xml == 0 then return nil end
    local found
    for a in string.gmatch(xml, "<buff%s([^>]-)/>") do
        local at = " " .. a
        if string.match(at, '%sbuff_name="([^"]*)"') == MF_BUFF_NAME then
            local params = string.match(at, '%sbuff_params="([^"]*)"')
            if params then
                local v = apsOf(params)
                if v then found = v end
            end
        end
    end
    return found
end

-- 两个键在同一份文件里，所以一趟就都取出来，写进 out —— 分成两趟是把同一份文本
-- LoadTextFile + gmatch 两遍。返回值是"这个文件读到了没有"，**不是**"找到键了没有"：
-- 这两件事必须分开，见 ensureRpgTables 里 paramDone 那段
local function parseRpgParams(path, out)
    local ok, xml = pcall(System.LoadTextFile, path)
    if not ok or type(xml) ~= "string" or #xml == 0 then return false end
    for a in string.gmatch(xml, "<rpg_param%s([^>]-)/>") do
        local at = " " .. a
        local k = string.match(at, '%srpg_param_key="([^"]*)"')
        if k == PWR_KEY or k == LIMB_KEY then
            local v = tonumber(string.match(at, '%srpg_param_value="([^"]*)"') or "")
            if v and v > 0 then out[k] = v end
        end
    end
    return true
end

-- perk__kcd2*.xml 里认出 Master Fletcher 那一行，取它的 level。
-- "<perk%s" 不会撞上外层的 <perks version="1">（那里 perk 后面跟的是 s 不是空白）。
-- 属性名一律要求前置空白，理由和 parseMissileWeapons 里 Name / UIName 那条一模一样：
-- Lua 没有单词边界，任何以 perk_id / level 结尾的属性名（parent_perk_id、unlock_level）
-- 都会先撞上来。第二个返回值同样是"这个文件读到了没有"
local function parsePerkLevel(path)
    local ok, xml = pcall(System.LoadTextFile, path)
    if not ok or type(xml) ~= "string" or #xml == 0 then return nil, false end
    local found
    for a in string.gmatch(xml, "<perk%s([^>]-)/>") do
        local at = " " .. a
        if string.match(at, '%sperk_id="([^"]*)"') == MF_PERK_ID then
            local v = tonumber(string.match(at, '%slevel="([^"]*)"') or "")
            if v and v > 0 then found = v end
        end
    end
    return found, true
end

-- 懒加载 + 按 tick 冷却重试，和 ensureWpnDb 同一套约定：这些表加起来约 190 KB，
-- 别在 mod init 里读；读成功就永久上闩（pak 内容一局之内不会变），失败只上冷却闩 ——
-- 一次瞬时失败不该换整局不跟平衡 mod。
-- ⚠️ **两个量各上各的闩，绝不能合成一个"全有全无"的总闩。** 合并写法有一个整局都不会
-- 自愈的坏情况，而且触发它的 mod 是真实存在的那一类：某个 perk 大改 mod 整份替换
-- buff__perk.xml 却没保留 perk_master_fletcher 那一行 -> aps 永远读不到 -> 总闩永远上不了
-- -> 每 300 tick 把**两类表全部**重来一遍（2 次 ScanDirectory + 9 个 LoadTextFile + 全量
-- gmatch；光 buff 那 8 份原版表实测就 165,592 字节 ≈ 162 KB，外加每趟几百 KB 垃圾），
-- 而 rpg_param.xml 那一半明明第一次就读到了
local RPG_TBL_RETRY = 300       -- tick
local rpgTblTick = nil
local apsDone, paramDone, perkDone = false, false, false
local paramBuf = {}             -- parseRpgParams 的落点，逐文件复用，别每份文件新建一张

local function ensureRpgTables()
    if apsDone and paramDone and perkDone then return end
    if rpgTblTick and (ArrowArc.tickCount - rpgTblTick) < RPG_TBL_RETRY then return end
    if not System.LoadTextFile then rpgTblTick = ArrowArc.tickCount; return end

    -- 解析不到就**保留上一次的值**，不要退回默认：读失败是"没看见"，不是"表里改成默认了"。
    -- 一局之内 pak 内容不会变，所以"先读到过、这次读不到"只可能是瞬时故障
    local aps, apsSrc
    if not apsDone then
        local names = tableFiles(RPG_DIR, BUFF_PREFIX, BUFF_MAIN)
        for i = 1, #names do
            local v = parseApsBuff(RPG_DIR .. names[i])
            if v then aps, apsSrc = v, names[i] end
        end
    end
    -- ⚠️ **这两个闩的语义和 aps 那个不一样，是有意的。** aps 的闩是"值找到了才上"，因为
    -- perk_master_fletcher 那一行原版一定在；而 RangedWpnLimbResistanceEffect **出厂的
    -- rpg_param.xml 里压根没有**（引擎用内置默认 0.8），"找不到"才是正常情况。照 aps 那样
    -- 写就是整局每 300 tick 把 rpg_param 全家重读一遍，永远上不了闩 —— 正是下面 (i2)
    -- 那条用例在防的坏情况。所以这两个闩的判据是"**文件读到了**"：文件读得到而键不在，
    -- 重读一百遍也还是不在
    local pwr, pwrSrc, limb, limbSrc, paramRead
    if not paramDone then
        local names = tableFiles(RPG_DIR, PARAM_PREFIX, PARAM_MAIN)
        for i = 1, #names do
            paramBuf[PWR_KEY], paramBuf[LIMB_KEY] = nil, nil
            if parseRpgParams(RPG_DIR .. names[i], paramBuf) then
                paramRead = true
                if paramBuf[PWR_KEY]  then pwr,  pwrSrc  = paramBuf[PWR_KEY],  names[i] end
                if paramBuf[LIMB_KEY] then limb, limbSrc = paramBuf[LIMB_KEY], names[i] end
            end
        end
    end
    -- perk 表同理按"文件读到了"上闩：这张表只有在 cfg.masterFletcher 没写死时才用得上，
    -- 而"这个版本 / 这套 mod 里根本没有 perk__kcd2.xml"是个静态事实，重试没有意义
    local lvl, lvlSrc, perkRead
    if not perkDone then
        local names = tableFiles(RPG_DIR, PERK_PREFIX, PERK_MAIN)
        for i = 1, #names do
            local v, read = parsePerkLevel(RPG_DIR .. names[i])
            if read then perkRead = true end
            if v then lvl, lvlSrc = v, names[i] end
        end
    end
    if aps then ArrowArc.apsBase, ArrowArc.apsSrc, apsDone = aps, apsSrc, true end
    if paramRead then
        paramDone = true
        if pwr  then ArrowArc.pwrToEnergy, ArrowArc.pwrSrc  = pwr,  pwrSrc  end
        if limb then ArrowArc.limbEffect,  ArrowArc.limbSrc = limb, limbSrc end
    end
    if perkRead then
        perkDone = true
        if lvl then ArrowArc.mfLevel, ArrowArc.mfLevelSrc = lvl, lvlSrc end
    end

    if apsDone and paramDone and perkDone then
        rpgTblTick = nil
        -- 文件名来自 ScanDirectory（外部数据），进日志之前一律过 ascii()。
        -- 打的是 ArrowArc.* 上的最终值而不是本次那几个局部量：闩分开之后这一趟很可能
        -- 只读了其中一个，其余的局部量是 nil，照着局部量打就是一行 "aps*nil"
        log(ascii(fmt("read the ballistics tuning from %s: aps*%g (%s), %s=%g (%s), "
                      .. "%s=%g (%s), master fletcher needs %s %g (%s)",
                      RPG_DIR, ArrowArc.apsBase, ArrowArc.apsSrc,
                      PWR_KEY, ArrowArc.pwrToEnergy, ArrowArc.pwrSrc,
                      LIMB_KEY, ArrowArc.limbEffect, ArrowArc.limbSrc,
                      MF_SKILL, ArrowArc.mfLevel, ArrowArc.mfLevelSrc)))
    else
        rpgTblTick = ArrowArc.tickCount
    end
end

-- 技能等级会随游戏进程涨，所以这一条**不上永久闩**，按 tick 冷却重查。
-- pcall 直接收具名函数、不许包匿名闭包（那是每次凭空造一个）。三种缺失
-- （player 为 nil / soul 为 nil / 方法不存在）在这里全表现为一次 error，出口只有一个。
-- GetSkillLevel 返回数字已实机验证（survival=30 type=number）
local SKILL_RECHECK = 300       -- tick
local skillTick = nil

local function querySkill()
    return player.soul:GetSkillLevel(MF_SKILL)
end

-- 四态各自的说法。**auto-na 绝不许长得像正常的 auto** —— 上一轮门 1 就栽在这上面：
-- fail-open 报成 "ok"，看日志的人分不出"查过了，是这个结论"和"根本没查成，猜的"
local function mfWhy()
    local st = ArrowArc.mfState
    if st == "on" or st == "off" then return st .. " in config" end
    if st == "auto-na" then return "auto: skill level unreadable, assumed yes" end
    return fmt("auto: %s %g %s %g", MF_SKILL, ArrowArc.survival or -1,
               ArrowArc.mfOn and ">=" or "<", ArrowArc.mfLevel)
end

-- 用户自查"我该不该把 masterFletcher 打开"的唯一入口，所以两件事都要说清楚：
-- **这个结论是他自己配的还是我们猜的**，以及**表里实际写着多少** —— 后者是他做判断的依据
local function tuningSummary()
    return fmt("aps=%.2f (masterFletcher=%s, buff=%.2f src=%s)  pwrToEnergy=%.2f (src=%s)"
               .. "  limbEffect=%.2f (src=%s)  mfLevel=%g (src=%s)",
        ArrowArc.apsMul, mfWhy(), ArrowArc.apsBase, ArrowArc.apsSrc,
        ArrowArc.pwrToEnergy, ArrowArc.pwrSrc,
        ArrowArc.limbEffect, ArrowArc.limbSrc,
        ArrowArc.mfLevel, ArrowArc.mfLevelSrc)
end
ArrowArc.tuningSummary = tuningSummary

-- ⚠️ **显式配置优先，写了就不去看等级。** 推断只是在没人告诉我们的时候垫一下；
-- 让推断能盖过 true / false 就等于那一项配置根本没接线，而症状是"我明明写了 false，
-- 线还是按有 perk 画的"
local function decideMf()
    local want = ArrowArc.cfg.masterFletcher
    if want ~= nil then
        -- ⚠️ **两处判据必须是同一个 `want == true`。** 判词写成 `want and ...` 的话，
        -- 非布尔的真值（"yes" / 1 / 一张表）会算出 mfOn = false 而报 "on in config"：
        -- 结论按"没有 perk"走、嘴上说"配置里写了有"。判词和结论对不上正是门 1 上一轮
        -- 栽的那个坑（fail-open 报成 "ok"）。
        -- 这一步当前够不着 —— core 的三态校验（core.lua 里 CFG_TRI 那一圈）已经把非布尔
        -- 清成 nil 了，走不到这儿。留着是因为"被一行守着"不等于"不会发生"：
        -- 那一行有测试咬着（T63 (p)），这一行也有（T72 (e4)），两条一起才算数
        ArrowArc.mfOn, ArrowArc.mfState = (want == true), (want == true and "on" or "off")
        return
    end
    if skillTick == nil or (ArrowArc.tickCount - skillTick) >= SKILL_RECHECK then
        skillTick = ArrowArc.tickCount
        local ok, v = pcall(querySkill)
        ArrowArc.survival = (ok and type(v) == "number") and v or nil
    end
    if ArrowArc.survival == nil then
        -- fail-open：查不成一律当作"有"。方向别翻，理由见上面 ArrowArc.mfOn 那段
        ArrowArc.mfOn, ArrowArc.mfState = true, "auto-na"
    else
        ArrowArc.mfOn, ArrowArc.mfState = (ArrowArc.survival >= ArrowArc.mfLevel), "auto"
    end
end

-- force = 重新读一遍表、重新查一次等级（aa_diag 用，用户"装了平衡 mod 却没跟上"时
-- 唯一的强制入口）。平时由 nearScan 按 SCAN_EVERY 节流着调，几个内部闩各自管自己的节奏
local function stepTuning(force)
    if force then
        apsDone, paramDone, perkDone, rpgTblTick, skillTick = false, false, false, nil, nil
    end
    local mul0, pwr0, limb0 = ArrowArc.apsMul, ArrowArc.pwrToEnergy, ArrowArc.limbEffect
    ensureRpgTables()
    decideMf()
    ArrowArc.apsMul = ArrowArc.mfOn and ArrowArc.apsBase or 1.0
    -- 倍率或 limbEffect 一变，known 里缓存的 v0 全过期了。**不清就是白改** —— recOf 命中
    -- 缓存，画线和 aa_report 还挂着旧值（commands.lua 的 aa_diag 那处有同一个坑的先例注释）
    if ArrowArc.apsMul ~= mul0 or ArrowArc.pwrToEnergy ~= pwr0
       or ArrowArc.limbEffect ~= limb0 then
        resetKnown()
        log(ascii("ballistics tuning changed -> " .. tuningSummary()))
    end
end
ArrowArc.stepTuning = stepTuning

local SCAN_R     = 3.0
local SCAN_EVERY = 30
local ENUM_COOLDOWN = 300       -- tick，骨骼枚举兜底两次之间的最小间隔
-- tick，按名字找挂点两次之间的最小间隔。找不到骨骼是持续状态，不节流就是每帧十几次
-- 白跑的 pcall+GetBonePos。闩只在整轮失败之后才上，偶发的一帧失败下一帧就恢复
local BONE_SCAN_COOLDOWN = 30

-- 前三个名字已被全部 38 个武器 .cdf 穷尽，arw_01 是引擎自己的回退目标
local ARROW_BONES = { "Bow_Arrow", "Crossbow_arrow", "hand_cannon_arrow", "arw_01" }
-- 按骨骼名判族：弓有拉弓过程，弩 / 火枪预装填
local BONE_IS_BOW = { Bow_Arrow = true, arw_01 = true }

-- 别写成 pcall(function() return e.class end)，那样每个实体每次扫描都造一个闭包
local function classOf(e)
    if type(e) ~= "table" then return "?" end
    local c = e.class
    if type(c) == "string" then return c end
    return "?"
end

-- 实体名 = 类名 + 固定 6 位计数器。只能剥固定 6 位，"%d+$" 会把类名自带的 "01" 一起吃掉
local function stripCounter(entName)
    if not entName then return nil end
    return string.match(entName, "^(.-)%d%d%d%d%d%d$") or entName
end
ArrowArc.stripCounter = stripCounter

local candDev

-- 跨帧只留 id，要用的那一帧现解析。第一方惯例见 GameRulesUtils.lua:51：
--     if objId and not System.GetEntity(objId) then objId = nil end
-- 是 bind 调用、返回的是引擎那张既有脚本表，不分配 —— 逐帧调它不碰 3 KB 那条线。
-- pcall 直接收函数 + 参数，不许包匿名闭包
local function entOf(id)
    if id == nil then return nil end
    local f = System.GetEntity
    if not f then return nil end
    local ok, e = pcall(f, id)
    if ok and type(e) == "table" then return e end
    return nil
end
ArrowArc.entOf = entOf

-- 锁定整组作废。**位姿三元组必须跟着一起清** —— 留下 devDeg 就让 nearScan 的早退条件
-- 恒成立（和 solvePose 开头那条不变式是同一件事），换武器再也切不过去、还不报错。
-- 三个调用点：solvePose 解析不到实体、nearScan 连续扫空、入口的关卡卸载
local function releaseLock()
    W.entId, W.entName, W.wpnClass, W.lockVia = nil, "-", nil, nil
    W.boneName, W.enumTried, W.enumTick = nil, false, nil
    W.scanTried, W.scanTick = false, nil
    W.pos, W.fireDir, W.devDeg = nil, nil, nil
    W.ortho, W.det = nil, nil
end
ArrowArc.releaseLock = releaseLock

-- 实体对象没变不代表武器没变，引擎会复用实体对象。漏掉核名字就是类名还是旧的
-- nearScan 里两条早退分支都得叫它，一处都不能少
local function recheckClass(e)
    if not e or not e.GetName then return end
    local nm = e:GetName()
    if not nm or nm == W.entName then return end
    W.entName = tostring(nm)
    local cls = stripCounter(W.entName)
    if cls == W.wpnClass then return end
    W.wpnClass = cls
    W.boneName, W.enumTried, W.scanTried = nil, false, false
    resetDrawTracker()          -- 换了武器，上一把的"拉满"结论不能带过来
    recOf(cls)
    log(fmt("weapon changed to %s (class %s)", W.entName, tostring(cls)))
end

-- 连续扫空多少轮之后释放锁定。**要 2 不要 1**：一轮空就放的话，武器在球边缘晃出去
-- 一拍（或者引擎在换装那一瞬间没把它列出来）就会重锁一次 —— 重锁会清挂点、清拉弓
-- tracker，症状是稳稳瞄着的线毫无理由地闪一下。SCAN_EVERY=30，2 轮约 1 秒
local SCAN_EMPTY_MAX = 2
local emptyScans = 0

-- ═══ 手里那把：GetItemInHand -> WUID -> entity id ═════════════════════════════════════
--
-- 下面那个几何扫描分不清"我手里这把"和"3 m 内别人的弓"：NPC 手里的、比赛里旁边射手的、
-- 背上的、架子上的，只要朝向比我这把更贴视线就赢。Nexus 上报得最多的就是它（打鸟比赛 /
-- 围城里 NPC 先举弓，线跑到 NPC 身上）。aim.lua 的门 1 补不上：IsWeaponDrawn 是玩家的全局标志。
-- 缺的一直是 WUID -> entity id 那座桥（钉死事实 17），它其实就在 XGenAIModule 上：
--   * player.human:GetItemInHand(槽) 给 WUID（light userdata），武器在槽 1（859 条实机采样）
--   * XGenAIModule.GetEntityIdByWUID(wuid) 和 GetEntityByWUID 在 WHGame.dll 里挨着注册，
--     handler 查 WUID 注册表后取对象的 entity id、按 ScriptHandle 压栈 —— 和 entity.id 同型，
--     能直接拿去 GetEntity。第一方脚本没用过它，只有静态证据；GetEntityByWUID 第一方 5 处在用，
--     社区玩家也拿它 + GetItemInHand 实机跑通过。所以两条都接，前者不通就走后者
--
-- 判词决定扫不扫球。**fail-open 的方向是"退回旧的几何扫描"，不是"不出线"**：
--   hand   手里那把解析成了 MissileWeapon -> 锁它，不扫球
--   empty  两个槽都空                      -> 桥这一局验证过才算数：放锁，不扫球
--   other  手里有东西、解析成实体但不是远程武器（剑 / 火把）-> 同 empty
--   unres  手里有东西，WUID 却换不出实体    -> 桥在这把上不通，退回几何扫描
--   n/a    绑定缺失 / 抛错 / 冷却中        -> 退回几何扫描
-- ⚠️ empty / other 必须等 handProven（这一局真的解析出过一把 MissileWeapon）才当真：
-- 一个压根不工作的 GetItemInHand（某个版本永远报空手）否则会把整个 mod 静默关掉，
-- 而诊断上它和"手里确实没东西"一模一样
local HAND_SLOTS = { 1, 0 }     -- 槽 1 在前：实机武器只在槽 1，槽 0 在 859 条里全是 null
local HAND_RETRY = 300          -- tick，绑定缺失时的冷却，和 DRAWN_RETRY / WPN_DB_RETRY 同一套
local H_HAND, H_EMPTY, H_OTHER, H_UNRES, H_NA = "hand", "empty", "other", "unres", "n/a"
local handFailTick = nil
-- 已验证的桥连续报"手里没有远程武器"的轮数。放锁照 SCAN_EMPTY_MAX 要连续 2 轮，
-- 理由和扫空那条一样：一拍抖动就放、下一拍再锁 = 清挂点清 tracker = 线无故闪一下
local handMiss = 0
ArrowArc.handState  = "-"
ArrowArc.handProven = false

-- pcall 直接收具名函数。player / human / 方法任何一层缺失都表现为一次 error，出口只有一个
local function queryHand(slot)
    return player.human:GetItemInHand(slot)
end

local function wuidEntity(x, w)
    local f = x.GetEntityIdByWUID
    if type(f) == "function" then
        local ok, id = pcall(f, w)
        if ok and id ~= nil then
            local e = entOf(id)
            if e then return e end
        end
    end
    f = x.GetEntityByWUID
    if type(f) == "function" then
        local ok, e = pcall(f, w)
        if ok and type(e) == "table" and e.id ~= nil then return e end
    end
    return nil
end

-- 返回 (手里那把的实体表或 nil, 判词)。只在 nearScan 的扫描拍上跑，逐帧路径不碰它
local function handWeapon()
    if handFailTick and (ArrowArc.tickCount - handFailTick) < HAND_RETRY then return nil, H_NA end
    local x = XGenAIModule
    if type(x) ~= "table" then handFailTick = ArrowArc.tickCount; return nil, H_NA end
    local fw = Framework
    local valid = (type(fw) == "table") and fw.IsValidWUID or nil
    local unres, other = false, false
    for i = 1, #HAND_SLOTS do
        local ok, w = pcall(queryHand, HAND_SLOTS[i])
        if not ok then handFailTick = ArrowArc.tickCount; return nil, H_NA end
        -- 空手是 null 句柄而不是 nil（实机 userdata: 0000000000000000）。IsValidWUID 能问就问，
        -- 但**只认明确的 false**：它抛错或给个不认识的值时按"有东西"往下走，交给解析那一步判
        local live = (w ~= nil and w ~= false)
        if live and type(valid) == "function" then
            local okV, v = pcall(valid, w)
            if okV and v == false then live = false end
        end
        if live then
            local e = wuidEntity(x, w)
            if not e then
                unres = true
            elseif classOf(e) == "MissileWeapon" then
                handFailTick = nil
                return e, H_HAND
            else
                other = true
            end
        end
    end
    handFailTick = nil
    -- 一个槽换不出实体就不许下"手里没远程武器"的结论：那一槽里说不定就是
    if unres then return nil, H_UNRES end
    return nil, other and H_OTHER or H_EMPTY
end

-- 锁上一把新武器。两条来源（手里 / 几何扫描）共用，免得"新武器要重新找挂点、清拉弓 tracker"
-- 这几行漂成两份。日志只在类名或来源变了时打，同类武器之间换实体不刷屏
local function lockOn(e, bid, via, detail)
    local nm = tostring((e.GetName and e:GetName()) or bid or "?")
    local cls = stripCounter(nm)
    local changed = (cls ~= W.wpnClass)
    local viaChanged = (via ~= W.lockVia)
    W.entId, W.entName, W.wpnClass, W.lockVia = bid, nm, cls, via
    W.boneName, W.enumTried, W.scanTried = nil, false, false   -- 新武器要重新找挂点
    resetDrawTracker()
    if changed then recOf(cls) end
    if changed or viaChanged then
        log(fmt("locked weapon %s (class %s, %s)", nm, tostring(cls), detail))
    end
end

-- 背上背着的也是 MissileWeapon 实体、也在这 3 米球里，所以不能"取列表第一个"、
-- 更不能"锁上就再也不看"：带弓又带弩时会锁错，换武器后还永远切不过去
-- 判据是手里那把跟着视线走，取 -Z 与相机夹角最小的那个
local function nearScan()
    if not cam.valid then return end
    if (ArrowArc.tickCount % SCAN_EVERY) ~= 0 then return end
    -- 弹道调参（aps / PwrToEnergy）挂在这条**已经按 SCAN_EVERY 节流**的路径上：它和武器表
    -- 同属"跟平衡 mod 走的运行时数据"，这样既不新增每帧开销、也不新增一个 guard 键。
    -- ⚠️ 必须在下面那条"还在瞄准就不重扫"的早退**之前** —— 挂在它后面的话，端着弓一直
    -- 瞄着就永远不刷新，而"perk 中途学到"最可能发生的恰恰是两次瞄准之间
    stepTuning()

    -- 先问手里拿的是什么。⚠️ 同样必须排在"还在瞄准就不重扫"那条早退**之前**：锁错的时候
    -- 那把外来的弓 dev 一样小（它正是靠这个赢的），排在后面就永远换不回来
    local he, hs = handWeapon()
    ArrowArc.handState = hs
    if he then
        ArrowArc.handProven, handMiss, emptyScans = true, 0, 0
        local bid = he.id
        if W.entId == bid then
            W.lockVia = H_HAND          -- 几何扫描早先碰巧锁对了同一把，来源改记成手里
            recheckClass(he)
        else
            lockOn(he, bid, H_HAND, "in hand")
        end
        return
    end
    if ArrowArc.handProven and (hs == H_EMPTY or hs == H_OTHER) then
        -- 桥这一局验证过、手里确实没有远程武器：球里扫到的只可能是别人的、背上的、架子上的
        emptyScans = 0
        if W.entId then
            handMiss = handMiss + 1
            if handMiss >= SCAN_EMPTY_MAX then
                log("no missile weapon in hand for " .. handMiss .. " scans (" .. hs
                    .. "), releasing the lock on " .. ascii(W.entName))
                releaseLock()
                handMiss = 0
            end
        else
            handMiss = 0
        end
        return
    end
    handMiss = 0

    if not System.GetEntitiesInSphere then return end
    -- 当前这把确实指着视线方向 -> 就是手里那把，不用重扫
    if W.entId and W.pos and W.devDeg and W.devDeg < AIM_DEV_MAX then
        -- 这条早退**不查询**，所以它也必须把扫空计数清零。不清的话 SCAN_EMPTY_MAX
        -- 就不是"连续"而是"累计"：空一轮 -> 中间正常瞄准任意久 -> 又空一轮 = 2 -> 放锁，
        -- 正好是这个阈值本来要防的那种闪断。而且瞄得越久越容易凑够，越像随机故障
        emptyScans = 0
        recheckClass(entOf(W.entId))
        return
    end

    local ok, list = pcall(System.GetEntitiesInSphere, cam.pos, SCAN_R)
    -- 查询本身失败 = "没看成"，不是"周围没有" —— 不许计进扫空，否则物理查询抖一下
    -- 就把好端端的锁定给放了
    if not ok or type(list) ~= "table" then return end

    local best, bestDev, firstAny
    for i = 1, #list do
        local e = list[i]
        if classOf(e) == "MissileWeapon" then
            if not firstAny then firstAny = e end
            local dev = candDev(e)
            if dev and ((not bestDev) or dev < bestDev) then best, bestDev = e, dev end
        end
    end

    -- 扫空了：周围一把远程武器都没有，手里那把不可能还在。以前这里直接 return，
    -- 于是 entId / 姿态 / 类名会一直挂着 —— 那正是"跨帧持有实体、扫空时从不释放"
    -- 这个坏写法的另一半。释放掉之后 HUD 和 aa_status 也不会再报一把早就没了的武器
    if not firstAny then
        emptyScans = emptyScans + 1
        if W.entId and emptyScans >= SCAN_EMPTY_MAX then
            log("no missile weapon in range for " .. emptyScans
                .. " scans, releasing the lock on " .. ascii(W.entName))
            releaseLock()
        end
        return
    end
    emptyScans = 0

    -- candDev 只认三个已知骨骼名，异形骨架上它全返回 nil，这时退回"取第一个"，
    -- 交给 solvePose 的枚举兜底去认。条件不能只写 not W.entId：那样"已锁定一把但这把
    -- 出不了姿态"就是死局，谁都换不掉它，而 W.pos 为 nil 正是这个判据
    if not best and (not W.entId or not W.pos) then best = firstAny end
    if not best then return end
    -- 只存 id。引擎实体表一定带 id（第一方脚本到处在用 entity.id），真没有的话
    -- 锁不住也不能瞎存一个 nil，跳过它、下一轮再说
    local bid = best.id
    if bid == nil then return end
    if W.entId == bid then recheckClass(best); return end
    lockOn(best, bid, "scan", fmt("deviation %.1f deg", bestDev or -1))
end
ArrowArc.nearScan = nearScan

-- GetBonePos 的签名各版本不一致，试一遍记住哪个能用。每帧都跑，别写成"闭包表 + 遍历"，
-- 那样每次调用会造 1 张表 + 3 个闭包
local function okVec(r)
    return type(r) == "table" and type(r.x) == "number"
       and (r.x ~= 0 or r.y ~= 0 or r.z ~= 0)
end

local function tryBone(f, ent, form, bone)
    local ok, r
    if form == 1 then ok, r = pcall(f, ent, bone)
    elseif form == 2 then ok, r = pcall(f, ent, 0, bone)
    else                ok, r = pcall(f, ent, 1, bone) end
    if ok and okVec(r) then return r end
    return nil
end

local function callBonePos(ent, bone, known)
    local f = ent.GetBonePos
    if not f then return nil, nil end
    if known then
        local r = tryBone(f, ent, known, bone)
        if r then return r, known end
    end
    for i = 1, 3 do
        local r = tryBone(f, ent, i, bone)
        if r then return r, i end
    end
    return nil, nil
end

-- 枚举全部骨骼名找带 arrow / arw 的。pcall 必须直接收函数 + 参数，
-- 写成 pcall(function() ... end) 会一趟造 128 个闭包
local function findBoneByEnum(e)
    local f = e.GetBoneNameFromTable
    if not f then return nil end
    for i = 0, 63 do
        local ok, nm = pcall(f, e, i)
        if not ok then
            ok, nm = pcall(f, e, 0, i)
        end
        if ok and type(nm) == "string" and #nm > 0 then
            local low = string.lower(nm)
            if string.find(low, "arrow", 1, true) or string.find(low, "arw", 1, true) then
                log("bone enumeration fallback matched: " .. nm)
                return nm
            end
        end
    end
    return nil
end

-- 发射方向：GetBoneLocal(v) = normalize(M^T*v)，三个探针拿到 M 的三行，方向 = -column2
-- 返回值被逐次归一化，所以模长自检是空的，只有正交性 + 行列式有效
-- 入口有 sqrt(x^2+y^2) <= 1e-5 的退化门，只能传纯轴向探针，别传任意方向的向量

local axisIn  = { { x = 1, y = 0, z = 0 }, { x = 0, y = 1, z = 0 }, { x = 0, y = 0, z = 1 } }
local axisOut = { { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 } }
local AX = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
local rowBuf = { { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 } }
local SENTINEL = 1e30
local LOCAL_FORMS = { "name+vec", "name+vec+out", "slot0+name+vec" }

-- 返回值可能是新表 / 写进 out / 原地改写入参，三种都要接住
local function callLocalOnce(ent, form, bone, vin, vout, ax, ay, az)
    local f = ent.GetBoneLocal
    if not f then return nil, "no GetBoneLocal" end
    vout.x, vout.y, vout.z = SENTINEL, SENTINEL, SENTINEL
    local ok, r
    if form == "name+vec" then          ok, r = pcall(f, ent, bone, vin)
    elseif form == "name+vec+out" then  ok, r = pcall(f, ent, bone, vin, vout)
    elseif form == "slot0+name+vec" then ok, r = pcall(f, ent, 0, bone, vin)
    else return nil, "unknown form" end
    if not ok then return nil, tostring(r) end
    if type(r) == "table" and type(r.x) == "number" then return r end
    if vout.x ~= SENTINEL then return vout end
    if vin.x ~= ax or vin.y ~= ay or vin.z ~= az then return vin end
    return nil, "no output (ret=" .. type(r) .. ")"
end

-- 甄别候选武器用：只算这把的 -Z 与相机夹角，不碰 W 的任何状态
local scanIn  = { x = 0, y = 0, z = 0 }
local scanOut = { x = 0, y = 0, z = 0 }

candDev = function(e)
    if type(e.GetBoneLocal) ~= "function" or type(e.GetBonePos) ~= "function" then return nil end
    local bone
    for i = 1, #ARROW_BONES do
        if callBonePos(e, ARROW_BONES[i], W.posForm) then bone = ARROW_BONES[i]; break end
    end
    if not bone then return nil end

    local z0, z1, z2
    for i = 1, 3 do
        local ax, ay, az = AX[i][1], AX[i][2], AX[i][3]
        local got
        if W.localForm then
            scanIn.x, scanIn.y, scanIn.z = ax, ay, az
            got = callLocalOnce(e, W.localForm, bone, scanIn, scanOut, ax, ay, az)
        else
            for fi = 1, #LOCAL_FORMS do
                scanIn.x, scanIn.y, scanIn.z = ax, ay, az
                got = callLocalOnce(e, LOCAL_FORMS[fi], bone, scanIn, scanOut, ax, ay, az)
                if got then break end
            end
        end
        if not got then return nil end
        if i == 1 then z0 = got.z elseif i == 2 then z1 = got.z else z2 = got.z end
    end
    return angleDeg(-z0, -z1, -z2, cam.fwd.x, cam.fwd.y, cam.fwd.z)
end

local function solvePose()
    -- 不变式：本函数返回 false 时 pos / fireDir / devDeg 必须同时是 nil。漏掉 devDeg 就
    -- 留下"取到挂点但重建失败"的半成品状态，nearScan 的早退条件恒成立、全量扫描再也不跑、
    -- 换武器永远切不过去，还不报错，只有 guard 计数在涨
    W.pos, W.fireDir, W.devDeg = nil, nil, nil

    -- 每帧现解析。锁定的实体可能在这一帧之前就被引擎销毁了（菜单开关正是 spawn/despawn
    -- 的窗口），那时 GetEntity 给 nil —— 整组锁定当场作废，绝不能拿一张作废的表继续调骨骼
    if W.entId == nil then W.lastErr = "no weapon entity"; return false end
    local e = entOf(W.entId)
    if not e then
        releaseLock()
        W.lastErr = "weapon entity is gone"
        return false
    end
    if type(e.GetBoneLocal) ~= "function" then
        W.lastErr = "GetBoneLocal MISSING"; return false
    end

    -- scanTried 只在失败时置起，所以第一次进来和每次换武器都是立刻全量重试
    if not W.boneName and W.scanTried and W.scanTick
       and (ArrowArc.tickCount - W.scanTick) >= BONE_SCAN_COOLDOWN then
        W.scanTried = false
    end
    if not W.boneName and not W.scanTried then
        for i = 1, #ARROW_BONES do
            local p, form = callBonePos(e, ARROW_BONES[i], W.posForm)
            if p then W.boneName, W.posForm = ARROW_BONES[i], form; break end
        end
        -- 枚举兜底一趟上百次调用而"全落空"是持续状态，不能每帧重来；但也不能只试一次
        -- 就永久放弃 —— GetBonePos 一次瞬时失败会把 boneName 作废，永久上闩就等于
        -- 那一下直接杀死这把武器的预测线。所以按 tick 冷却重试
        if not W.boneName then
            if W.enumTried and W.enumTick
               and (ArrowArc.tickCount - W.enumTick) >= ENUM_COOLDOWN then
                W.enumTried = false
            end
            if not W.enumTried then
                W.enumTried, W.enumTick = true, ArrowArc.tickCount
                W.boneName = findBoneByEnum(e)
            end
        end
        if W.boneName then
            W.scanTried = false             -- 找到了就撤闩，下次瞬时失败仍然立刻重试
            W.isBow = BONE_IS_BOW[W.boneName] or false
            log(fmt("attachment bone = %s (%s)", W.boneName, W.isBow and "bow" or "xbow/gun"))
        else
            W.scanTried, W.scanTick = true, ArrowArc.tickCount
        end
    end
    if not W.boneName then W.lastErr = "no arrow bone matched"; return false end

    local pos, pform = callBonePos(e, W.boneName, W.posForm)
    if not pos then
        W.boneName = nil
        W.lastErr = "GetBonePos failed"
        return false
    end
    W.posForm = pform
    -- 先落进池位但不写 W.pos，见开头那条不变式
    local pv = SV(1, pos.x, pos.y, pos.z)

    for i = 1, 3 do
        local ax, ay, az = AX[i][1], AX[i][2], AX[i][3]
        axisIn[i].x, axisIn[i].y, axisIn[i].z = ax, ay, az
        local got, err
        if W.localForm then
            got, err = callLocalOnce(e, W.localForm, W.boneName, axisIn[i], axisOut[i], ax, ay, az)
        else
            for fi = 1, #LOCAL_FORMS do
                axisIn[i].x, axisIn[i].y, axisIn[i].z = ax, ay, az
                got, err = callLocalOnce(e, LOCAL_FORMS[fi], W.boneName, axisIn[i], axisOut[i], ax, ay, az)
                if got then
                    W.localForm = LOCAL_FORMS[fi]
                    log("GetBoneLocal call form: " .. LOCAL_FORMS[fi])
                    break
                end
            end
        end
        if not got then
            W.lastErr = "GetBoneLocal[" .. i .. "] " .. ascii(err)
            return false
        end
        -- 返回的可能就是 axisIn/axisOut，下一轮会被覆写，先拷出来
        local b = rowBuf[i]
        b.x, b.y, b.z = got.x, got.y, got.z
    end

    local r0, r1, r2 = rowBuf[1], rowBuf[2], rowBuf[3]

    local d01 = abs(r0.x * r1.x + r0.y * r1.y + r0.z * r1.z)
    local d02 = abs(r0.x * r2.x + r0.y * r2.y + r0.z * r2.z)
    local d12 = abs(r1.x * r2.x + r1.y * r2.y + r1.z * r2.z)
    W.ortho = (d01 > d02) and ((d01 > d12) and d01 or d12) or ((d02 > d12) and d02 or d12)

    local cx = r1.y * r2.z - r1.z * r2.y
    local cy = r1.z * r2.x - r1.x * r2.z
    local cz = r1.x * r2.y - r1.y * r2.x
    W.det = r0.x * cx + r0.y * cy + r0.z * cz

    if W.ortho > 1e-2 or abs(W.det - 1.0) > 1e-2 then
        W.lastErr = fmt("rebuild failed ortho=%.2e det=%.4f", W.ortho, W.det)
        return false
    end

    local dir = SV(2, -r0.z, -r1.z, -r2.z)      -- -column2
    local dev = angleDeg(dir.x, dir.y, dir.z, cam.fwd.x, cam.fwd.y, cam.fwd.z)
    if not dev then
        W.lastErr = "fireDir degenerate: no angle"
        return false
    end
    W.pos, W.fireDir, W.devDeg = pv, dir, dev
    W.lastErr = nil
    return true
end
ArrowArc.solvePose = solvePose
