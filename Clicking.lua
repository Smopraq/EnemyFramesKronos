-- Click to target. Addons can't target from frames of their own (secure
-- buttons and macros refuse nameplate units), but a click on a nameplate's
-- click area targets its unit, and addon code may pin that area onto another
-- region. The game only takes clicks inside the nameplate, so every nameplate
-- is made several screens big, with Blizzard's bar kept its normal size in a
-- box at the plate's bottom edge, where the game holds it over the enemy. A
-- frame then works for enemies lower on screen than it.
--
-- Sections: Nameplate size, Nameplate parts, Click areas, Show Offscreen
-- Nameplates, Friendly players in instances.

local ADDON_NAME, ns = ...

local ClickToTarget, FILL_LAYERS, FLAT, GIANT = ns.ClickToTarget, ns.FILL_LAYERS, ns.FLAT, ns.GIANT
local GamepadUI, NewFrame, OFFSCREEN, STRATA = ns.GamepadUI, ns.NewFrame, ns.OFFSCREEN, ns.STRATA
local BAR_TEXTURES, Choice = ns.BAR_TEXTURES, ns.Choice
local byIndex, slots, SetArt, NewGradient = ns.byIndex, ns.slots, ns.SetArt, ns.NewGradient
local LeftOut = ns.LeftOut

---------------------------------------------------------------------------
-- Nameplate size
---------------------------------------------------------------------------

local blizzardWidth, blizzardHeight
local isGiant = false
local sizeForbidden = false -- the game never lets this addon set the size
local sizeCalling = false -- the addon is setting the size right now
local sizeRefused = false -- the game refused during that call
local plateParts = {} -- plateParts[namePlate] = { proxy, box, bar, pinned }, or false

-- Blizzard's size, unless it's the addon's giant one.
local function NoteBlizzardSize()
    local width, height = C_NamePlate.GetNamePlateSize()
    if width and width < GIANT / 2 then blizzardWidth, blizzardHeight = width, height end
end

-- Never in combat lockdown: the game blocks it then.
local function UpdatePlateSize()
    local giant = ClickToTarget()
    if giant == isGiant or sizeForbidden or not blizzardWidth or InCombatLockdown() then return end
    sizeRefused = false
    sizeCalling = true
    local ok = pcall(C_NamePlate.SetNamePlateSize, giant and GIANT or blizzardWidth, giant and GIANT or blizzardHeight)
    sizeCalling = false
    if ok and not sizeRefused then isGiant = giant end -- a refusal comes as an event during the call
end

---------------------------------------------------------------------------
-- Nameplate parts
---------------------------------------------------------------------------

-- The Bar texture setting on a nameplate's colored bar.
local function StylePlateBar(bar)
    local art = Choice(BAR_TEXTURES, ns.db.barTexture)[4]
    bar:SetStatusBarTexture(art)
    for _, layer in ipairs(bar.layers) do SetArt(layer, art) end
    for _, layer in pairs(bar.gradient) do SetArt(layer, art) end
end

-- The enemy's bar in its reaction color, kept over its frame's darker one.
-- It belongs to the nameplate and is clipped to it, so it shows exactly
-- where a click on the frame reaches the enemy (the game won't tell addon
-- code where a nameplate is).
local function NewPlateBar(namePlate)
    local clip = CreateFrame("Frame")
    clip:SetParent(namePlate)
    clip:SetAllPoints(namePlate)
    clip:SetClipsChildren(true)
    clip:SetFrameStrata(STRATA)
    local bar = CreateFrame("StatusBar")
    bar:SetParent(clip)
    bar:SetFrameStrata(STRATA)
    bar:SetFrameLevel(byIndex[1].health:GetFrameLevel() + 1)
    bar:SetIgnoreParentAlpha(true)
    -- The fill drawn several times over itself, added on: the game fades it
    -- with the nameplate anyway. (The raid frame's fill gets a flat copy here:
    -- it's shaded to half brightness.)
    bar:SetStatusBarTexture(FLAT)
    local fill = bar:GetStatusBarTexture()
    bar.layers = {}
    for i = 2, FILL_LAYERS do
        local layer = bar:CreateTexture(nil, "ARTWORK")
        layer:SetTexture(FLAT)
        layer:SetBlendMode("ADD")
        layer:SetAllPoints(fill)
        bar.layers[i - 1] = layer
    end
    NewGradient(bar, "OVERLAY")
    StylePlateBar(bar)
    bar:Hide()
    return bar
end

local function StyleAllPlateBars()
    for _, parts in pairs(plateParts) do
        if parts and parts.bar then StylePlateBar(parts.bar) end
    end
end

-- Each nameplate's own frames: the proxy its click area is pinned to (kept on
-- its enemy's frame), the box Blizzard's bar is kept in, and the colored bar.
local function PartsFor(namePlate)
    local parts = plateParts[namePlate]
    if parts == nil then
        parts = false
        if not namePlate:IsForbidden() then
            local proxy, box = CreateFrame("Frame"), CreateFrame("Frame")
            if pcall(proxy.SetParent, proxy, namePlate) and pcall(box.SetParent, box, namePlate) then
                local ok, bar = pcall(NewPlateBar, namePlate)
                parts = { proxy = proxy, box = box, bar = ok and bar or nil }
            end
        end
        plateParts[namePlate] = parts
    end
    return parts
end

-- Not in the target of target style: a copy drawn at the nameplate's scale
-- (which changes with distance) wouldn't fit its mask.
local function SetPinned(parts, pinned)
    parts.pinned = pinned
    if parts.bar then parts.bar:SetShown(pinned and ns.db.style ~= "TOT") end
end

local function AttachBar(slot, bar)
    slot.plateBar = bar
    if bar then
        bar:ClearAllPoints()
        bar:SetAllPoints(slot.health)
    end
end

local function AnchorUnitFrame(unitFrame, box)
    unitFrame:ClearAllPoints()
    unitFrame:SetAllPoints(box)
end

-- Blizzard's bar keeps its size at the plate's bottom edge, and the game
-- stacks nameplates by that box, not the whole plate.
local function PlaceBar(namePlate)
    local parts = PartsFor(namePlate)
    if not parts or not blizzardWidth then return end
    parts.box:ClearAllPoints()
    parts.box:SetPoint("BOTTOM", namePlate, "BOTTOM")
    parts.box:SetSize(blizzardWidth, blizzardHeight)
    if namePlate.UnitFrame then pcall(AnchorUnitFrame, namePlate.UnitFrame, parts.box) end
    pcall(namePlate.SetStackingBoundsFrame, namePlate, parts.box)
end

-- With Click to target off, the boxes (still used for stacking) follow
-- Blizzard's size.
local function PlaceAllBars()
    if ClickToTarget() then
        for _, namePlate in ipairs(C_NamePlate.GetNamePlates()) do PlaceBar(namePlate) end
    elseif blizzardWidth then
        for _, parts in pairs(plateParts) do
            if parts then parts.box:SetSize(blizzardWidth, blizzardHeight) end
        end
    end
end

---------------------------------------------------------------------------
-- Click areas
---------------------------------------------------------------------------

-- Pinned onto the enemy's frame, or Blizzard's own given back. A minor enemy
-- left out of the list keeps Blizzard's. The game allows it out of combat, or
-- on the tick Blizzard set the area itself.
local function UpdateClickArea(unit)
    local slot = slots[unit]
    if not slot then return end
    local namePlate = C_NamePlate.GetNamePlateForUnit(unit)
    if not namePlate or not namePlate:CanChangeHitTestPoints() then return end
    local parts = PartsFor(namePlate)
    if not parts then return end
    if ClickToTarget() and UnitCanAttack("player", unit) and not LeftOut(unit) then
        parts.proxy:ClearAllPoints()
        parts.proxy:SetAllPoints(slot.cell)
        namePlate:SetAllHitTestPoints(parts.proxy)
        SetPinned(parts, true)
    elseif parts.pinned and namePlate.UnitFrame then
        namePlate.UnitFrame:UpdateHitTestArea(NamePlateSetupOptions) -- Blizzard's own area
        SetPinned(parts, false)
    end
end

local function UpdateAllClickAreas()
    for unit in pairs(slots) do UpdateClickArea(unit) end
end

-- Blizzard just set every click area again.
local function ResetClickAreas()
    for _, parts in pairs(plateParts) do
        if parts then SetPinned(parts, false) end
    end
    UpdateAllClickAreas()
end

-- The frames take the mouse only while Click to target is off. Sizes and
-- click areas wait for a fight to end.
local function UpdateClicking()
    for _, slot in ipairs(byIndex) do slot.cell:EnableMouse(not ClickToTarget()) end
    if InCombatLockdown() then return end
    UpdatePlateSize()
    PlaceAllBars()
    UpdateAllClickAreas()
end

-- After Blizzard gives a nameplate its unit, stretches its bar over the plate
-- and sets its click area. Plates are reused, so the colored bar may still be
-- over another frame. Options > Nameplates' preview plate comes here too, as
-- "preview", which the nameplate API refuses with an error.
local function OnNamePlateAdded(_, unit)
    if not unit:find("^nameplate%d+$") then return end
    local namePlate = C_NamePlate.GetNamePlateForUnit(unit)
    if not namePlate then return end
    local parts = PartsFor(namePlate)
    if parts then SetPinned(parts, false) end
    -- Tokens go up to nameplate150; frames only to 40.
    if slots[unit] then AttachBar(slots[unit], parts and parts.bar) end
    if ClickToTarget() then PlaceBar(namePlate) end
    UpdateClickArea(unit)
end
-- Blizzard sets its size at login and when nameplate options change.
local function OnNamePlateSizeSet()
    isGiant = false
    NoteBlizzardSize()
    PlaceAllBars()
    UpdatePlateSize()
end

local function NoteBlizzardSizeIfUnknown()
    if not blizzardWidth then NoteBlizzardSize() end
end

-- The game may name the blocked function "UNKNOWN()", so any refusal during
-- the size call counts.
local function OnActionRefused(event, addon)
    if addon == ADDON_NAME and sizeCalling then
        sizeRefused = true
        if event == "ADDON_ACTION_FORBIDDEN" then sizeForbidden = true end
    end
end

---------------------------------------------------------------------------
-- Show Offscreen Nameplates
---------------------------------------------------------------------------
-- With it on, the game hides the giant nameplates of enemies fighting you, so
-- their frames can't be clicked in combat. At a loading screen a dialog like
-- Blizzard's offers to turn it off (Keep On turns the warning setting off).
-- Not with the gamepad UI, and not in a fight.

local prompt
local asking = false -- it was on at the last loading screen, and you haven't answered

local function DialogButton(parent, text, onClick)
    local button = NewFrame("Button", parent)
    button:SetSize(128, 21) -- Blizzard's StaticPopupButtonTemplate
    button:SetNormalTexture("Interface\\Buttons\\UI-DialogBox-Button-Up")
    button:GetNormalTexture():SetTexCoord(0, 1, 0, 0.71875)
    button:SetPushedTexture("Interface\\Buttons\\UI-DialogBox-Button-Down")
    button:GetPushedTexture():SetTexCoord(0, 1, 0, 0.71875)
    button:SetHighlightTexture("Interface\\Buttons\\UI-DialogBox-Button-Highlight", "ADD")
    button:GetHighlightTexture():SetTexCoord(0, 1, 0, 0.71875)
    button:SetNormalFontObject(GameFontNormal)
    button:SetHighlightFontObject(GameFontHighlight)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- In StaticPopup's look.
local function NewPrompt()
    local frame = NewFrame("Frame", UIParent)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetWidth(320)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)
    local background = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    background:SetAtlas("UI-DialogBox-Background-Dark", true)
    background:SetPoint("TOPLEFT", 7, -7)
    background:SetPoint("BOTTOMRIGHT", -7, 7)
    local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    edge:SetAtlas("UI-DiamondDialogBox-Border", true)
    edge:SetAllPoints()
    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetWidth(290)
    text:SetPoint("TOP", 0, -16)
    text:SetText(("%s is on. While it's on, Enemy Frames can't target enemies when you click them in combat.")
        :format(UNIT_NAMEPLATES_SHOW_OFFSCREEN))
    local turnOff = DialogButton(frame, "Turn Off", function()
        frame:Hide()
        C_CVar.SetCVar(OFFSCREEN, "0")
    end)
    turnOff:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -6, 16)
    local keepOn = DialogButton(frame, "Keep On", function()
        frame:Hide()
        EnemyFramesKronosDB.warnOffscreen = false
    end)
    keepOn:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 6, 16)
    frame:SetHeight(text:GetStringHeight() + 69)
    return frame
end

local function AskAboutOffscreen()
    asking = C_CVar.GetCVarBool(OFFSCREEN)
end

-- fighting: a fight is starting (its event can come before the lockdown).
local function UpdatePrompt(fighting)
    if not C_CVar.GetCVarBool(OFFSCREEN) then asking = false end -- turned off: answered
    local show = asking and ClickToTarget() and ns.db.warnOffscreen and C_CVar.GetCVarBool(OFFSCREEN)
        and not fighting and not InCombatLockdown() and not GamepadUI()
    if show then
        prompt = prompt or NewPrompt()
        prompt:Show()
    elseif prompt then
        prompt:Hide()
    end
end

---------------------------------------------------------------------------
-- Friendly players in instances
---------------------------------------------------------------------------
-- In instances addons can't touch friendly nameplates, so with giant plates
-- their bars run across the screen and catch clicks. Blizzard's Only Show
-- Names shows just the name, which takes no clicks: it's turned on inside
-- and back off on leaving, if the addon turned it on. Setting it from addon
-- code doesn't taint Blizzard's cache of it.

local function UpdateOnlyNames()
    local ONLY_NAMES = "nameplateShowOnlyNameForFriendlyPlayerUnits"
    if InCombatLockdown() then return end
    if ClickToTarget() and IsInInstance() then
        if not EnemyFramesKronosDB.onlyNamesSet and not C_CVar.GetCVarBool(ONLY_NAMES) then
            C_CVar.SetCVar(ONLY_NAMES, "1")
            EnemyFramesKronosDB.onlyNamesSet = C_CVar.GetCVarBool(ONLY_NAMES) or nil
        end
    elseif EnemyFramesKronosDB.onlyNamesSet then
        if C_CVar.GetCVarBool(ONLY_NAMES) then C_CVar.SetCVar(ONLY_NAMES, "0") end
        EnemyFramesKronosDB.onlyNamesSet = nil
    end
end

ns.plateParts, ns.SetPinned, ns.UpdateClickArea = plateParts, SetPinned, UpdateClickArea
ns.UpdateAllClickAreas, ns.ResetClickAreas = UpdateAllClickAreas, ResetClickAreas
ns.UpdateClicking, ns.OnNamePlateAdded = UpdateClicking, OnNamePlateAdded
ns.OnNamePlateSizeSet, ns.NoteBlizzardSizeIfUnknown = OnNamePlateSizeSet, NoteBlizzardSizeIfUnknown
ns.OnActionRefused, ns.DialogButton, ns.AskAboutOffscreen = OnActionRefused, DialogButton, AskAboutOffscreen
ns.UpdatePrompt, ns.UpdateOnlyNames, ns.StyleAllPlateBars = UpdatePrompt, UpdateOnlyNames, StyleAllPlateBars
