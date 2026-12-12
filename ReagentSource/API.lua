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
--   (1.21.0, 칸만 더함 = version 그대로 1. 부르는 쪽은 함수가 있는지 확인하고 pcall)
--   API.Enabled()          → true(켜짐) / false(아제로스 비서에서 모듈을 꺼 둠)
--   API.Open(아이템번호)     → true. 획득처 전체 보기(메인 창을 쓰면 [제작] › [재료 획득처] 페이지, 아니면 예전 창). F12와 같은 일
--   API.Guide(아이템번호)    → true, 획득처 이름 / false, 이유. 지도 위치가 있는 가장 가까운 획득처(판매 > 드랍 > 기타 순)로 길 안내
--   API.KeyName()          → 획득처 단축키 이름(예: "F12") 또는 nil
--   API.VendorPrice(아이템번호) → 묶음 값(코퍼), 묶음 개수, 출처("seen" 상인 창에서 봄 / "table" 기본 값) 또는 nil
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

function API.Enabled()
    return not (RS.IsOff and RS.IsOff())
end

function API.Open(itemID)
    itemID = tonumber(itemID)
    if not itemID or not RS.ShowPopup or not API.Enabled() then return false end
    RS.ShowPopup(itemID)
    return true
end

-- 지도 위치가 있는 첫 획득처(각 목록은 이미 가까운 순): 판매 > 드랍 > 기타
local function nearest(src)
    for _, k in ipairs({ "vendors", "drops", "etc" }) do
        for _, e in ipairs(src[k] or {}) do
            if type(e) == "table" and e.uiMap and e.x and e.y and not e.noLoc then return e, k == "vendors" end
        end
    end
end

function API.Guide(itemID)
    itemID = tonumber(itemID)
    if not itemID or not RS.GetSources or not RS.Navigate then return false, "없음" end
    if not API.Enabled() then return false, "꺼짐" end
    local ok, src = pcall(RS.GetSources, itemID, true)
    if not ok or type(src) ~= "table" then return false, "획득처 없음" end
    local e, isVendor = nearest(src)
    if not e then return false, "위치 정보 없음" end
    local name = RS.GetItemInfo and RS.GetItemInfo(itemID) or nil
    RS.Navigate(e, name, isVendor)
    return true, e.name
end

function API.KeyName()
    return RS.PopupKeyName and RS.PopupKeyName() or nil
end

function API.VendorPrice(itemID)
    itemID = tonumber(itemID)
    if not itemID or not RS.GetVendorPrice then return nil end
    return RS.GetVendorPrice(itemID)
end

ReagentSourceAPI = API
