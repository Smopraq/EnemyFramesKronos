-- Click a bar to target by its enemy's name (the closest enemy with that
-- name); right-click it for a raid marker.
--
-- Only the game's secure code may target, and in combat only it may move,
-- show or hide the buttons that do it; addon code can't tell it anything
-- then. So each nameplate unit (nameplate1-40) gets a secure button, and a
-- secure snippet on their header places them: it sees which nameplate units
-- exist and can be attacked (the game's unit watch, checked every 0.2 s;
-- macro conditions like [@nameplate1] don't know nameplate units in 1.14.2)
-- and puts those buttons in a grid. Each enemy's bar is a child of its
-- button, so the bars follow. The 1.14.2 client refuses to target through a
-- nameplate unit (L tested /target nameplate1: nothing), so a click runs
-- /targetexact <name>, set out of combat only.
--
-- Order: the order enemies joined (1.14.2 forbids measuring nameplates, so
-- the screen order below finds nothing to sort by). In combat the order
-- stays; an enemy that joins goes to the end.
--
-- Sections: Screen order, The buttons, Placing, Raid markers.

local _, ns = ...

local byIndex, MAX, FLAT = ns.byIndex, ns.MAX, ns.FLAT
local MARKER_TEXTURE, NewGlow = ns.MARKER_TEXTURE, ns.NewGlow
if not (byIndex and ns.Layout and NewGlow) then return end -- (a file before this one didn't load)

local header -- the secure header (Setup)
local OpenMarkers -- (Raid markers)

---------------------------------------------------------------------------
-- Screen order
---------------------------------------------------------------------------

local LEVELS = 4 -- quarters inside quarters: a 16 by 16 grid of the screen

-- A nameplate's place on screen as one number that sorts top-left, top-right,
-- bottom-left, bottom-right at every level (a Z-order curve, top row first).
local function ScreenKey(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return math.huge end
    -- 1.14.2 forbids measuring nameplates ("Can't measure restricted
    -- regions"): then no screen order, the joining order stays.
    local ok, x, y = pcall(plate.GetCenter, plate)
    if not (ok and x and y) then return math.huge end
    local scale = plate:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local fx = math.max(0, math.min(0.9999, x * scale / width))
    local fy = math.max(0, math.min(0.9999, 1 - y * scale / height)) -- 0 at the top
    local key = 0
    for _ = 1, LEVELS do
        fx, fy = fx * 2, fy * 2
        local bx, by = math.floor(fx), math.floor(fy)
        key = key * 4 + by * 2 + bx
        fx, fy = fx - bx, fy - by
    end
    return key + x / 100000 -- (ties: left first)
end

-- Out of combat: the current enemies' ranks, by screen place.
local function RankByScreen()
    if not header or InCombatLockdown() then return end
    local units = {}
    for i = 1, MAX do
        local unit = "nameplate" .. i
        if UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDead(unit) then
            units[#units + 1] = { i = i, key = ScreenKey(unit) }
        end
    end
    table.sort(units, function(a, b)
        if a.key ~= b.key then return a.key < b.key end
        return a.i < b.i
    end)
    for i = 1, MAX do header:SetAttribute("rank" .. i, nil) end
    for rank, entry in ipairs(units) do header:SetAttribute("rank" .. entry.i, rank) end
    header:SetAttribute("nextrank", 100)
    header:SetAttribute("relayout", GetTime())
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------

-- Runs in the game's secure environment whenever a nameplate unit appears
-- or goes ("tick", from a button's unit watch) or the addon asks for it
-- ("relayout", out of combat). It ranks a new enemy last, then places the
-- shown buttons in rank order, in columns of rows.
local PLACE = [[
    if name ~= "tick" and name ~= "relayout" then return end
    local order, count = newtable(), 0
    for i = 1, 40 do
        local unit = "nameplate" .. i
        local on = self:GetFrameRef("b" .. i):GetAttribute("state-unitexists") and PlayerCanAttack(unit)
            and not UnitIsDead(unit)
        if on and not self:GetAttribute("rank" .. i) then
            local nextRank = (self:GetAttribute("nextrank") or 100) + 1
            self:SetAttribute("nextrank", nextRank)
            self:SetAttribute("rank" .. i, nextRank)
        elseif not on then
            self:SetAttribute("rank" .. i, nil)
        end
        if on then
            local rank = self:GetAttribute("rank" .. i) or 1000
            local at = count + 1
            while at > 1 and (self:GetAttribute("rank" .. order[at - 1]) or 1000) > rank do
                order[at] = order[at - 1]
                at = at - 1
            end
            order[at] = i
            count = count + 1
        else
            self:GetFrameRef("b" .. i):Hide()
        end
    end
    local rows = self:GetAttribute("rows") or 10
    local width, height = self:GetAttribute("cellwidth") or 150, self:GetAttribute("cellheight") or 26
    local top, room = self:GetAttribute("titleroom") or 0, self:GetAttribute("iconroom") or 0
    local up, leftward = self:GetAttribute("up"), self:GetAttribute("leftward")
    local corner = (up and "BOTTOM" or "TOP") .. (leftward and "RIGHT" or "LEFT")
    for at = 1, count do
        local button = self:GetFrameRef("b" .. order[at])
        local column, row = floor((at - 1) / rows), (at - 1) % rows
        local x = leftward and -(column * width + room) or column * width
        local y = up and (top + row * height) or -(top + row * height)
        button:ClearAllPoints()
        button:SetPoint(corner, self, corner, x, y)
        button:Show()
    end
    self:SetAttribute("count", count)
]]

local function ShowTooltip(button)
    GameTooltip_SetDefaultAnchor(GameTooltip, button)
    if GameTooltip:SetUnit(button.unit) then GameTooltip:Show() end
end

local function HideTooltip()
    GameTooltip:FadeOut()
end

-- Out of combat only (it makes secure frames). Each bar moves into its
-- button for good.
local function Setup()
    if header or InCombatLockdown() then return end
    header = CreateFrame("Frame", "EnemyFramesKronosClicks", UIParent, "SecureHandlerAttributeTemplate")
    header:SetFrameStrata(ns.STRATA)
    header:SetSize(ns.db.barWidth, ns.TITLE)
    header:SetPoint("CENTER")
    for i = 1, MAX do
        local unit = "nameplate" .. i
        local button = CreateFrame("Button", "EnemyFramesKronosClick" .. i, header,
            "SecureUnitButtonTemplate, SecureHandlerStateTemplate")
        button:SetAttribute("unit", unit) -- (for the unit watch and the tooltip)
        -- The 1.14.2 client won't target through a nameplate unit (not even
        -- /target nameplate1), so a click targets by name: the closest enemy
        -- with that name (UpdateClickNames, out of combat only).
        button:SetAttribute("type1", "macro")
        button:RegisterForClicks("AnyUp")
        button:SetSize(ns.db.barWidth, ns.db.barHeight)
        button:Hide()
        button.unit = unit
        button:SetScript("OnEnter", ShowTooltip)
        button:SetScript("OnLeave", HideTooltip)
        -- Right button: no secure action (no type2); the marker menu.
        button:SetScript("PostClick", function(self, mouse)
            if mouse == "RightButton" then OpenMarkers(self, self.unit) end
        end)
        header:SetFrameRef("b" .. i, button)
        local slot = byIndex[i]
        local cell = slot.cell
        cell:SetParent(button)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", button, "TOPLEFT")
        cell:EnableMouse(false) -- (the button under it takes the clicks)
        cell:SetScript("OnEnter", nil)
        cell:SetScript("OnLeave", nil)
        cell.pinned = true
        slot.button = button
    end
    header:SetAttribute("_onattributechanged", PLACE)
    -- The game's unit watch sets "state-unitexists" on a button when its
    -- unit comes or goes; the button then tells the header to place again.
    for i = 1, MAX do
        local button = byIndex[i].button
        button:SetAttribute("_onstate-unitexists", [[
            local header = self:GetParent()
            header:SetAttribute("tick", (header:GetAttribute("tick") or 0) + 1)
        ]])
        RegisterUnitWatch(button, true)
    end
    -- The title's count follows what the header shows (only a new count:
    -- Layout asks the header to place again, which sets the count again).
    local lastCount
    header:HookScript("OnAttributeChanged", function(_, name, value)
        if name == "count" and value ~= lastCount then
            lastCount = value
            ns.Layout()
        end
    end)
    ns.clicking = true
end

---------------------------------------------------------------------------
-- Placing
---------------------------------------------------------------------------

local visibility -- the header's current visibility rule
local placed -- the measures last handed to the header

-- From Layout, with the grid's measures. Out of combat only: the header goes
-- over the list's spot (the holder), takes the measures and a visibility
-- rule (in combat it always shows, unless the list is off here).
local function PlaceButtons(width, height, titleRoom, iconRoom, frameWidth, frameHeight, hiddenOutOfCombat, off)
    if not header or InCombatLockdown() then return end
    local holder = ns.holder
    local scale = ns.db.frameScale
    header:SetScale(scale)
    header:SetSize(holder:GetWidth(), holder:GetHeight())
    header:ClearAllPoints()
    local left, top = holder:GetLeft(), holder:GetTop()
    if left and top then
        -- holder:GetLeft is in the holder's scale, the same as the header's.
        header:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * holder:GetScale() / scale, top * holder:GetScale() / scale)
    else
        header:SetPoint("CENTER")
    end
    for i = 1, MAX do
        local button = byIndex[i].button
        button:SetSize(frameWidth, frameHeight)
    end
    local rule = off and "hide" or hiddenOutOfCombat and "[combat] show; hide" or "show"
    if rule ~= visibility then
        visibility = rule
        RegisterStateDriver(header, "visibility", rule)
    end
    local measures = strjoin(",", ns.db.rows, width, height, titleRoom, iconRoom, ns.db.rowGrowth, ns.db.columnGrowth)
    if measures == placed then return end -- (Layout runs often)
    placed = measures
    header:SetAttribute("rows", ns.db.rows)
    header:SetAttribute("cellwidth", width)
    header:SetAttribute("cellheight", height)
    header:SetAttribute("titleroom", titleRoom)
    header:SetAttribute("iconroom", iconRoom)
    header:SetAttribute("up", ns.db.rowGrowth == "UP")
    header:SetAttribute("leftward", ns.db.columnGrowth == "LEFT")
    header:SetAttribute("relayout", GetTime())
end

-- Out of combat: each button's /targetexact gets its enemy's current name.
-- In combat the names stay as they were (the game forbids changing them).
local function UpdateClickNames()
    if not header or InCombatLockdown() then return end
    for _, slot in ipairs(byIndex) do
        local button = slot.button
        local name = UnitExists(slot.unit) and UnitName(slot.unit) or nil
        if button and button.clickName ~= name then
            button.clickName = name
            button:SetAttribute("macrotext", name and ("/targetexact " .. name) or nil)
        end
    end
end

-- A bar whose click name isn't its enemy's (it joined in combat, when the
-- name can't be set) gets a dimmed name and second line: a click won't
-- reach that enemy until the fight ends.
local function DimUnclickable()
    if not header then return end
    for _, slot in ipairs(byIndex) do
        local button = slot.button
        if button then
            local name = UnitExists(slot.unit) and UnitName(slot.unit) or nil
            local clickable = name == nil or button.clickName == name
            if slot.dimmed ~= not clickable then
                slot.dimmed = not clickable
                local c = clickable and 1 or 0.45
                slot.name:SetTextColor(c, c, c)
                slot.info:SetAlpha(clickable and 1 or 0.5)
            end
        end
    end
end

local function ShownCount()
    return header and header:GetAttribute("count") or 0
end

-- Whether the header shows a nameplate unit's button (its bar shows then).
local function ButtonShown(slot)
    return slot.button ~= nil and slot.button:IsShown()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event)
    if not header then
        Setup()
        if header then ns.Layout() end
    end
    UpdateClickNames()
    DimUnclickable()
    if event == "PLAYER_REGEN_ENABLED" then
        RankByScreen()
        ns.Layout() -- (settings changed in combat, and the spot)
    end
end)

---------------------------------------------------------------------------
-- Raid markers
---------------------------------------------------------------------------

-- A small dark menu by the bar: the eight markers and a clear button. Not
-- secure: setting a raid marker isn't a protected action, so it works in
-- combat too.
local menu
local function CloseMarkers()
    if menu then
        menu:Hide()
        menu.catcher:Hide()
    end
end

function OpenMarkers(anchor, unit)
    if not menu then
        local SIZE, GAP = 22, 3
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:SetSize(9 * (SIZE + GAP) + GAP, SIZE + 2 * GAP)
        local edge = menu:CreateTexture(nil, "BACKGROUND")
        edge:SetTexture(FLAT)
        edge:SetVertexColor(0, 0, 0, 1)
        edge:SetAllPoints()
        local fill = menu:CreateTexture(nil, "BACKGROUND", nil, 1)
        fill:SetTexture(FLAT)
        fill:SetVertexColor(0.055, 0.055, 0.065, 0.97)
        fill:SetPoint("TOPLEFT", 1, -1)
        fill:SetPoint("BOTTOMRIGHT", -1, 1)
        local shadow = NewGlow(menu, menu, 0, 0, 0, 0.55, 10, true)
        shadow:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
        for i = 0, 8 do
            local button = CreateFrame("Button", nil, menu)
            button:SetSize(SIZE, SIZE)
            button:SetPoint("LEFT", GAP + i * (SIZE + GAP), 0)
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints()
            if i == 0 then
                icon:SetTexture("Interface\\AddOns\\EnemyFramesKronos\\media\\ui_close")
                icon:SetVertexColor(0.6, 0.6, 0.65)
            else
                icon:SetTexture(MARKER_TEXTURE)
                local column, row = (i - 1) % 4, math.floor((i - 1) / 4)
                icon:SetTexCoord(column / 4, (column + 1) / 4, row / 4, (row + 1) / 4)
            end
            local glow = NewGlow(button, button, 1, 0.74, 0.28, 0.45, 6, true)
            glow:Hide()
            button:SetScript("OnEnter", function() glow:Show() end)
            button:SetScript("OnLeave", function() glow:Hide() end)
            button:SetScript("OnClick", function()
                if menu.unit and UnitExists(menu.unit) then SetRaidTarget(menu.unit, i) end
                CloseMarkers()
            end)
        end
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetFrameStrata("FULLSCREEN")
        catcher:SetAllPoints(UIParent)
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", CloseMarkers)
        catcher:Hide()
        menu.catcher = catcher
        menu:Hide()
    end
    menu.unit = unit
    menu:SetScale(anchor:GetEffectiveScale() / UIParent:GetEffectiveScale())
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 2)
    menu.catcher:Show()
    menu:Show()
end

ns.PlaceButtons, ns.RankByScreen, ns.ShownCount, ns.ButtonShown = PlaceButtons, RankByScreen, ShownCount, ButtonShown
ns.SetupClicking, ns.UpdateClickNames, ns.DimUnclickable = Setup, UpdateClickNames, DimUnclickable
