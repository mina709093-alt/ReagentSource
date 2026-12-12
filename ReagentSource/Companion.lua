-- (1.13.0) 아제로스 비서 코어(AzerothCompanion)에 "연결"만 합니다.
--   · 코어가 없으면 아무것도 하지 않습니다. 이 애드온은 지금처럼 혼자 동작합니다.
--   · 코어가 있으면: 모듈 "ReagentSource"(옵션) 등록, /비서 상태 줄, 서비스 "ReagentSource"(= ReagentSourceAPI)
--   · (1.13.2) 모듈 끔 = 이 애드온 기능도 쉼(툴팁·F12·장소 검색·길 안내·기록·공유·명령). 다른 파일은 RS.IsOff()로 확인합니다.
--     코어가 없으면 끌 방법이 없으니 항상 켜져 있습니다. 공개 함수(ReagentSourceAPI)는 꺼져도 그대로 둡니다(제작 비서가 읽음).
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
        count(db.vendors), count(db.drops), RS.IsOff() and " (꺼짐: 기능 쉬는 중)" or "")
    local g = db.activeGuide
    if type(g) == "table" and type(g.e) == "table" and type(g.e.name) == "string" then
        lines[2] = "  길 안내 중: " .. g.e.name
    end
    return lines
end

-- (1.13.2) 켬·끔 바꾸기: 끄면 열린 창·안내를 닫고 단축키를 풂, 켜면 단축키를 다시 걺
local function setOff(off)
    RS.companionOn = not off
    local was = RS.companionOff == true
    RS.companionOff = off and true or nil
    if was == off then return end
    if RS.OnOffChanged then RS.OnOffChanged(off) end
end
RS.CompanionSetOff = setOff -- 시험용

local function connect()
    local ac = core()
    if not ac then return end
    pcall(ac.RegisterModule, MODULE_ID, {
        title = "재료 획득처",
        kind = "option",
        onEnable = function() setOff(false) end,
        onDisable = function() setOff(true) end,
    })
    -- 코어는 접속 때 꺼진 모듈의 onDisable을 부르지 않으므로 여기서 직접 확인
    if type(ac.IsEnabled) == "function" then
        local okE, on = pcall(ac.IsEnabled, MODULE_ID)
        if okE and on == false then setOff(true) end
    end
    if type(ac.AddStatus) == "function" then pcall(ac.AddStatus, MODULE_ID, statusLines, 70) end
    local api = rawget(_G, "ReagentSourceAPI")
    if type(ac.Provide) == "function" and type(api) == "table" then pcall(ac.Provide, MODULE_ID, api) end
    -- (1.14.0) 통합 메인 창 2단계(코어 0.4.1+): 획득처 창을 메인 창 제작 › 재료 획득처 페이지 안에 띄움.
    --   단축키·Shift+클릭 등 여는 방법은 그대로이고, 창이 열리면 코어가 메인 창의 그 페이지로 옮겨 붙입니다.
    --   제목 줄(아이템 이름)은 내용이라 올리지 않습니다(top 0). 예전 창 스위치면 예전처럼 따로 뜸.
    -- (1.16.0) 코어 공통 페이지 틀(Kit, 코어 0.5.0+)이 있으면 예전 창을 붙이지 않고 카드 페이지로 그림(KitPage.lua)
    if RS.KitPage and RS.KitPage.KitOf(ac) then
        RS.KitPage.Register(ac)
    elseif type(ac.EmbedWindow) == "function" then
        pcall(ac.EmbedWindow, {
            cat = "craft", id = "source", title = "재료 획득처", order = 50, module = MODULE_ID,
            frame = "ReagentSourcePopup", top = 0,
            -- (1.15.0) 440폭 창을 가운데·배율로 띄우지 않고 페이지 전체에 폄(코어 0.4.4). 창 바탕·테두리는 숨겨 통합 창 바탕을 씀
            fit = false,
            chrome = function(f)
                return { type(ac.BackdropChrome) == "function" and ac.BackdropChrome(f) or nil }
            end,
            open = function() if RS.lastPopupItem and RS.ShowPopup then RS.ShowPopup(RS.lastPopupItem) end end,
            wrap = { { RS, "ShowPopup" } },
            note = "재료에 마우스를 올리고 단축키(기본 F12)를 누르면 여기에 그 재료의 획득처가 나옵니다.",
        })
    end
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
