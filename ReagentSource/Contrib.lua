-- ReagentSource Contrib: 내가 새로 수집한 데이터(애드온에 아직 없는 것)를 센다. 센 목록은 Sync.lua가 파티/길드 자동 공유에 쓴다.
--   (1.20.0) 저장 파일을 직접 보내던 시절의 안내 창·빨간 ! 아이콘·알림은 없앴다.
--
-- "새 데이터"로 세는 것 (애드온에 들어 있는 자료 = ExternalData + CommunityData + Data.lua 와 비교)
--   · 판매: 자료에 없는 [아이템 ↔ 상인] 조합
--   · 드랍: 자료에 없는 [아이템 ↔ 몬스터] 조합
--   · 이름: 자료의 한글 이름이 없거나 다른 NPC / 채집물 / 퀘스트 이름
--   · 적대 상인: 자료에 없는 "이 진영에 적대적인 상인" 기록
-- 취합된 새 버전을 설치하면, 그 안에 들어간 데이터는 자동으로 "새 데이터"에서 빠진다.
local _, ns = ...
local RS = ns.RS

local pairs, ipairs = pairs, ipairs

---------------------------------------------------------------------------
-- 애드온에 이미 들어 있는 자료 색인 (한 번만 만든다)
---------------------------------------------------------------------------
local shippedV, shippedD
local function hasNpc(list, npcID)
    for _, e in pairs(list or {}) do if type(e) == "table" and e.npc == npcID then return true end end
end

local function buildIndex()
    shippedV, shippedD = {}, {}
    local E = ns.ExternalData
    if E then
        for item, npcs in pairs(E.vendors) do
            local t = {}
            for _, n in ipairs(npcs) do t[n] = true end
            shippedV[item] = t
        end
        for item, l in pairs(E.drops) do
            local t = {}
            for i = 1, #l, 2 do t[l[i]] = true end
            shippedD[item] = t
        end
    end
end

local function shippedVendor(item, npcID)
    if shippedV[item] and shippedV[item][npcID] then return true end
    local cm, st = ns.CommunityData or {}, ns.StaticData or {}
    return hasNpc(cm.vendors and cm.vendors[item], npcID) or hasNpc(st.vendors and st.vendors[item], npcID)
end

local function shippedDrop(item, npcID)
    if shippedD[item] and shippedD[item][npcID] then return true end
    local cm, st = ns.CommunityData or {}, ns.StaticData or {}
    return hasNpc(cm.drops and cm.drops[item], npcID) or hasNpc(st.drops and st.drops[item], npcID)
end

-- 공유(Sync.lua)용: 이 키의 데이터가 이미 애드온 자료나 내 기록에 있는지
function RS.HasKey(key)
    if not shippedV then buildIndex() end
    local kind, a, b = key:match("^(%a):(%d+):?(%d*)$")
    a, b = tonumber(a), tonumber(b)
    if not kind or not a then return true end
    local db, cm, E = RS.db, ns.CommunityData or {}, ns.ExternalData or {}
    if kind == "v" then
        if shippedVendor(a, b) then return true end
        for _, e in pairs(db.vendors[a] or {}) do if e.npc == b then return true end end
    elseif kind == "d" then
        if shippedDrop(a, b) then return true end
        for _, e in pairs(db.drops[a] or {}) do if e.npc == b then return true end end
    elseif kind == "n" then
        return db.npcNames[a] ~= nil or (cm.npcNames and cm.npcNames[a]) ~= nil
    elseif kind == "o" then
        return db.objNames[a] ~= nil or (cm.objNames and cm.objNames[a]) ~= nil
    elseif kind == "q" then
        return db.questNames[a] ~= nil or (cm.questNames and cm.questNames[a]) ~= nil
    elseif kind == "h" then
        local n = E.npc and E.npc[a]
        return db.hostileNPC[a] ~= nil or (cm.hostile and cm.hostile[a]) ~= nil or (n and n[3]) ~= nil
    elseif kind == "p" then
        return not (RS.NpcSpots and b) or RS.NpcSpots.HasKey(a, b)
    end
    return false
end

---------------------------------------------------------------------------
-- 새 데이터 세기
---------------------------------------------------------------------------
-- includeReceived: 파티/길드원에게서 받은 데이터(rx)까지 포함할지 (공유용 목록). 기본은 내가 직접 모은 것만
function RS.CountContributions(includeReceived)
    if not RS.db then return 0, {} end
    local rx = RS.db.rx or {}
    local function mine(kind, id) return includeReceived or not (rx[kind] and rx[kind][id]) end
    if not shippedV then buildIndex() end
    local E, cm = ns.ExternalData or {}, ns.CommunityData or {}
    local keys = {}
    local c = { vendor = 0, drop = 0, name = 0, hostile = 0, npc = 0 }

    for item, list in pairs(RS.db.vendors) do
        for _, e in pairs(list) do
            if e.npc and (includeReceived or not e.rx) and not shippedVendor(item, e.npc) then
                keys["v:" .. item .. ":" .. e.npc] = true; c.vendor = c.vendor + 1
            end
        end
    end
    for item, list in pairs(RS.db.drops) do
        for _, e in pairs(list) do
            if e.npc and (includeReceived or not e.rx) and not shippedDrop(item, e.npc) then
                keys["d:" .. item .. ":" .. e.npc] = true; c.drop = c.drop + 1
            end
        end
    end
    local npcs = E.npc or {}
    local korean = (GetLocale and GetLocale() == "koKR")
    for id, name in pairs(korean and RS.db.npcNames or {}) do
        local n = npcs[id]
        local shipped = (cm.npcNames and cm.npcNames[id]) or (n and n[2])
        if n and shipped ~= name and mine("n", id) then keys["n:" .. id] = true; c.name = c.name + 1 end
    end
    for id, name in pairs(korean and RS.db.objNames or {}) do
        local shipped = (cm.objNames and cm.objNames[id]) or (E.oname and E.oname[id])
        local shippedKo = type(shipped) == "string" and shipped:find("[\234-\237]")
        if not shippedKo and shipped ~= name and mine("o", id) then
            keys["o:" .. id] = true; c.name = c.name + 1
        end
    end
    for id, name in pairs(korean and RS.db.questNames or {}) do
        if (cm.questNames and cm.questNames[id]) ~= name and mine("q", id) then keys["q:" .. id] = true; c.name = c.name + 1 end
    end
    for id, f in pairs(RS.db.hostileNPC) do
        local n = npcs[id]
        if not (cm.hostile and cm.hostile[id] == f) and not (n and n[3] == f) and mine("h", id) then
            keys["h:" .. id] = true; c.hostile = c.hostile + 1
        end
    end
    -- NPC 위치 (1.11.0, NpcSpots.lua)
    if RS.NpcSpots then c.npc = RS.NpcSpots.Contributions(keys, includeReceived) end
    local total = c.vendor + c.drop + c.name + c.hostile + c.npc
    return total, c, keys
end

---------------------------------------------------------------------------
-- 저장 파일에 남기는 정보
---------------------------------------------------------------------------
-- 누구의 데이터인지 파일 안에 기록 (취합할 때 같은 사람 파일은 최신 것만 쓰기 위해)
local logoutFrame = CreateFrame("Frame")
logoutFrame:RegisterEvent("PLAYER_LOGOUT")
logoutFrame:SetScript("OnEvent", function()
    if RS.db then RS.db.savedAt = time() end
end)

local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("PLAYER_LOGIN")
loginFrame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if RS.db then
        local name, realm = UnitName("player"), GetRealmName and GetRealmName()
        if name then RS.db.contributor = name .. (realm and realm ~= "" and ("-" .. realm) or "") end
    end
end)
