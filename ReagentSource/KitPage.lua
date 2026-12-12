-- (1.16.0) 제작 › 재료 획득처 = 아제로스 비서 코어 공통 페이지 틀(AzerothCompanion.Get("Kit"), 코어 0.5.0+) 카드 페이지
--   코어가 있고 Kit가 있으면 Companion.lua가 예전 창을 붙이는(EmbedWindow) 대신 RS.KitRegister(ac)를 부릅니다.
--   위 숫자 칸(재료·판매·드랍), 도구줄 알약 [NPC 판매][몬스터 드랍][ETC], 왼쪽 획득처 목록(가까운 순), 오른쪽 자세히(위치·좌표·
--   거리·확률, [길 안내]). 단축키(F12)·Shift+클릭 등 여는 방법은 그대로이고, 메인 창을 쓰는 중이면 이 페이지로 엽니다.
--   메인 창을 안 쓰면(예전 창 스위치) 예전 획득처 창이 그대로 뜹니다. 새 전역·저장 칸은 만들지 않습니다.
local _, ns = ...
local RS = ns.RS
if not RS then return end

local format, floor, sqrt = string.format, math.floor, math.sqrt
local KP = {}
RS.KitPage = KP

local TAB_LABEL = { vendors = "NPC 판매", drops = "몬스터 드랍", etc = "ETC" }

local function kitOf(ac)
    if type(ac) ~= "table" or type(ac.Get) ~= "function" or type(ac.RegisterPage) ~= "function" then return nil end
    local ok, k = pcall(ac.Get, "Kit")
    return ok and type(k) == "table" and k or nil
end
KP.KitOf = kitOf

-- 메인 창 안에 페이지로 띄우는 중인지(코어가 있고 예전 창 스위치가 꺼짐)
function KP.Native()
    local ac = KP.ac
    if not (ac and kitOf(ac)) then return false end
    local ok, on = pcall(ac.UsesMainWindow)
    return ok and on == true
end

local function distText(e)
    if e.dist and e.dist < 1e11 then
        local y = sqrt(e.dist)
        if y >= 1000 then return format("약 %.1fkm", y * 0.9144 / 1000) end
        return format("약 %d야드", floor(y + 0.5))
    end
    return nil
end
KP.DistText = distText

-- 지금 재료의 획득처를 새로 계산(지금 위치 기준)
local function load(pg)
    local id = RS.lastPopupItem
    pg.item = id
    pg.src, pg.name, pg.link = nil, nil, nil
    if not id then return end
    local src = RS.GetSources(id, true)
    local name, link = RS.GetItemInfo(id)
    pg.name, pg.link = name, link
    pg.src = src or { vendors = {}, drops = {}, etc = {}, unknown = true }
    if not pg.tab or not pg.src[pg.tab] or (#pg.src[pg.tab] == 0 and not (pg.tab == "etc" and pg.src.unknown)) then
        pg.tab = (#pg.src.vendors > 0 and "vendors") or (#pg.src.drops > 0 and "drops") or "etc"
    end
end

local function build(parent, pg)
    local K = kitOf(KP.ac)
    pg.P = K.ListDetail(parent, { toolbar = true, stats = 3, listTitle = "획득처 (가까운 순)", detailTitle = "자세히", ratio = 0.56,
        list = { twoLine = true, rightW = 100, empty = "",
            onSelect = function(it) pg.sel = it.key; KP.Draw(pg, true) end } })
end

function KP.Draw(pg, keepOff, reload)
    local s = KP.ac.Get("Skin")
    local T = s and s.T or {}
    if reload or pg.item ~= RS.lastPopupItem then load(pg) end
    local src = pg.src
    local st = pg.P.stats
    if not src then
        st:Set(1, "재료", "-", "재료에 마우스를 올리고 단축키", T.muted)
        st:Set(2, "NPC 판매", "-", "", T.muted)
        st:Set(3, "몬스터 드랍", "-", "", T.muted)
        pg.P.toolbar:SetPills({}, nil, nil)
        pg.P.list:SetEmpty("")
        pg.P.list:SetItems({}, keepOff)
        local key = RS.PopupKeyName and RS.PopupKeyName()
        pg.P.detail:ShowItem({ empty = format("재료에 마우스를 올리고 단축키(%s)를 누르면 여기에 그 재료의 획득처가 나옵니다.", key or "F12") })
        pg.count = 0
        return
    end
    st:Set(1, "재료", pg.name or ("아이템 " .. tostring(pg.item)), "마지막으로 본 재료", T.text)
    st:Set(2, "NPC 판매", tostring(#src.vendors), #src.vendors > 0 and "가까운 순" or "없음", #src.vendors > 0 and T.info or T.muted)
    st:Set(3, "몬스터 드랍", tostring(#src.drops), #src.etc > 0 and format("기타 %d", #src.etc) or "", #src.drops > 0 and T.warning or T.muted)
    local pills = {}
    for _, key in ipairs({ "vendors", "drops", "etc" }) do
        local n = #src[key]
        if n > 0 or (key == "etc" and src.unknown) then
            pills[#pills + 1] = { key, src.unknown and TAB_LABEL[key] or format("%s %d", TAB_LABEL[key], n) }
        end
    end
    pg.P.toolbar:SetPills(pills, pg.tab, function(key) pg.tab, pg.sel = key, nil; KP.Draw(pg) end)
    pg.P.listCard:SetTitle((pg.name or "재료") .. " · " .. (TAB_LABEL[pg.tab] or ""))
    local items, selIt = {}, nil
    local list = src[pg.tab] or {}
    for i, e in ipairs(list) do
        local sub = {}
        if e.method then sub[#sub + 1] = "[" .. e.method .. "]" end
        if e.giver then sub[#sub + 1] = e.giver end
        if e.zone and not e.noLoc then sub[#sub + 1] = e.zone end
        local right = {}
        if e.chance then right[#right + 1] = e.chance .. "%" end
        local d = distText(e)
        if d then right[#right + 1] = d end
        local it = { key = i, e = e, title = e.name or "?", sub = #sub > 0 and table.concat(sub, " · ") or nil,
            right = #right > 0 and table.concat(right, " · ") or nil,
            pill = (e.uiMap and e.x and e.y) and { "길 안내", T.accent } or nil }
        items[#items + 1] = it
        if it.key == pg.sel then selIt = it end
    end
    pg.P.list:SetEmpty(src.unknown and "습득 경로를 알 수 없습니다. 게임에서 직접 얻으면 자동으로 기록됩니다." or "이 분류에는 획득처가 없습니다.")
    selIt = selIt or items[1]
    pg.sel = selIt and selIt.key or nil
    pg.P.list.sel = pg.sel
    pg.P.list:SetItems(items, keepOff)
    pg.count = #items
    if not selIt then
        pg.P.detail:ShowItem({ empty = src.unknown and "습득 경로 알 수 없음 · 게임에서 직접 얻으면 자동으로 기록됩니다." or "획득처를 고르면 여기에 나옵니다." })
        return
    end
    local e = selIt.e
    local kv = {}
    if e.zone and not e.noLoc then kv[#kv + 1] = { "위치", e.zone } end
    if e.x and e.y then kv[#kv + 1] = { "좌표", format("%.1f, %.1f", e.x, e.y), e.uiMap and T.info or T.muted } end
    local d = distText(e)
    if d then kv[#kv + 1] = { "거리", d } end
    if e.chance then kv[#kv + 1] = { e.method and "획득 확률" or "드랍률", format("약 %d%% (플레이어 기록 기준)", e.chance), T.warning } end
    if e.giver then kv[#kv + 1] = { "퀘스트 주는 NPC", e.giver } end
    local isVendor = pg.tab == "vendors"
    local can = e.uiMap and e.x and e.y
    pg.P.detail:ShowItem({ title = e.name or "?", sub = TAB_LABEL[pg.tab], kv = kv, text = RS.FormatEntry(e),
        buttons = { { can and "길 안내" or "위치 정보 없음", can and "primary" or "ghost",
            function() if can then RS.Navigate(e, pg.name, isVendor) end end, 120 } } })
end

-- 메인 창 제작 › 재료 획득처 페이지 등록 + ShowPopup을 페이지로 보내기
function KP.Register(ac)
    KP.ac = ac
    pcall(ac.RegisterPage, "craft", "source", { title = "재료 획득처", order = 50, module = "ReagentSource", tick = false,
        build = function(parent, pg) KP.pg = pg; build(parent, pg) end,
        refresh = function(pg) if pg.P then KP.Draw(pg, true, pg.reload); pg.reload = nil end end })
    local orig = RS.ShowPopup
    RS.ShowPopup = function(itemID)
        if not KP.Native() then return orig(itemID) end
        if not itemID then return end
        RS.lastPopupItem = itemID
        if KP.pg then KP.pg.reload, KP.pg.sel = true, nil end
        if type(ac.MarkPageDirty) == "function" then pcall(ac.MarkPageDirty, "craft", "source") end
        local ok, err = pcall(ac.OpenMain, "craft", "source")
        if not ok then RS.Print("|cffff4444획득처 페이지 오류:|r " .. tostring(err)) end
    end
    KP.origShowPopup = orig
end

-- 단축키를 아이템 위가 아닌 곳에서 눌렀을 때: 페이지가 보이면 메인 창 닫기
function KP.CloseIfShown()
    local ac = KP.ac
    if not (ac and KP.Native()) then return false end
    local ok, shown, cat, id = pcall(ac.MainState)
    if ok and shown and cat == "craft" and id == "source" then pcall(ac.CloseMain) return true end
    return false
end
