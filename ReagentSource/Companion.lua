-- (1.13.0) 아제로스 비서 코어(AzerothCompanion)에 "연결"만 합니다.
--   · 코어가 없으면 아무것도 하지 않습니다. 이 애드온은 지금처럼 혼자 동작합니다.
--   · 코어가 있으면: 모듈 "ReagentSource"(옵션) 등록, /비서 상태 줄, 서비스 "ReagentSource"(= ReagentSourceAPI)
--   · 모듈 끔 = 코어 연결만 끔입니다. 애드온 기능은 그대로입니다. 다른 파일은 RS.companionOn으로 확인합니다.
--   · 코어는 PLAYER_LOGIN 때 찾습니다(로드 순서에 기대지 않음). 새 전역·새 저장 칸은 만들지 않습니다.
--   · RS.On은 이벤트마다 처리기를 하나만 두므로(Collector가 PLAYER_LOGIN을 씀) 자기 프레임을 씁니다.
local ADDON, ns = ...
local RS = ns.RS
if not RS then return end

local format, pairs, type, pcall, tostring = string.format, pairs, type, pcall, tostring

local MODULE_ID = "ReagentSource"
RS.companionOn = false

-- 코어 공개 표 (없거나 쓸 수 없으면 nil)
local function core()
    local ac = rawget(_G, "AzerothCompanion")
    if type(ac) ~= "table" or type(ac.version) ~= "number" or ac.version < 1 then return nil end
    if type(ac.RegisterModule) ~= "function" then return nil end
    return ac
end
RS.CompanionCore = core

local function count(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end

local function version()
    local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    local ok, v = pcall(f or function() end, ADDON, "Version")
    return ok and type(v) == "string" and v or "?"
end

-- /비서 상태 줄
local function statusLines()
    local db = RS.db
    if type(db) ~= "table" then return nil end
    local lines = {}
    lines[1] = format("재료 획득처 %s: 직접 모은 판매 기록 %d개 · 드랍 기록 %d개%s", version(),
        count(db.vendors), count(db.drops), RS.companionOn and "" or " (비서 연결 끔)")
    local g = db.activeGuide
    if type(g) == "table" and type(g.e) == "table" and type(g.e.name) == "string" then
        lines[2] = "  길 안내 중: " .. g.e.name
    end
    return lines
end

local function connect()
    local ac = core()
    if not ac then return end
    pcall(ac.RegisterModule, MODULE_ID, {
        title = "재료 획득처",
        kind = "option",
        onEnable = function() RS.companionOn = true end,
        onDisable = function() RS.companionOn = false end,
    })
    if type(ac.AddStatus) == "function" then pcall(ac.AddStatus, MODULE_ID, statusLines, 70) end
    local api = rawget(_G, "ReagentSourceAPI")
    if type(ac.Provide) == "function" and type(api) == "table" then pcall(ac.Provide, MODULE_ID, api) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local ok, err = pcall(connect)
    if not ok and RS.Print then RS.Print("비서 연결 중 오류: " .. tostring(err)) end
end)

-- 시험용
RS.CompanionStatus = statusLines
