-- Hearth/Panel.lua — the window: the game's own window parts, as Courier 0.4 and Panorama build theirs
-- (mock alt-bot-rested.html, 24.11.2026; player report: "the first design for alts I like").
-- Rested tab: one row per character of this realm: class icon, name in its class colour, level, rest in % of a
-- level, a gauge 0..150% in 30 bubbles with a gold notch at one level, where it rests and how long until ready
-- or full. Order: the most rest first, whoever it is (player report 24.11.2026: "I just take the top one"); then characters
-- not read yet, then top level. Colours: full gold, ready green, outside red, you blue.
-- Gear: Ready at, Scale, Hide top level, the show / hide key. Right click on a row: the game's menu, Forget.
local ADDON, NS = ...
local R = NS.Rest

local W = 380
local TOP = -64
local LIST_MAX = 360
local CW = W - 46
local ROW_H = 54
local GAUGE = CW - 56
local WHITE = "Interface\\Buttons\\WHITE8x8"
local GEAR = "Interface\\AddOns\\Hearth\\Textures\\gear"
local DOT = "Interface\\AddOns\\Hearth\\Textures\\dot"
local CLASSES = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local SCALE_MIN, SCALE_MAX = 0.8, 2.0
local READY_MIN, READY_MAX = 0.25, 1.5

local GOLD, GOOD, BAD = { 1, 0.82, 0 }, { 0.2, 0.83, 0.37 }, { 1, 0.23, 0.18 }
local REST, REST_L = { 0.29, 0.55, 1 }, { 0.61, 0.76, 1 }
local MUTED, DIM = { 0.72, 0.67, 0.56 }, { 0.5, 0.46, 0.39 }
local RULE = { full = GOLD, ready = GOOD, out = BAD, me = REST_L, rest = { 0.85, 0.69, 0.29 }, max = { 0.85, 0.69, 0.29 }, new = { 0.5, 0.46, 0.39 } }

local db
local function DB()
    HearthDB = HearthDB or {}
    db = HearthDB
    db.chars = db.chars or {}
    db.readyAt = db.readyAt or 1
    db.scale = db.scale or 1
    if db.hideMax == nil then db.hideMax = true end
    return db
end
NS.DB = DB

-- name and realm read once, at login: by logout the game reports neither (24.11.2026)
local meKey, meRealm
local function MeKey()
    if not meKey then
        meRealm = GetRealmName() or ""
        meKey = UnitName("player") .. "-" .. meRealm
    end
    return meKey
end

-- the character being played, written on every change of rest, XP, level or place. Not while the game reports
-- no XP for the level: during logout it also reports no rest and no inn, and that write made a resting druid and
-- warrior look parked outside (24.11.2026, HearthDB: resting false, max 0, realm "").
function NS.Snap()
    DB()
    local max = UnitXPMax("player") or 0
    if max <= 0 then return end
    local _, class = UnitClass("player")
    db.chars[MeKey()] = {
        name = UnitName("player"), realm = meRealm, class = class, level = UnitLevel("player"),
        rested = GetXPExhaustion() or 0, max = max, resting = IsResting() and true or false,
        zone = GetRealZoneText() or "", time = time(),
    }
end

-- logout: only the time; the rest of the last snapshot stands
function NS.LoggedOut()
    DB()
    local c = db.chars[MeKey()]
    if c then c.time = time() end
end

-- what the Rested tab shows (tests read it)
function NS.View()
    DB()
    local me = MeKey()
    local chars = {}
    for k, c in pairs(db.chars) do
        chars[k] = c
        if k == me then c.live = true else c.live = nil end
    end
    return R.Rows(chars, me, meRealm, time(),
        { readyAt = db.readyAt, maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60, hideMax = db.hideMax })
end

-- ── building blocks ──
local panel, gear
local views, rows = {}, {}
local settingsOpen, refreshing = false, false
local Render

local function Make(kind, name, parent, template, fallback)
    local has = not fallback or (C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(template))
    return CreateFrame(kind, name, parent, has and template or fallback)
end

local function Font(parent, object, color)
    local fs = parent:CreateFontString(nil, "ARTWORK", object)
    if color then fs:SetTextColor(unpack(color)) end
    return fs
end

local function Fill(parent, layer, color)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(unpack(color))
    return t
end

local function Line(fs, width) -- one line, a long text ends in "..."
    fs:SetWidth(width)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- the gauge: black frame and a grey line round it (as Courier's route bar), the fill, 29 bubble lines,
-- a gold notch at one level (2/3 of the way: the gauge runs to 150%)
local function Gauge(parent)
    local edge = Fill(parent, "BACKGROUND", { 0.36, 0.32, 0.27, 1 })
    edge:SetSize(GAUGE + 2, 14)
    local g = CreateFrame("Frame", nil, parent)
    g:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    g:SetSize(GAUGE, 12)
    g.edge = edge
    local bg = Fill(g, "BACKGROUND", { 0.02, 0.03, 0.05, 1 })
    bg:SetAllPoints()
    g.fill = g:CreateTexture(nil, "ARTWORK")
    g.fill:SetTexture(WHITE)
    g.fill:SetPoint("TOPLEFT")
    g.fill:SetHeight(12)
    for i = 1, 29 do
        local t = Fill(g, "OVERLAY", { 0, 0, 0, 0.55 })
        t:SetSize(1, 12)
        t:SetPoint("TOPLEFT", math.floor(GAUGE * i / 30), 0)
    end
    local notch = Fill(g, "OVERLAY", { 1, 0.82, 0, 1 })
    notch:SetSize(2, 18)
    notch:SetPoint("TOPLEFT", math.floor(GAUGE / 1.5) - 1, 3)
    return g
end

local function SetGauge(g, pct, full)
    g.fill:SetWidth(math.max(0.001, GAUGE * math.min(pct, R.CAP) / R.CAP))
    g.fill:SetShown(pct > 0)
    if full then
        g.fill:SetGradient("VERTICAL", CreateColor(0.54, 0.42, 0, 1), CreateColor(1, 0.95, 0.66, 1))
    else
        g.fill:SetGradient("VERTICAL", CreateColor(0.11, 0.25, 0.56, 1), CreateColor(0.56, 0.73, 1, 1))
    end
end

local menuRow -- the row a right click opened the menu on (tests read it)
local function Row(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(CW, ROW_H)
    r:RegisterForClicks("RightButtonUp")
    r.bg = Fill(r, "BACKGROUND", { 0.12, 0.11, 0.09, 0.7 })
    r.bg:SetAllPoints()
    r.rule = Fill(r, "ARTWORK", GOLD)
    r.rule:SetWidth(2)
    r.rule:SetPoint("TOPLEFT")
    r.rule:SetPoint("BOTTOMLEFT")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetTexture(CLASSES)
    r.icon:SetSize(32, 32)
    r.icon:SetPoint("TOPLEFT", 9, -6)
    r.name = Font(r, "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", 48, -6)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.level = Font(r, "GameFontHighlightSmall", MUTED)
    r.level:SetPoint("BOTTOMLEFT", r.name, "BOTTOMRIGHT", 6, 0)
    r.you = Font(r, "GameFontNormalSmall", REST_L)
    r.you:SetPoint("BOTTOMLEFT", r.level, "BOTTOMRIGHT", 6, 0)
    r.you:SetText("you")
    r.pct = Font(r, "GameFontNormal")
    r.pct:SetPoint("TOPRIGHT", -8, -6)
    r.gauge = Gauge(r)
    r.gauge.edge:SetPoint("TOPLEFT", 47, -22)
    r.mark = Font(r, "GameFontNormalSmall")
    r.mark:SetPoint("TOPLEFT", 48, -39)
    r.where = Line(Font(r, "GameFontHighlightSmall", MUTED), 150)
    r.when = Font(r, "GameFontHighlightSmall", MUTED)
    r.when:SetPoint("TOPRIGHT", -8, -39)
    r:SetScript("OnClick", function(self)
        menuRow = self
        local key, name = self.key, self.c.name
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(name)
            root:CreateButton("Forget", function() db.chars[key] = nil; Render() end)
            root:CreateButton("Cancel", function() end)
        end)
    end)
    return r
end

local function Paint(r, v)
    local c = v.c
    r.key, r.c = v.key, c
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c.class]
    if coords then r.icon:SetTexCoord(unpack(coords)) end
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    r.name:SetText(c.name)
    r.name:SetTextColor(col and col.r or 1, col and col.g or 1, col and col.b or 1)
    r.level:SetText(tostring(c.level))
    r.you:SetShown(v.kind == "me")
    r.rule:SetColorTexture(unpack(RULE[v.kind]))
    r.bg:SetColorTexture(unpack(v.kind == "full" and { 0.16, 0.14, 0.08, 0.85 } or v.kind == "me" and { 0.10, 0.13, 0.19, 0.85 }
        or { 0.12, 0.11, 0.09, 0.7 }))
    r:SetAlpha((v.kind == "max" or v.kind == "new") and 0.4 or 1)
    local max = v.kind == "max" or v.kind == "new"
    r.pct:SetText(max and "-" or ("%d%%"):format(math.floor(v.pct * 100 + 0.5)))
    r.pct:SetTextColor(unpack(v.kind == "full" and GOLD or v.kind == "ready" and GOOD or REST_L))
    r.gauge:SetShown(not max)
    r.gauge.edge:SetShown(not max)
    if not max then SetGauge(r.gauge, v.pct, v.kind == "full") end
    -- the place line: Zzz in an inn or a city, a red ! outside; the level-60 line says why there is no gauge
    r.where:ClearAllPoints()
    r.mark:SetShown(not max and v.kind ~= "me")
    if max then
        r.where:SetPoint("TOPLEFT", 48, -24)
        r.where:SetWidth(CW - 56)
        r.where:SetText(v.kind == "new" and "log in once to read its rest" or "max level, nothing to rest for")
        r.when:SetText("")
    else
        if v.kind == "me" then
            r.where:SetPoint("TOPLEFT", 48, -39)
            r.where:SetText(c.zone ~= "" and (c.zone .. " · playing") or "playing")
        else
            r.mark:SetText(c.resting and "Zzz" or "!")
            r.mark:SetTextColor(unpack(c.resting and REST_L or BAD))
            r.where:SetPoint("LEFT", r.mark, "RIGHT", 5, 0)
            r.where:SetText((c.resting and "Inn" or "Outside") .. (c.zone ~= "" and (" · " .. c.zone) or ""))
        end
        r.when:SetText(v.when or "")
        r.where:SetWidth(math.max(40, CW - 64 - (r.mark:IsShown() and 22 or 0) - (r.when:GetStringWidth() or 0)))
        r.where:SetTextColor(unpack(v.kind == "out" and { 1, 0.62, 0.58 } or MUTED))
    end
end

local function RenderRested()
    local rv = views.rested
    local list, sum = NS.View()
    rv.ready:SetText(("%d ready"):format(sum.ready))
    rv.next:SetText(sum.next and ("next: " .. sum.next) or "")
    local y = 0
    for i, v in ipairs(list) do
        local r = rows[i] or Row(rv.scroll.content)
        rows[i] = r
        Paint(r, v)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", rv.scroll.content, "TOPLEFT", 0, -y)
        r:Show()
        y = y + ROW_H + 4
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    local h = math.min(math.max(y - 4, 1), LIST_MAX)
    rv.scroll.content:SetHeight(math.max(y, 1))
    rv.scroll:SetHeight(h)
    rv.scroll:SetPoint("TOPLEFT", 12, TOP - 40)
    rv.foot:ClearAllPoints()
    rv.foot:SetPoint("TOPLEFT", 14, TOP - 46 - h)
    rv.foot:SetText(("%d characters"):format(#list))
    rv.hint:ClearAllPoints()
    rv.hint:SetPoint("TOPRIGHT", -14, TOP - 46 - h)
    return TOP - 46 - h - 16
end

local function Scale(v)
    db.scale = math.max(SCALE_MIN, math.min(SCALE_MAX, math.floor(v * 10 + 0.5) / 10))
    panel:SetScale(db.scale)
end
NS.Scale = Scale

local function ReadyAt(v)
    db.readyAt = math.max(READY_MIN, math.min(READY_MAX, math.floor(v * 20 + 0.5) / 20))
end
NS.ReadyAt = ReadyAt

local function Pct(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end

Render = function()
    if not panel then return end
    DB()
    gear.icon:SetVertexColor(unpack(settingsOpen and GOLD or { 0.75, 0.72, 0.65 }))
    gear.glow:SetShown(settingsOpen)
    views.settings:SetShown(settingsOpen)
    views.tab:SetShown(not settingsOpen)
    views.rule:SetShown(not settingsOpen)
    views.rested:SetShown(not settingsOpen)
    if not settingsOpen then PanelTemplates_SelectTab(views.tab) end
    local y
    if settingsOpen then
        local sv = views.settings
        refreshing = true
        sv.ready:SetValue(db.readyAt)
        sv.scale:SetValue(db.scale)
        refreshing = false
        sv.readyVal:SetText(Pct(db.readyAt))
        sv.scaleVal:SetText(Pct(db.scale))
        sv.hideMax:SetChecked(db.hideMax)
        local key = GetBindingKey and GetBindingKey("HEARTH_TOGGLE")
        sv.key:SetText(type(key) == "string" and key or "not set")
        y = -270
    else
        y = RenderRested()
    end
    panel:SetHeight(math.max(150, -y + 12))
end
NS.Render = Render

-- a settings row as in Panorama and Courier: gold rule on the left, the name, a grey line of help under it
local function SettingRow(parent, y, label, help)
    local rule = Fill(parent, "ARTWORK", GOLD)
    rule:SetSize(2, help and 36 or 20)
    rule:SetPoint("TOPLEFT", 14, y)
    local name = Font(parent, "GameFontHighlight")
    name:SetPoint("TOPLEFT", 24, y - 2)
    name:SetText(label)
    if help then
        local tip = Font(parent, "GameFontHighlightSmall", { 0.55, 0.53, 0.48 })
        tip:SetPoint("TOPLEFT", 24, y - 20)
        tip:SetWidth(W - 40)
        tip:SetJustifyH("LEFT")
        tip:SetText(help)
    end
    return name
end

-- a slider like Panorama's: the value follows while held, the change lands on release
local function Slider(parent, name, y, min, max, step, apply, value)
    local s = CreateFrame("Slider", name, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(130, 16)
    s:SetPoint("TOPRIGHT", -64, y)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(32, 32)
    local track = Fill(s, "BACKGROUND", { 0, 0, 0, 0.6 })
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(6)
    value:SetPoint("LEFT", s, "RIGHT", 10, 0)
    local held = false
    s:SetScript("OnMouseDown", function() held = true end)
    s:SetScript("OnMouseUp", function(self) held = false; apply(self:GetValue()); Render() end)
    s:SetScript("OnValueChanged", function(self, v)
        if refreshing then return end
        value:SetText(Pct(v))
        if not held then apply(v); Render() end
    end)
    return s
end

local function Build()
    DB()
    panel = CreateFrame("Frame", "HearthPanel", UIParent, "BasicFrameTemplate")
    panel:SetSize(W, 200)
    panel:SetFrameStrata("MEDIUM")
    panel:SetFrameLevel(10)
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        db.pos = { p, rp, x, y }
    end)
    if db.pos then panel:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4]) else panel:SetPoint("CENTER", -300, 0) end
    if panel.TitleText then panel.TitleText:SetText("Hearth") end
    panel.CloseButton:SetScript("OnClick", function() NS.Show(false) end)

    gear = CreateFrame("Button", "HearthGear", panel)
    gear:SetSize(20, 20)
    gear:SetPoint("RIGHT", panel.CloseButton, "LEFT", -2, 0)
    gear.glow = gear:CreateTexture(nil, "BACKGROUND")
    gear.glow:SetTexture(DOT)
    gear.glow:SetVertexColor(1, 0.82, 0, 0.35)
    gear.glow:SetPoint("CENTER")
    gear.glow:SetSize(24, 24)
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetTexture(GEAR)
    gear.icon:SetSize(15, 15)
    gear.icon:SetPoint("CENTER")
    gear:SetScript("OnClick", function() settingsOpen = not settingsOpen; Render() end)

    panel.tabPadding = 12
    local tab = Make("Button", "HearthTabRested", panel, "PanelTopTabButtonTemplate", "PanelTabButtonTemplate")
    tab:SetID(1)
    tab:SetText("Rested")
    PanelTemplates_TabResize(tab, 12)
    tab:SetPoint("TOPLEFT", 10, -28)
    views.tab = tab
    views.rule = Fill(panel, "BORDER", { 1, 1, 1, 0.15 })
    views.rule:SetHeight(1)
    views.rule:SetPoint("TOPLEFT", 10, TOP + 4)
    views.rule:SetPoint("TOPRIGHT", -10, TOP + 4)

    -- Rested: the summary box, the list, the foot line
    local rv = CreateFrame("Frame", nil, panel)
    rv:SetAllPoints()
    views.rested = rv
    local box = CreateFrame("Frame", nil, rv)
    box:SetPoint("TOPLEFT", 10, TOP - 4)
    box:SetSize(W - 20, 28)
    local bg = Fill(box, "BACKGROUND", { 0, 0, 0, 0.45 })
    bg:SetAllPoints()
    rv.ready = Font(box, "GameFontNormalLarge", GOOD)
    rv.ready:SetPoint("LEFT", 8, 0)
    rv.next = Font(box, "GameFontHighlightSmall", MUTED)
    rv.next:SetPoint("RIGHT", -8, 0)
    rv.scroll = CreateFrame("ScrollFrame", nil, rv, "UIPanelScrollFrameTemplate")
    rv.scroll:SetSize(CW, 10)
    rv.scroll.content = CreateFrame("Frame", nil, rv.scroll)
    rv.scroll.content:SetSize(CW, 10)
    rv.scroll:SetScrollChild(rv.scroll.content)
    rv.foot = Font(rv, "GameFontDisableSmall")
    rv.hint = Font(rv, "GameFontDisableSmall")
    rv.hint:SetText("right-click a row: Forget")

    -- Settings
    local sv = CreateFrame("Frame", nil, panel)
    sv:SetAllPoints()
    views.settings = sv
    local head = Font(sv, "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", 14, -34)
    head:SetText("Settings")
    local hr = Fill(sv, "BORDER", { 1, 1, 1, 0.15 })
    hr:SetHeight(1)
    hr:SetPoint("TOPLEFT", 10, -56)
    hr:SetPoint("TOPRIGHT", -10, -56)
    SettingRow(sv, -66, "Ready at", "Rest a character needs to count as ready.")
    sv.readyVal = Font(sv, "GameFontHighlight")
    sv.ready = Slider(sv, "HearthReadyAt", -68, READY_MIN, READY_MAX, 0.05, ReadyAt, sv.readyVal)
    SettingRow(sv, -112, "Scale", "Size of the window and its text.")
    sv.scaleVal = Font(sv, "GameFontHighlight")
    sv.scale = Slider(sv, "HearthScale", -114, SCALE_MIN, SCALE_MAX, 0.1, Scale, sv.scaleVal)
    local cb = CreateFrame("CheckButton", "HearthHideMax", sv, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", 10, -158)
    cb:SetScript("OnClick", function(self) db.hideMax = self:GetChecked() and true or false; Render() end)
    sv.hideMax = cb
    local cbText = Font(sv, "GameFontHighlight")
    cbText:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cbText:SetText("Hide top level characters")
    SettingRow(sv, -196, "Show / hide key", "Esc > Options > Keybindings > AddOns > Hearth. /alts works too.")
    sv.key = Font(sv, "GameFontNormal")
    sv.key:SetPoint("TOPRIGHT", -16, -198)

    -- the times count down while the window is open
    local tick = 0
    panel:SetScript("OnUpdate", function(_, el)
        tick = tick + el
        if tick >= 30 then tick = 0; if not settingsOpen then Render() end end
    end)
    Scale(db.scale)
    Render()
end

NS.Show = function(on)
    if on == nil then on = not (panel and panel:IsShown()) end
    if on and not panel then Build() end
    if panel then
        panel:SetShown(on)
        if on then NS.Snap(); Render() end
    end
    DB().shown = on
end

local function Minimap()
    local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (ldb and icon) then return end
    db.minimap = db.minimap or {}
    local obj = ldb:NewDataObject(ADDON, {
        type = "launcher", icon = "Interface\\Icons\\INV_Misc_Rune_01", label = "Hearth",
        OnClick = function() NS.Show() end,
        OnTooltipShow = function(tip) tip:AddLine("Hearth"); tip:AddLine("Click: show or hide", 1, 1, 1) end,
    })
    icon:Register(ADDON, obj, db.minimap)
end

BINDING_HEADER_HEARTH = "Hearth"
BINDING_NAME_HEARTH_TOGGLE = "Show / hide Hearth"
function Hearth_Toggle() NS.Show() end

SLASH_HEARTH1 = "/alts"
SLASH_HEARTH2 = "/hearth"
SlashCmdList.HEARTH = function() NS.Show() end

-- the snapshot follows rest, XP, level and place; a burst of events writes once
local pending = false
local function Later()
    if pending then return end
    pending = true
    C_Timer.After(1, function()
        pending = false
        NS.Snap()
        if panel and panel:IsShown() and not settingsOpen then Render() end
    end)
end

local driver = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING",
    "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do driver:RegisterEvent(e) end
driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        NS.Snap()
        Minimap()
        if db.shown then NS.Show(true) end
    elseif event == "PLAYER_LOGOUT" then
        NS.LoggedOut()
    else
        Later()
    end
end)
