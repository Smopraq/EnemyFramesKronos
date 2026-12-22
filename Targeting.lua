-- Click a bar to target its enemy; right-click it for a raid marker.
--
-- Only the game's secure code may target, and in combat addon code may not
-- move, show, hide or change the buttons that do it. The 1.14.2 client also
-- refuses to target through a nameplate unit (L tested /target nameplate1:
-- nothing), so a click targets by name (/targetexact: the closest enemy with
-- that name). With a jimsproxy that supports it, a click targets the exact
-- mob: the proxy puts the mob under the mouse in boss1 (The exact mob).
--
-- So the clicks belong to the list's spots, not to the enemies: out of
-- combat each spot's button gets the name of the bar on it. In combat the
-- buttons stay as they are and the bars move instead: each bar goes to a
-- spot holding its own name. A bar whose name has no free spot (an enemy
-- that joined mid-fight) goes after them with a dimmed name: its click works
-- again when the fight ends.
--
-- Sections: The exact mob, The buttons, Arranging, Raid markers.

local _, ns = ...

local byIndex, MAX, FLAT = ns.byIndex, ns.MAX, ns.FLAT
local MARKER_TEXTURE, NewGlow = ns.MARKER_TEXTURE, ns.NewGlow
if not (byIndex and ns.Layout and NewGlow) then return end -- (a file before this one didn't load)

local header -- holds the buttons, over the list's spot (Setup)
local buttons = {} -- buttons[k]: the k-th spot's button
local fixed = {} -- fixed[k]: the name the k-th button targets
local OpenMarkers -- (Raid markers)

---------------------------------------------------------------------------
-- The exact mob
---------------------------------------------------------------------------
-- libs\BossSlot.lua talks to the proxy; the frames use slot 1. A proxy that
-- doesn't answer: nothing is sent and the clicks go by name.

local BossSlot = BossSlot
local exact = false -- the proxy answered
local hovered -- the button under the mouse
local inBoss = false -- the GUID last sent to boss1 (false: emptied)

-- The mob of the bar under the mouse goes in boss1. A player (one name, so by
-- name is exact), a roster stand-in or an empty spot: boss1 is emptied.
-- entered: the mouse just came on the bar, so its mob is sent even if it was
-- the last one. Also from Layout (List.lua): bars can move under the mouse.
local function SendHovered(entered)
    if not (exact and hovered) then return end
    local slot = hovered.slot
    local unit = slot and not slot.rosterName and slot.unit
    local guid = unit and UnitExists(unit) and not UnitIsPlayer(unit) and UnitGUID(unit) or false
    if guid == inBoss and not (entered and guid) then return end
    inBoss = guid
    if guid then BossSlot.Set(1, guid) else BossSlot.Clear(1) end
end

-- At a loading screen: no mob left from before it (or from before a /reload).
local function EmptyBoss()
    inBoss = false
    BossSlot.Clear(1)
end

-- The game's own boss frames stay hidden: only the first one hears that boss1
-- changed, and it updates all five (targetframe.lua). It can still show from
-- before a /reload.
local function HideBossFrame()
    Boss1TargetFrame:UnregisterAllEvents()
    if Boss1TargetFrame:IsShown() and not InCombatLockdown() then Boss1TargetFrame:Hide() end
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------

local function ShowTooltip(button)
    local slot = button.slot
    if not (slot and slot.unit and UnitExists(slot.unit)) then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, button)
    if GameTooltip:SetUnit(slot.unit) then GameTooltip:Show() end
end

local function HideTooltip()
    GameTooltip:FadeOut()
end

local function OnEnter(button)
    hovered = button
    SendHovered(true)
    ShowTooltip(button)
end

local function OnLeave(button)
    if hovered == button then hovered = nil end
    HideTooltip()
end

-- Out of combat only (it makes secure frames).
local function Setup()
    if header or InCombatLockdown() then return end
    header = CreateFrame("Frame", "EnemyFramesKronosClicks", UIParent, "SecureFrameTemplate")
    header:SetFrameStrata(ns.STRATA)
    header:SetSize(ns.db.barWidth, ns.TITLE)
    header:SetPoint("CENTER")
    for k = 1, MAX do
        local button = CreateFrame("Button", "EnemyFramesKronosClick" .. k, header, "SecureActionButtonTemplate")
        button:SetAttribute("type1", "macro")
        button:RegisterForClicks("AnyUp")
        button:Hide()
        button:SetScript("OnEnter", OnEnter)
        button:SetScript("OnLeave", OnLeave)
        -- Right button: no secure action (no type2); the marker menu.
        button:SetScript("PostClick", function(self, mouse)
            local slot = self.slot
            if mouse == "RightButton" and slot and slot.unit then OpenMarkers(self, slot.unit) end
        end)
        buttons[k] = button
    end
    -- The bars let clicks through to the buttons under them.
    for _, slot in ipairs(byIndex) do
        slot.cell:EnableMouse(false)
        slot.cell:SetScript("OnEnter", nil)
        slot.cell:SetScript("OnLeave", nil)
    end
    ns.clicking = true
end

-- A bar's enemy: a roster stand-in (Roster.lua) has a name and no unit.
local function SlotName(slot)
    return slot.rosterName or (slot.unit and UnitName(slot.unit))
end

local function Dim(slot, dimmed)
    if slot.dimmed == dimmed then return end
    slot.dimmed = dimmed
    local c = dimmed and 0.45 or 1
    local color = slot.nameColor -- (roster stand-ins: class color)
    if color then
        slot.name:SetTextColor(color[1] * c, color[2] * c, color[3] * c)
    else
        slot.name:SetTextColor(c, c, c)
    end
    slot.info:SetAlpha(dimmed and 0.5 or 1)
end

---------------------------------------------------------------------------
-- Arranging
---------------------------------------------------------------------------

-- From Layout: the order the bars go in. Out of combat the list as it is.
-- In combat each spot gets a bar with the name its button holds (false: no
-- such bar now), and the bars left over go after them, dimmed. Returns the
-- arranged list and its length (with the empty spots).
local function Arrange(list)
    if not header or not InCombatLockdown() then
        for _, slot in ipairs(list) do Dim(slot, false) end
        return list, #list
    end
    local left = {}
    for i, slot in ipairs(list) do left[i] = slot end
    local arranged, count = {}, 0
    for k = 1, #fixed do
        arranged[k] = false
        for i, slot in ipairs(left) do
            if slot and SlotName(slot) == fixed[k] then
                arranged[k], left[i] = slot, false
                Dim(slot, false)
                count = k
                break
            end
        end
    end
    local extra = false
    for _, slot in ipairs(left) do
        if slot then
            if not extra then count, extra = #fixed, true end
            count = count + 1
            arranged[count] = slot
            Dim(slot, true)
        end
    end
    for k, button in ipairs(buttons) do button.slot = arranged[k] or nil end -- (tooltip, markers)
    return arranged, count
end

local visibility -- the header's visibility rule now

-- From Layout, after the bars are placed: out of combat each button goes on
-- its spot (Spot(k): the same place math as the bars, from the list's
-- corner) and gets that bar's name.
local function PlaceButtons(arranged, count, Spot, barWidth, barHeight, hiddenOutOfCombat, off)
    if not header or InCombatLockdown() then return end
    local holder = ns.holder
    header:SetScale(ns.db.frameScale)
    header:SetSize(holder:GetWidth(), holder:GetHeight())
    header:ClearAllPoints()
    local left, top = holder:GetLeft(), holder:GetTop()
    if left and top then
        -- (the holder has the same scale, so its coordinates fit)
        header:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    else
        header:SetPoint("CENTER")
    end
    local rule = off and "hide" or hiddenOutOfCombat and "[combat] show; hide" or "show"
    if rule ~= visibility then
        visibility = rule
        RegisterStateDriver(header, "visibility", rule)
    end
    for k, button in ipairs(buttons) do
        local slot = k <= count and arranged[k] or nil
        local name = slot and SlotName(slot) or nil
        if name then
            local point, relPoint, x, y = Spot(k)
            button:ClearAllPoints()
            button:SetPoint(point, header, relPoint, x, y)
            button:SetSize(barWidth, barHeight)
            -- (/cleartarget [dead]: a corpse with that name doesn't stay targeted)
            local macro = "/targetexact " .. name .. "\n/cleartarget [dead]"
            if exact then -- (boss1 first, by name only when it's empty)
                macro = "/target [@boss1,exists]\n/cleartarget [dead]\n/stopmacro [@boss1,exists]\n" .. macro
            end
            if button:GetAttribute("macrotext") ~= macro then
                button:SetAttribute("macrotext", macro)
            end
            button.slot = slot
            button:Show()
        else
            button.slot = nil
            button:Hide()
        end
        fixed[k] = name
    end
end

local function Refresh()
    Setup()
    if exact then HideBossFrame() end
    if header then ns.Layout() end -- (the buttons follow the list again)
end

local events = CreateFrame("Frame")

local function CheckProxy()
    if exact or not (BossSlot and BossSlot.IsReady()) then return end
    exact = true
    events:UnregisterEvent("CHAT_MSG_ADDON")
    EmptyBoss()
    Refresh()
end

events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent", function(_, event, prefix)
    if event == "PLAYER_ENTERING_WORLD" then
        if exact then EmptyBoss() else CheckProxy() end
    elseif event == "CHAT_MSG_ADDON" then
        -- (the next frame: BossSlot has read the proxy's answer by then)
        if prefix == "JP" then C_Timer.After(0, CheckProxy) end
    else
        Refresh()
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

ns.ArrangeForClicks, ns.PlaceButtons, ns.SendHovered = Arrange, PlaceButtons, SendHovered
