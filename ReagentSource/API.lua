-- (1.12.5) 다른 상수팩 애드온이 읽는 공개 함수 ReagentSourceAPI (읽기 전용)
-- 아제로스 비서 제작 비서가 "부족한 재료를 어디서 구하는지"를 보여 주려고 만들었습니다.
-- 규칙: 내부 표(ns)를 그대로 넘기지 않고 항상 복사본을 돌려줍니다. 받는 쪽이 고쳐도 이 애드온은 바뀌지 않습니다.
--       호출하는 쪽은 rawget(_G, "ReagentSourceAPI")로 찾고, version을 확인한 뒤 pcall로 부릅니다.
-- 함수
--   API.version            = 1 (함수나 결과 모양이 바뀌면 올림. 칸을 더하는 것만으로는 올리지 않음)
--   API.Sources(아이템번호) → { vendors = {...}, drops = {...}, etc = {...} } 또는 nil(획득처 없음)
--       각 줄 = { name, zone, uiMap, x, y, npc, chance, method, obj, quest, giver, noLoc }
--         x, y 는 0~100 (지도 좌표). 위치를 모르면 x, y, uiMap 이 없음(noLoc = true인 것도 있음)
--         vendors = 판매 NPC, drops = 드랍 몬스터(chance = 드랍률 %), etc = 채집·낚시·아이템 열기·퀘스트 보상(method = 방법 이름)
--       "획득처 전체 보기" 창과 같은 목록입니다(아이템 분류와 상관없이, 지금 위치에서 가까운 순, 다른 진영 상인은 뺌).
local _, ns = ...
local RS = ns.RS
if not RS then return end

local API = { version = 1 }

local function copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = copy(v) end
    return o
end

local FIELDS = { "name", "zone", "uiMap", "x", "y", "npc", "chance", "method", "obj", "quest", "giver", "noLoc" }

local function rows(list)
    local out = {}
    for _, e in ipairs(list or {}) do
        if type(e) == "table" then
            local r = {}
            for _, k in ipairs(FIELDS) do r[k] = copy(e[k]) end
            out[#out + 1] = r
        end
    end
    return out
end

function API.Sources(itemID)
    itemID = tonumber(itemID)
    if not itemID or not RS.GetSources then return nil end
    local ok, src = pcall(RS.GetSources, itemID, true)
    if not ok or type(src) ~= "table" then return nil end
    return { vendors = rows(src.vendors), drops = rows(src.drops), etc = rows(src.etc) }
end

ReagentSourceAPI = API
