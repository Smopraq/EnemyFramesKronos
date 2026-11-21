-- The icons on a frame: debuffs, buffs you can dispel and crowd control.
-- Aura data on enemies is secret, so Blizzard's aura container for addons
-- (CustomAuraContainerTemplate) reads it and fills in parts the addon makes.
--
-- Sections: Icons, Crowd control, Containers.

local _, ns = ...

local CC_COLOR, FrameSize, ICON_GAP, IconSize = ns.CC_COLOR, ns.FrameSize, ns.ICON_GAP, ns.IconSize
local MAX_DISPEL, TOT = ns.MAX_DISPEL, ns.TOT
local StyleAggro, UpdateCast, UpdateClassification = ns.StyleAggro, ns.UpdateCast, ns.UpdateClassification
local UpdateEnemyTarget, UpdateFade, UpdateFocus = ns.UpdateEnemyTarget, ns.UpdateFade, ns.UpdateFocus
local UpdateHealth, UpdateLook, UpdateMarker = ns.UpdateHealth, ns.UpdateLook, ns.UpdateMarker
local UpdatePower, UpdateTarget, UpdateThreat = ns.UpdatePower, ns.UpdateTarget, ns.UpdateThreat
local UpdateLevel = ns.UpdateLevel

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------

-- Like Blizzard's target frame auras: icon, stack count, dispel type border
-- and swipe. The swipe is on a frame of the addon's (the game won't move a
-- frame onto Blizzard's button), made last so a refusal leaves the rest.
local function AddIconParts(button)
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetAllPoints()
    button:SetIcon(icon)
    local count = button:CreateFontString(nil, "ARTWORK", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", 1, 0)
    count:SetJustifyH("RIGHT")
    button:SetApplicationCount(count)
    local typeBorder = button:CreateTexture(nil, "OVERLAY")
    typeBorder:SetPoint("TOPLEFT", -1, 1)
    typeBorder:SetPoint("BOTTOMRIGHT", 1, -1)
    button:AddDispelTypeTexture(typeBorder)
    local swipe = CreateFrame("Frame", nil, button)
    swipe:SetAllPoints()
    local cooldown = CreateFrame("Cooldown", nil, swipe, "CooldownFrameTemplate")
    cooldown:SetAllPoints()
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(true)
    cooldown:SetHideCountdownNumbers(true)
    button:SetDurationCooldown(cooldown)
    return swipe, cooldown
end

-- A bare number like OmniCC's: "12", "2m", "1h", rounded down. Largest first.
local function NumberFormatter()
    local down = Enum.NumericRuleFormatRounding.Down
    local formatter = C_StringUtil.CreateNumericRuleFormatter()
    formatter:SetBreakpoints({
        { threshold = 3600, format = "%dh", rounding = down, components = { { div = 3600, step = 1, rounding = down } } },
        { threshold = 60, format = "%dm", rounding = down, components = { { div = 60, step = 1, rounding = down } } },
        { threshold = 0, format = "%d", step = 1, rounding = down },
    })
    return formatter
end

-- White, yellow under a minute, orange under 10 seconds, red under 5. The
-- game counts it down from the secret times. Blizzard's seconds formatter
-- ("12s") is the fallback if the game refuses the bare number's.
local numberOptions, secondsOptions
local function TimerOptions()
    if not secondsOptions then
        local colors = C_CurveUtil.CreateColorCurve()
        if colors.SetType then colors:SetType(Enum.LuaCurveType.Step) end -- otherwise the colors blend
        colors:AddPoint(0, RED_FONT_COLOR)
        colors:AddPoint(5, ORANGE_FONT_COLOR)
        colors:AddPoint(10, YELLOW_FONT_COLOR)
        colors:AddPoint(60, WHITE_FONT_COLOR)
        local textColor = { curve = colors, property = Enum.DurationTextBindingProperty.RemainingDuration }
        local formatter = C_StringUtil.CreateSecondsFormatter()
        formatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
        formatter:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip) -- an enum, not a boolean
        formatter:SetRounding(Enum.SecondsFormatterRounding.Truncate)
        formatter:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
        formatter:SetDesiredUnitCount(1)
        secondsOptions = { textFormatter = formatter, textColor = textColor }
        local ok, numbers = pcall(NumberFormatter)
        if ok then numberOptions = { textFormatter = numbers, textColor = textColor } end
    end
    return numberOptions, secondsOptions
end

local function HandTimer(button, timer)
    local numbers, seconds = TimerOptions()
    if not (numbers and pcall(button.SetDurationText, button, timer, numbers)) then
        button:SetDurationText(timer, seconds)
    end
end

-- Above the swipe, so the swipe doesn't darken it.
local function AddTimer(button, cooldown)
    local overlay = CreateFrame("Frame", nil, button)
    overlay:SetAllPoints()
    overlay:SetFrameLevel((cooldown or button):GetFrameLevel() + 1)
    local timer = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    timer:SetPoint("CENTER", 1, 0)
    HandTimer(button, timer)
    return overlay
end

---------------------------------------------------------------------------
-- Crowd control
---------------------------------------------------------------------------

-- A blue cast-bar-like bar over the enemy's bar: icon, time left running
-- down, spell name, seconds. parent is Blizzard's button (or a test sample's
-- frame); make(kind, parent) makes the frames, on Blizzard's button directly
-- since the game won't move one onto it.
local function NewCrowdControlBar(parent, slot, make)
    local frame = make("Frame", parent)
    frame:SetFrameLevel(slot.health:GetFrameLevel() + 7) -- over the cast bar (+ 6)
    frame:SetPoint("TOPLEFT", slot.cell, "TOPLEFT", 1, -1)
    frame:SetPoint("BOTTOMRIGHT", slot.cell, "BOTTOMRIGHT", -1, 1)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT")
    icon:SetPoint("BOTTOMLEFT")
    local bar = make("StatusBar", frame)
    bar:SetPoint("TOPLEFT", icon, "TOPRIGHT")
    bar:SetPoint("BOTTOMRIGHT")
    bar:SetStatusBarTexture("ui-castingbar-filling-standard")
    bar:GetStatusBarTexture():SetDesaturated(true)
    bar:SetStatusBarColor(CC_COLOR:GetRGB())
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("ui-castingbar-background")
    background:SetAllPoints()
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetAtlas("ui-castingbar-pip")
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT")
    local timer = bar:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateCastBar")
    timer:SetPoint("RIGHT", -2, 0)
    local name = bar:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateCastBar")
    name:SetPoint("LEFT", 2, 0)
    name:SetPoint("RIGHT", timer, "LEFT", -2, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    return { frame = frame, icon = icon, bar = bar, spark = spark, name = name, timer = timer }
end

local function SizeCrowdControlBar(cc)
    local _, height = FrameSize()
    height = height - 2
    cc.icon:SetWidth(height)
    cc.spark:SetSize(4, height)
end

local function MadeOn(kind, parent)
    return CreateFrame(kind, nil, parent)
end

-- The addon's parts on Blizzard's buttons, kept here, not on the buttons.
local iconParts = {}

-- A crowd control bar's button stays 1x1 in a corner, so it doesn't take the
-- clicks meant for the enemy.
local function ApplyIconLook(button, parts)
    if parts.cc then
        button:SetSize(1, 1)
        SizeCrowdControlBar(parts.cc)
        return
    end
    button:SetSize(IconSize(), IconSize())
    if parts.timer then
        parts.timer:SetShown(ns.db.showTimer)
        parts.timer:SetScale(ns.db.timerSize)
    end
    if parts.swipe then parts.swipe:SetShown(ns.db.showSwipe) end
end

-- Called by Blizzard's code for each button it makes. Each part is set up on
-- its own, so one the game refuses doesn't take the others with it.
local function IconSetup()
    return function(button)
        local parts = {}
        iconParts[button] = parts
        local ok, swipe, cooldown = pcall(AddIconParts, button)
        if ok then parts.swipe = swipe end
        local timerOk, timer = pcall(AddTimer, button, ok and cooldown or nil)
        if timerOk then parts.timer = timer end
        pcall(ApplyIconLook, button, parts)
    end
end

local function CrowdControlSetup(slot)
    return function(button)
        local parts = {}
        iconParts[button] = parts
        local ok, cc = pcall(NewCrowdControlBar, button, slot, MadeOn)
        if not ok then return end
        parts.cc = cc
        pcall(button.SetIcon, button, cc.icon)
        pcall(button.SetDurationBar, button, cc.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        pcall(button.SetSpellName, button, cc.name)
        pcall(HandTimer, button, cc.timer)
        pcall(ApplyIconLook, button, parts)
    end
end

---------------------------------------------------------------------------
-- Containers
---------------------------------------------------------------------------

-- It sizes itself to its icons, in a row growing right, and shrinks to
-- almost nothing with none.
local function NewContainer(slot)
    local container = CreateFrame("AuraContainer", nil, nil, "CustomAuraContainerTemplate")
    container:SetParent(slot.cell)
    container:SetFrameLevel(slot.health:GetFrameLevel() + 3) -- above the bar and the name
    container:SetUnit(slot.unit)
    container:SetFlowLayoutAnchorPoint("TOPLEFT")
    container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
    return container
end

local function LayoutIcons(container, key, size)
    container:SetAuraGroupLayout(key, { elementWidth = size, elementHeight = size, elementSpacing = 1 })
end

-- Yours or everyone's. With Show crowd control on, crowd control shows on
-- its own, so it's left out here ("!" negates a filter word).
local function DebuffFilter()
    local filter = ns.db.debuffsFrom == "ANY" and "HARMFUL" or "HARMFUL|PLAYER"
    if ns.db.showCC then filter = filter .. "|!CROWD_CONTROL" end
    return filter
end

local function NewDebuffs(slot)
    local container = NewContainer(slot)
    container:AddAuraGroup("mine", DebuffFilter(), {
        maxFrameCount = ns.db.maxDebuffs,
        initializeFrame = IconSetup(),
        layout = { elementWidth = IconSize(), elementHeight = IconSize(), elementSpacing = 1 },
    })
    return container
end

-- Buffs your group can dispel, enrages too.
local function NewDispellable(slot)
    local container = NewContainer(slot)
    container:AddAuraGroup("dispel", "HELPFUL|RAID_PLAYER_DISPELLABLE", {
        maxFrameCount = MAX_DISPEL,
        initializeFrame = IconSetup(),
        layout = { elementWidth = IconSize(), elementHeight = IconSize(), elementSpacing = 1 },
    })
    return container
end

-- With Only breakable crowd control on, the bar is for crowd control that
-- breaks on damage and the icon left of the bar for the rest (stuns: you can
-- still hit those). No filter or flag says which ones break, so it's a list
-- of spell IDs: every rank of the classic spells, then Retail's. Blizzard
-- matches spell IDs only for debuffs on enemies, which these are.
local CrowdControlFilters
do
    local breakable = {}
    for _, id in ipairs({
        118, 12824, 12825, 12826, 28270, 28271, 28272, -- Polymorph (and Cow, Turtle, Pig)
        6770, 2070, 11297, -- Sap
        1776, 1777, 8629, 11285, 11286, -- Gouge
        2094, -- Blind
        5782, 6213, 6215, -- Fear
        5484, 17928, -- Howl of Terror
        6358, -- Seduction
        8122, 8124, 10888, 10890, -- Psychic Scream
        5246, 20511, -- Intimidating Shout
        2637, 18657, 18658, -- Hibernate
        3355, 14308, 14309, -- Freezing Trap
        19386, 24132, 24133, -- Wyvern Sting
        1513, 14326, 14327, -- Scare Beast
        19503, -- Scatter Shot
        2878, 5627, 10326, -- Turn Undead
        20066, -- Repentance
        9484, 9485, 10955, -- Shackle Undead
        -- Retail
        61025, 61305, 61721, 61780, 126819, 161353, 161354, 161355, 161372, 277787, 277792, 321395, 391622,
        460392, 383121, -- Polymorph's other animals, Mass Polymorph
        51514, 210873, 211004, 211010, 211015, 269352, 277778, 277784, 309328, -- Hex
        118699, -- Fear
        115078, -- Paralysis
        217832, -- Imprison
        360806, -- Sleep Walk
        31661, -- Dragon's Breath
        99, -- Incapacitating Roar (on Forever it's Demoralizing Roar, which isn't crowd control)
        105421, -- Blinding Light
        207167, -- Blinding Sleet
        115268, -- Mesmerize
        213691, -- Scatter Shot
    }) do
        breakable[id] = true
    end
    local function Filters(icon)
        if icon then return { excludeSpellIDs = breakable } end
        return ns.db.ccBreakableOnly and { includeSpellIDs = breakable } or {}
    end
    -- Only from players and pets: the game counts a monster's own transform
    -- (a Druid of the Fang's Serpent Form) as crowd control on it too.
    function CrowdControlFilters(icon)
        local filters = Filters(icon)
        filters.isFromPlayerOrPlayerPet = true
        return filters
    end
end

-- key "crowdControl": the bar over the bar; "crowdControlIcon": the icon
-- left of it.
local function NewCrowdControl(slot, key)
    local icon = key == "crowdControlIcon"
    local container = NewContainer(slot)
    if icon then
        container:SetPoint("RIGHT", slot.cell, "LEFT", -ICON_GAP, 0)
    else
        container:SetPoint("TOPLEFT", slot.cell)
    end
    container:AddAuraGroup(icon and "ccIcon" or "cc", "HARMFUL|CROWD_CONTROL", {
        maxFrameCount = 1,
        initializeFrame = icon and IconSetup() or CrowdControlSetup(slot),
        layout = icon and { elementWidth = IconSize(), elementHeight = IconSize(), elementSpacing = 1 }
            or { elementWidth = 1, elementHeight = 1, elementSpacing = 0 },
        candidateFilters = CrowdControlFilters(icon),
    })
    return container
end

-- Right of the bar: debuffs, then buffs you can dispel. In the target of
-- target style, right of the frame's top.
local AURA_ROW = { "debuffs", "dispellable" }
local function PlaceAuras(slot)
    local previous = slot.cell
    for _, key in ipairs(AURA_ROW) do
        local container = slot[key]
        if container and container:IsShown() then
            container:ClearAllPoints()
            if ns.db.style ~= "TOT" then
                container:SetPoint("LEFT", previous, "RIGHT", ICON_GAP, 0)
            elseif previous == slot.cell then
                container:SetPoint("TOPLEFT", previous, "TOPRIGHT", ICON_GAP, TOT.auraY)
            else
                container:SetPoint("TOPLEFT", previous, "TOPRIGHT", ICON_GAP, 0)
            end
            previous = container
        end
    end
end

-- Made the first time it's needed (false: the game refused it). A container
-- only listens for auras while enabled and shown.
local function UpdateContainer(slot, key, on, new)
    if on and slot[key] == nil then
        local ok, container = pcall(new, slot, key)
        slot[key] = ok and container or false
    end
    local container = slot[key]
    if container then
        container:SetShown(on)
        container:SetEnabled(on)
        if on then container:UpdateAllAuras() end
    end
end

-- The Debuffs shown setting on a debuff row made before it changed.
local function CountDebuffs(slot)
    if slot.debuffs then slot.debuffs:SetAuraGroupMaxFrameCount("mine", ns.db.maxDebuffs) end
end

local function UpdateAuras(slot)
    UpdateContainer(slot, "debuffs", ns.db.showDebuffs, NewDebuffs)
    UpdateContainer(slot, "dispellable", ns.db.showDispellable, NewDispellable)
    UpdateContainer(slot, "crowdControl", ns.db.showCC, NewCrowdControl)
    UpdateContainer(slot, "crowdControlIcon", ns.db.showCC and ns.db.ccBreakableOnly, NewCrowdControl)
    PlaceAuras(slot)
end

-- Everything on a frame, for an enemy that just joined.
local function UpdateSlot(slot)
    UpdateLook(slot)
    StyleAggro(slot)
    UpdateMarker(slot)
    UpdateHealth(slot)
    UpdateThreat(slot)
    UpdateTarget(slot)
    UpdateFocus(slot)
    UpdateClassification(slot)
    UpdateLevel(slot)
    UpdateEnemyTarget(slot)
    UpdateFade(slot)
    UpdatePower(slot)
    UpdateAuras(slot)
    UpdateCast(slot)
end

ns.NewCrowdControlBar, ns.SizeCrowdControlBar, ns.iconParts = NewCrowdControlBar, SizeCrowdControlBar, iconParts
ns.ApplyIconLook, ns.LayoutIcons, ns.DebuffFilter = ApplyIconLook, LayoutIcons, DebuffFilter
ns.CrowdControlFilters, ns.UpdateAuras, ns.UpdateSlot = CrowdControlFilters, UpdateAuras, UpdateSlot
ns.CountDebuffs = CountDebuffs
