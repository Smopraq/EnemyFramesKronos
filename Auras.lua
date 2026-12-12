-- The icons on a frame: debuffs, buffs you can dispel and crowd control.
-- The 12.x version filled them through Blizzard's aura container, which
-- 1.14.2 doesn't have; here they come from UnitAura, and the icons are the
-- addon's own.
--
-- On this client (and a 1.12.1 server) UnitAura often has no duration for
-- an enemy's auras: LibClassicDurations (embedded in libs\, as Kui
-- Nameplates uses it) rebuilds them from the combat log, by spell name.
-- 1.14.2 has no crowd control filter either: crowd control is known by
-- name (GetSpellInfo of the spells below, so it works in every language).
--
-- Sections: Spells, Icons, Crowd control bar, Gathering, Showing, Events.

local _, ns = ...

local CC_COLOR, ICON_GAP, IconSize, MAX_DISPEL = ns.CC_COLOR, ns.ICON_GAP, ns.IconSize, ns.MAX_DISPEL
local NewGlow, ApplyFont, PlaceTwoLines = ns.NewGlow, ns.ApplyFont, ns.PlaceTwoLines
local CAST_TEXTURE, CAST_SPARK, CAST_BACK = ns.CAST_TEXTURE, ns.CAST_SPARK, ns.CAST_BACK
local StyleAggro, UpdateCast, UpdateClassification = ns.StyleAggro, ns.UpdateCast, ns.UpdateClassification
local UpdateEnemyTarget, UpdateFade, UpdateFocus = ns.UpdateEnemyTarget, ns.UpdateFade, ns.UpdateFocus
local UpdateHealth, UpdateLook, UpdateMarker = ns.UpdateHealth, ns.UpdateLook, ns.UpdateMarker
local UpdatePower, UpdateTarget, UpdateThreat = ns.UpdatePower, ns.UpdateTarget, ns.UpdateThreat
local UpdateLevel, byIndex = ns.UpdateLevel, ns.byIndex
if not (UpdateLook and NewGlow) then return end -- (a file before this one didn't load)

local LCD = LibStub and LibStub("LibClassicDurations", true)

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

-- Crowd control that breaks on damage: it covers the bar (every rank of the
-- classic spells, the 12.x version's list). Names, not IDs: this client's
-- combat log has no spell IDs, and one name covers all ranks.
local BREAKABLE_IDS = {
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
}
-- The rest of the crowd control: stuns, silences, horror. You can still hit
-- those, so with Only breakable crowd control on they're an icon left of the
-- bar. (The 12.x version had the game's crowd control filter; this list is
-- the classic spells it would catch.)
local OTHER_CC_IDS = {
    1833, -- Cheap Shot
    408, 8643, -- Kidney Shot
    853, 5588, 5589, 10308, -- Hammer of Justice
    5211, 6798, 8983, -- Bash
    9005, -- Pounce
    7922, -- Charge Stun
    20253, -- Intercept Stun
    12809, -- Concussion Blow
    12798, -- Revenge Stun
    5530, -- Mace Stun Effect
    20549, -- War Stomp
    24394, -- Intimidation
    19410, -- Improved Concussive Shot
    12355, -- Impact
    15269, -- Blackout
    16922, -- Starfire Stun
    18093, -- Pyroclasm
    22703, -- Inferno Effect
    6789, 17925, 17926, -- Death Coil
    18469, -- Counterspell - Silenced
    18425, -- Kick - Silenced
    15487, -- Silence
}
-- Classic has no Enrage dispel type: the buffs a Hunter's Tranquilizing Shot
-- removes go by name (with the English names, in case an ID is off).
local ENRAGE_IDS, ENRAGE_NAMES = { 8269, 8599, 19451 }, { "Frenzy", "Enrage" }

local breakable, otherCC, enrage -- name sets, made on first use (spell data is there by then)
local function NameSet(ids, names)
    local set = {}
    for _, id in ipairs(ids) do
        local name = GetSpellInfo(id)
        if name then set[name] = true end
    end
    for _, name in ipairs(names or {}) do set[name] = true end
    return set
end
local function Sets()
    if not breakable then
        breakable, otherCC, enrage = NameSet(BREAKABLE_IDS), NameSet(OTHER_CC_IDS), NameSet(ENRAGE_IDS, ENRAGE_NAMES)
    end
end

-- Blizzard's debuff colors (DebuffTypeColor); enrages in an angry orange.
local TYPE_COLORS = {
    Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
    Enrage = { 1, 0.35, 0.1 },
}

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------
-- Like the original's (Blizzard's target frame auras): the icon, cropped,
-- in the bar's own thin black edge; the stack count in the corner.
-- (L, optional: Timer numbers) the time left in outlined numbers, on the
-- icon (bottom middle) or beside it on its outer side.
-- (L: an IceHUD-like clock) in the last 10 seconds a thin light
-- ring runs out round the shape's edge (media\icon_<shape>_ring), clockwise
-- from the top; the art itself stays clear. With it, the last 3 seconds
-- also show a small red number at the bottom (L).
-- A debuff with a dispel type, and a buff you can dispel, get a soft glow of
-- the type's color inside the edge instead of a hard colored border.

local timed = {} -- timed[cc]: crowd control bars whose time left the ticker counts down
local ticker = CreateFrame("Frame")
ticker:Hide()

-- (L: a white rim round every icon) the icon files' own light bevel reaches
-- past the usual 8% crop: cut 11% off a side.
local CROP_IN, CROP_OUT = 0.11, 0.89

-- (L: a distinctive shape per kind, no color coding) the icon's shape
-- (media\icon_<shape>: its thin dark edge; _mask: the art, a ring inside
-- it; _glow: a soft glow inside the ring) and its legend label.
local LOOKS = {
    BUFF = { "hexagon", "Buff" }, -- active effects on them (buffs, class skill effects)
    CONSUME = { "circle", "Consumable" }, -- potions, healthstones, runes
    ENGI = { "diamond", "Engineering" },
    GEAR = { "shield", "Gear" }, -- trinkets and gear
    SKILL = { "square", "Cooldown" }, -- class cooldowns
    CC = { "triangle", "CC" }, -- crowd control
    DEBUFF = { "octagon", "Debuff" }, -- other debuffs
}
local LEGEND = { "BUFF", "CONSUME", "ENGI", "GEAR", "SKILL", "CC", "DEBUFF" }
local ACTIVE_GLOW = { 1, 0.95, 0.85, 0.45 } -- (an active effect: soft, neutral)
local SHAPES = "Interface\\AddOns\\EnemyFramesKronos\\media\\icon_"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local SWEEP = 10 -- (L: the clock runs in the last 10 seconds only)
local SWEEP_COLOR = { 1, 0.9, 0.6, 1 } -- (a warm light ring on the dark edge)
local function SetShape(icon, shape)
    if icon.shape == shape then return end
    icon.shape = shape
    local file = SHAPES .. shape
    icon.edge:SetTexture(file)
    icon.shadow:SetTexture(file .. "_shadow")
    icon.glowTexture:SetTexture(file .. "_glow")
    if icon.mask then
        icon.mask:SetTexture(file .. "_mask", CLAMP, CLAMP)
    end
    local r, g, b, a = unpack(SWEEP_COLOR)
    icon.cooldown:SetSwipeTexture(file .. "_ring", r, g, b, a)
    icon.cooldown:SetSwipeColor(r, g, b, a)
end
local function SetGlowColor(glow, r, g, b, a) glow.texture:SetVertexColor(r, g, b, a or 1) end

-- (L) hovering an icon names it: its name, its dispel type, what it is and
-- its time left. Read once on entering: nothing runs while it's open.
local function Clock(left)
    if left >= 60 then return ("%dm %ds"):format(left / 60, left % 60) end
    return ("%ds"):format(math.ceil(left))
end
local function IconEnter(icon)
    icon:EnableMouseWheel(ns.testing and true or false) -- (config mode: the wheel still sizes the frames over an icon)
    if not icon.auraName then return end
    GameTooltip:SetOwner(icon, "ANCHOR_TOP")
    GameTooltip:SetText(icon.auraName, 1, 1, 1)
    local color = TYPE_COLORS[icon.auraType or ""]
    if color then GameTooltip:AddLine(icon.auraType, color[1], color[2], color[3]) end
    local cooldown = icon.tip == "Cooldown"
    if icon.tip and not cooldown then GameTooltip:AddLine(icon.tip, 0.75, 0.75, 0.75) end
    local left = icon.frozen or (icon.expiration and icon.expiration > 0 and icon.expiration - GetTime()) or 0
    if left > 0 then
        GameTooltip:AddLine(cooldown and ("Ready in " .. Clock(left)) or (Clock(left) .. " left"), 1, 0.82, 0)
    end
    GameTooltip:Show()
end
local function IconLeave() GameTooltip:Hide() end
local function IconWheel(_, delta) if ns.WheelScale then ns.WheelScale(delta) end end

local function NewIcon(parent)
    local icon = CreateFrame("Frame", nil, parent)
    icon:EnableMouse(true) -- (beside the bar, never over it: the bar's click to target stays free)
    icon:SetScript("OnEnter", IconEnter)
    icon:SetScript("OnLeave", IconLeave)
    icon:SetScript("OnMouseWheel", IconWheel)
    local shadow = icon:CreateTexture(nil, "BACKGROUND", nil, -8) -- (a soft shadow round the shape: StyleIcon sizes it)
    shadow:SetVertexColor(0, 0, 0, 0.6)
    icon.shadow = shadow
    local edge = icon:CreateTexture(nil, "BACKGROUND") -- (the shape's thin dark edge: SetShape)
    edge:SetAllPoints()
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetTexCoord(CROP_IN, CROP_OUT, CROP_IN, CROP_OUT)
    if icon.CreateMaskTexture and texture.AddMaskTexture then -- (the art cut to the shape, inside its edge)
        texture:SetAllPoints()
        local mask = icon:CreateMaskTexture()
        mask:SetAllPoints()
        texture:AddMaskTexture(mask)
        icon.mask = mask
    else
        texture:SetPoint("TOPLEFT", 1, -1)
        texture:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    -- (L: icons "superbright") the art as Blizzard draws it: no added copy
    -- in ADD blend on top (that lifted it to 135% and burned the colors).
    local cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cooldown:SetAllPoints(texture)
    cooldown:SetReverse(false) -- (the ring is the time left: it runs out clockwise)
    cooldown:SetDrawEdge(false)
    if cooldown.SetDrawBling then cooldown:SetDrawBling(false) end
    cooldown:SetHideCountdownNumbers(true)
    cooldown.noCooldownCount = true -- (OmniCC: no numbers on these icons)
    cooldown:Hide() -- (until the last 10 seconds: ArmSweep)
    cooldown:SetFrameLevel(icon:GetFrameLevel() + 1)
    local glow = CreateFrame("Frame", nil, icon) -- (a soft glow inside the shape's edge)
    glow:SetAllPoints()
    glow:SetFrameLevel(icon:GetFrameLevel() + 2)
    glow.texture = glow:CreateTexture(nil, "OVERLAY")
    glow.texture:SetAllPoints()
    glow.SetGlowColor = SetGlowColor
    glow:Hide() -- (until ShowIcon gives it a color)
    -- The stack count over the ring and the glow.
    local overlay = CreateFrame("Frame", nil, icon)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(icon:GetFrameLevel() + 3)
    local count = overlay:CreateFontString(nil, "OVERLAY")
    count:SetPoint("BOTTOMRIGHT", 2, -1)
    count:SetJustifyH("RIGHT")
    count:SetShadowOffset(1, -1)
    count:SetShadowColor(0, 0, 0, 1)
    local timer = overlay:CreateFontString(nil, "OVERLAY") -- (Timer numbers: StyleIcon, Layout place it)
    timer:SetShadowOffset(1, -1)
    timer:SetShadowColor(0, 0, 0, 1)
    icon.timer = timer
    -- A new aura fades in.
    local fade = icon:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0)
    alpha:SetToAlpha(1)
    alpha:SetDuration(0.2)
    alpha:SetSmoothing("OUT")
    icon.texture, icon.cooldown, icon.glow, icon.count, icon.fade = texture, cooldown, glow, count, fade
    icon.edge, icon.glowTexture = edge, glow.texture
    edge:SetVertexColor(0, 0, 0, 1)
    SetShape(icon, "square")
    icon.isBar = false
    icon:Hide()
    return icon
end

-- The clock (L): no ticker. One C_Timer.After starts the ring 10 seconds
-- before the end; a test sample's loop gets one at its end to start over.
-- icon.sweep counts arms, so a timer left over from an older aura on the
-- same icon does nothing.
local ArmSweep

-- Timer numbers (L, optional). The original's colors: white, yellow under a
-- minute, orange under 10 seconds, red under 5. "12", "2m", "1h": seconds
-- rounded up (never a "0"), minutes and hours down. No ticker either: one
-- C_Timer.After to the next moment the number or its color changes.
local function TimeColor(left)
    if left < 5 then return 1, 0.1, 0.1 end
    if left < 10 then return 1, 0.5, 0.1 end
    if left < 60 then return 1, 0.82, 0 end
    return 1, 1, 1
end
local LAST = 3 -- (Timer numbers Off: the number in the last 3 seconds only)
local function ShowNumbers(icon, arm)
    local timer = icon.timer
    local left = icon.frozen or (icon.expiration - GetTime())
    if left <= 0 then timer:SetText("") return end
    if left >= 3600 then timer:SetFormattedText("%dh", left / 3600)
    elseif left >= 60 then timer:SetFormattedText("%dm", left / 60)
    else timer:SetFormattedText("%d", math.ceil(left)) end
    timer:SetTextColor(TimeColor(left))
    if icon.frozen then return end
    local unit = left >= 3600 and 3600 or left >= 60 and 60 or 1
    local wait = left - unit * math.floor(left / unit)
    if wait < 0.01 then wait = wait + unit end
    C_Timer.After(wait + 0.01, function()
        if icon.sweep == arm and icon:IsShown() then ShowNumbers(icon, arm) end
    end)
end

local function StartSweep(icon)
    local cooldown = icon.cooldown
    -- (Paused before it's set, as Blizzard's CooldownFrame_SetDisplayAsPercentage does.)
    if icon.frozen then
        cooldown:Pause()
        cooldown:SetCooldown(GetTime() - (SWEEP - icon.frozen), SWEEP)
    else
        cooldown:Resume()
        cooldown:SetCooldown(icon.expiration - SWEEP, SWEEP)
    end
    cooldown:Show()
end
ArmSweep = function(icon)
    local arm = (icon.sweep or 0) + 1
    icon.sweep = arm
    local cooldown = icon.cooldown
    cooldown:Clear()
    cooldown:Hide()
    icon.timer:SetText("")
    if not (icon.duration > 0 and icon.expiration > 0) then return end
    if ns.db.timerText ~= "OFF" then ShowNumbers(icon, arm)
    else -- (L: with the clock, the number too in the last 3 seconds, small and red)
        local left = icon.frozen or (icon.expiration - GetTime())
        if left <= LAST then ShowNumbers(icon, arm)
        elseif not icon.frozen then
            C_Timer.After(left - LAST + 0.01, function()
                if icon.sweep == arm and icon:IsShown() then ShowNumbers(icon, arm) end
            end)
        end
    end
    if icon.frozen then
        if ns.db.showSwipe and icon.frozen <= SWEEP then StartSweep(icon) end
        return
    end
    local left = icon.expiration - GetTime()
    if ns.db.showSwipe then
        if left <= SWEEP then
            if left > 0 then StartSweep(icon) end
        else
            C_Timer.After(left - SWEEP, function()
                if icon.sweep == arm and icon:IsShown() then StartSweep(icon) end
            end)
        end
    end
    if icon.loop then
        C_Timer.After(math.max(0, left), function()
            if icon.sweep ~= arm or not icon:IsShown() then return end
            icon.expiration = math.max(icon.expiration, GetTime() - 0.05) + icon.duration
            ArmSweep(icon)
        end)
    end
end

-- The numbers' font size beside the icons: one for all, from Icon size,
-- so every grid step is as wide (Layout).
local function BesideFontSize()
    return math.max(8, math.floor(IconSize() * 0.56 * ns.db.timerSize + 0.5))
end

-- Size and fonts, from the Icon size and Timer size settings.
local function StyleIcon(icon, size)
    size = size or IconSize()
    icon:SetSize(size, size)
    local spill = size * 0.125 -- (the shadow file: the shape in its middle 80%)
    icon.shadow:ClearAllPoints()
    icon.shadow:SetPoint("TOPLEFT", -spill, spill)
    icon.shadow:SetPoint("BOTTOMRIGHT", spill, -spill)
    local numbers = NumberFontNormal and NumberFontNormal:GetFont() or STANDARD_TEXT_FONT
    icon.count:SetFont(numbers, math.max(7, math.floor(size * 0.42 + 0.5)), "OUTLINE")
    local timer = icon.timer
    if ns.db.timerText == "BESIDE" then
        timer:SetFont(numbers, BesideFontSize(), "THICKOUTLINE") -- (placed by Layout)
    else -- (Off: the last 3 seconds only, small like the stack count so the art stays clear)
        if ns.db.timerText == "OFF" then
            timer:SetFont(numbers, math.max(7, math.floor(size * 0.42 + 0.5)), "OUTLINE")
        else
            timer:SetFont(numbers, math.max(8, math.floor(size * 0.56 * ns.db.timerSize + 0.5)), "THICKOUTLINE")
        end
        timer:ClearAllPoints()
        timer:SetPoint("BOTTOM", 1, 1) -- (L: bottom middle of the icon)
        timer:SetJustifyH("CENTER")
    end
end

-- aura: { name, icon, count, kind ("Magic", ..., "Enrage" or nil), duration,
-- expiration, frozen (seconds left that stay: /efkc still), loop (a
-- test sample's: starts over at its end) }.
local function ShowIcon(icon, aura)
    local fresh = not icon:IsShown() or icon.auraName ~= aura.name or icon.auraIcon ~= aura.icon
    icon.auraName, icon.auraIcon = aura.name, aura.icon
    icon.auraType, icon.tip = aura.kind, aura.tip -- (the tooltip: IconEnter)
    icon.texture:SetTexture(aura.icon)
    -- (L: tell the kinds apart) its 1 px edge in the kind's color (red crowd
    -- control, green consumable, orange engineering), black if none. The
    -- art stays in full color (L).
    local look = LOOKS[aura.look or ""]
    SetShape(icon, look and look[1] or "square")
    icon.count:SetText(aura.count and aura.count > 1 and aura.count or "")
    local color = TYPE_COLORS[aura.kind or ""]
    if color then icon.glow:SetGlowColor(color[1], color[2], color[3], 0.7) end
    icon.glow:SetShown(color ~= nil)
    local duration, expiration = aura.duration or 0, aura.expiration or 0
    -- (Shown again with the same time: its clock runs on as it is.)
    local same = not fresh and icon.duration == duration and icon.expiration == expiration
        and icon.frozen == aura.frozen and icon.loop == aura.loop and icon.sweepOn == ns.db.showSwipe
        and icon.textOn == ns.db.timerText
    icon.duration, icon.expiration, icon.loop, icon.frozen = duration, expiration, aura.loop, aura.frozen
    icon.sweepOn, icon.textOn = ns.db.showSwipe, ns.db.timerText
    if not same then ArmSweep(icon) end
    icon:Show()
    if fresh then icon.fade:Play() end
end

local function HideIcon(icon)
    icon:Hide()
    icon.auraName = nil
    icon.sweep = (icon.sweep or 0) + 1 -- (its timers stop)
    icon.cooldown:Clear()
end

---------------------------------------------------------------------------
-- Crowd control bar
---------------------------------------------------------------------------
-- Over the enemy's bar, like a cast bar and built like one (the original's
-- was a blue cast bar): icon, a blue fill running down with the time left,
-- the spell's name with the enemy's under it, and the seconds. A soft light
-- blue glow inside its edge tells it apart from a cast at a glance.

local function NewCrowdControlBar(slot)
    local frame = CreateFrame("Frame", nil, slot.cell)
    frame:SetFrameLevel(slot.health:GetFrameLevel() + 12) -- over the cast bar (+ 10)
    frame:SetPoint("TOPLEFT", slot.cell, "TOPLEFT", 1, -1)
    frame:SetPoint("BOTTOMRIGHT", slot.cell, "BOTTOMRIGHT", -1, 1)
    frame:Hide()
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT")
    icon:SetPoint("BOTTOMLEFT")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetPoint("TOPLEFT", icon, "TOPRIGHT")
    bar:SetPoint("BOTTOMRIGHT")
    if ns.AddTextShade then ns.AddTextShade(bar) end
    bar:SetStatusBarTexture(CAST_TEXTURE)
    bar:SetStatusBarColor(CC_COLOR.r, CC_COLOR.g, CC_COLOR.b, 1)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(unpack(CAST_BACK))
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(CAST_SPARK)
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT")
    local glow = NewGlow(bar, frame, 0.55, 0.8, 1, 0.5, 5, true, true)
    glow:SetFrameLevel(bar:GetFrameLevel() + 1)
    local texts = CreateFrame("Frame", nil, bar)
    texts:SetAllPoints()
    texts:SetFrameLevel(bar:GetFrameLevel() + 2)
    local timer = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    timer:SetPoint("RIGHT", -3, 0)
    timer:SetTextColor(1, 0.82, 0)
    local text = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    local who = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    who:SetJustifyH("LEFT")
    who:SetWordWrap(false)
    who:SetTextColor(0.82, 0.82, 0.85)
    local fade = frame:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0)
    alpha:SetToAlpha(1)
    alpha:SetDuration(0.2)
    alpha:SetSmoothing("OUT")
    return { frame = frame, icon = icon, bar = bar, spark = spark, text = text, who = who, timer = timer, fade = fade,
        isBar = true }
end

local function StyleCrowdControlBar(cc)
    local height = ns.db.barHeight - 2
    cc.icon:SetWidth(height)
    cc.spark:SetSize(height, height * 2)
    for _, text in ipairs({ cc.text, cc.timer }) do
        ApplyFont(text, GameFontHighlightSmall, true)
        local file, size = text:GetFont()
        text:SetFont(file, size, "OUTLINE")
    end
    ApplyFont(cc.who, GameFontHighlightSmall, true)
    local file, size = cc.who:GetFont()
    cc.who:SetFont(file, math.max(7, size - 2), "OUTLINE")
    -- PlaceTwoLines anchors to the text's parent: here the texts frame,
    -- which covers the bar.
    PlaceTwoLines(cc.text, cc.who, cc.timer, height)
end

local function ShowBarTime(cc, left)
    cc.bar:SetValue(left)
    local text = left >= 10 and ("%d"):format(left) or ("%.1f"):format(math.max(0, left))
    if text ~= cc.shownText then
        cc.shownText = text
        cc.timer:SetText(text)
    end
end

local function ShowCrowdControlBar(slot, cc, aura)
    local frame = cc.frame
    local fresh = not frame:IsShown() or cc.auraName ~= aura.name
    cc.auraName = aura.name
    cc.icon:SetTexture(aura.icon)
    cc.text:SetText(aura.name)
    cc.who:SetText(slot.name:GetText())
    local duration, expiration = aura.duration or 0, aura.expiration or 0
    cc.duration, cc.expiration, cc.loop, cc.frozen = duration, expiration, aura.loop, aura.frozen
    cc.shownText = nil
    if duration > 0 and expiration > 0 then
        cc.bar:SetMinMaxValues(0, duration)
        cc.spark:Show()
        cc.timer:Show()
        ShowBarTime(cc, aura.frozen or (expiration - GetTime()))
        timed[cc] = not aura.frozen or nil
        if not aura.frozen then ticker:Show() end
    else -- (no duration known: full, no seconds)
        cc.bar:SetMinMaxValues(0, 1)
        cc.bar:SetValue(1)
        cc.spark:Hide()
        cc.timer:Hide()
        timed[cc] = nil
    end
    frame:Show()
    if fresh then cc.fade:Play() end
end

local function HideCrowdControlBar(cc)
    cc.frame:Hide()
    cc.auraName = nil
    timed[cc] = nil
end

-- The crowd control bars run smoothly every frame while one is shown (the
-- icons have no numbers: their clock is ArmSweep). A test sample's bar
-- starts over at its end.
ticker:SetScript("OnUpdate", function()
    local now = GetTime()
    local any = false
    for widget in pairs(timed) do
        if not widget.frame:IsVisible() then
            timed[widget] = nil
        else
            any = true
            if widget.loop and now >= widget.expiration then
                widget.expiration = now + widget.duration
            end
            ShowBarTime(widget, widget.expiration - now)
        end
    end
    if not any then ticker:Hide() end
end)

---------------------------------------------------------------------------
-- Gathering
---------------------------------------------------------------------------

-- Your debuffs on each enemy, from the combat log: on this server the game
-- may not say who cast an enemy's aura. mine[guid][spell name] = true.
local mine = {}
local playerGUID

local function IsMine(caster, guid, name)
    if caster == "player" then return true end
    local spells = guid and mine[guid]
    return spells and spells[name] or false
end

-- The game's duration, or LibClassicDurations' (by the spell's ID, or by
-- its name: this server's spell IDs may be missing or another rank's).
local function FillDuration(unit, name, spellId, caster, duration, expiration)
    if (duration and duration > 0) or not LCD then return duration, expiration end
    local ids = { spellId and spellId > 0 and spellId or nil, LCD:GetLastRankSpellIDByName(name) }
    for i = 1, 2 do
        local id = ids[i]
        if id then
            local ok, newDuration, newExpiration = pcall(LCD.GetAuraDurationByUnitDirect, unit, id, caster, name)
            if ok and newDuration then return newDuration, newExpiration end
        end
    end
    return duration, expiration
end

-- An enemy's auras, in the game's order: harmful ones (with whether they're
-- yours), then helpful ones.
local function Gather(unit)
    local harmful, helpful, guid = {}, {}, UnitGUID(unit)
    for i = 1, 40 do
        local name, icon, count, kind, duration, expiration, caster, _, _, spellId = UnitAura(unit, i, "HARMFUL")
        if not name then break end
        duration, expiration = FillDuration(unit, name, spellId, caster, duration, expiration)
        harmful[#harmful + 1] = { name = name, icon = icon, count = count, kind = kind, duration = duration,
            expiration = expiration, mine = IsMine(caster, guid, name) }
    end
    -- Enemy players' buffs: LibClassicDurations reads them from a tooltip
    -- where the game gives none. (It errors on an aura with no spell ID: then
    -- the game's own answer.)
    for i = 1, 40 do
        local ok, name, icon, count, kind, duration, expiration, caster, _, _, spellId = false
        if LCD then ok, name, icon, count, kind, duration, expiration = pcall(LCD.UnitAuraWithBuffs, unit, i, "HELPFUL") end
        if not ok then
            name, icon, count, kind, duration, expiration, caster, _, _, spellId = UnitAura(unit, i, "HELPFUL")
            if name then duration, expiration = FillDuration(unit, name, spellId, caster, duration, expiration) end
        end
        if not name then break end
        helpful[#helpful + 1] = { name = name, icon = icon, count = count, kind = kind, duration = duration,
            expiration = expiration }
    end
    return harmful, helpful
end

-- What goes where: crowd control on the bar (one) and left of it (one), as
-- many of your debuffs (or everyone's) as Debuffs shown, then up to two
-- buffs you can dispel: Magic, or an enrage.
local function Sort(harmful, helpful)
    Sets()
    local db = ns.db
    local debuffs, buffs, cc, ccIcon = {}, {}, nil, nil
    for _, aura in ipairs(harmful) do
        local isBreakable, isOther = breakable[aura.name], otherCC[aura.name]
        if db.showCC and (isBreakable or isOther) then
            if isBreakable or not db.ccBreakableOnly then
                cc = cc or aura
            else
                ccIcon = ccIcon or aura
            end
        elseif db.showDebuffs and #debuffs < db.maxDebuffs and (db.debuffsFrom == "ANY" or aura.mine) then
            debuffs[#debuffs + 1] = aura
        end
    end
    if db.showDispellable then
        for _, aura in ipairs(helpful) do
            if #buffs >= MAX_DISPEL then break end
            if aura.kind == "Magic" then
                buffs[#buffs + 1] = aura
            elseif enrage[aura.name] then
                aura.kind = "Enrage"
                buffs[#buffs + 1] = aura
            end
        end
    end
    return debuffs, buffs, cc, ccIcon
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------

-- A frame's icon parts, made the first time it shows an icon: one pool of
-- icons for its auras and its cooldowns (Cooldowns.lua), and the crowd
-- control bar.
local function Parts(slot)
    local parts = slot.auras
    if parts then return parts end
    local holder = CreateFrame("Frame", nil, slot.cell)
    holder:SetAllPoints(slot.cell)
    holder:SetFrameLevel(slot.health:GetFrameLevel() + 14) -- above the bar, the glows (+ 4..7), the text (+ 8) and the cast bar (+ 10)
    holder:SetIgnoreParentAlpha(true) -- (an out-of-sight row is dimmed; its icons and strips stay bright)
    parts = { holder = holder, icons = {}, ccBar = NewCrowdControlBar(slot) } -- (icons made as they're needed: Layout)
    slot.auras = parts
    parts.styled = false
    return parts
end

-- The icons beside the bar: no backing (L: each icon's outline and shadow
-- follow its shape), no separator line (L), only a gap.
-- L: urgent and calm apart. Short = active now (crowd control on them,
-- effects of their potions, gear and skills, their buffs you can dispel)
-- or SHORT seconds or less left (cooldowns, debuffs); long = the rest.
-- One list (WSG, AB, the world): short on the bar's right, long on its
-- left, each with the one that ends soonest nearest the bar. Two lists
-- (AV), L: one row from the bar outward, short, a gap, long, on fixed spots
-- so every row lines up: ROW_ZONE spots for short, the gap, ROW_ZONE for
-- long (empty spots stay empty); only active ones, PvP trinket and
-- consumable cooldowns.
-- Sizes (L): offensive effects biggest, all others Icon size. While that enemy player targets you, every active icon
-- but crowd control glows red (L: incoming pain).
local STRIP_PAD, ROW_GAP = 2, 8 -- (ROW_GAP: AV, between short and long)
local STRIP_START = ICON_GAP + STRIP_PAD -- (the first icon's gap from the bar)
local SHORT = 30 -- (L: seconds left that make it urgent)
local MAX_SHORT, MAX_LONG, ROW_ZONE = 6, 6, 2
local OFFENSIVE_SCALE = 1.3
local PAIN_GLOW = { 1, 0.15, 0.1, 0.8 }
local none = {}
local short, long = {}, {}

-- Ending soonest first; no end (a buff without a known duration) last.
local function ByEnd(a, b)
    local x, y = a.frozen or a.expiration or 0, b.frozen or b.expiration or 0
    if (x > 0) ~= (y > 0) then return x > 0 end
    return x < y
end

-- Seconds left, or nil when it has no end.
local function TimeLeft(aura, now)
    if aura.frozen then return aura.frozen end
    local expiration = aura.expiration or 0
    if expiration > 0 then return expiration - now end
end

local Layout

-- One timer per frame for the next long icon to turn short (no per-frame
-- code): at that moment the frame is laid out again.
local function WatchCrossing(slot, at)
    if not at or slot.crossAt == at then return end
    slot.crossAt = at
    C_Timer.After(math.max(0, at - GetTime()) + 0.05, function()
        if slot.crossAt == at then
            slot.crossAt = nil
            Layout(slot)
        end
    end)
end

-- Everything on a frame's sides: its auras (slot.auraData, Show below) and
-- its cooldowns (slot.cdActive, slot.cdWait: Cooldowns.lua). Runs only when
-- one of them changes, the frame moves to another side, its target turns
-- to you or away (Frames.lua UpdateEnemyTarget), or a long icon turns short.
function Layout(slot)
    local data, cdActive, cdWait = slot.auraData, slot.cdActive or none, slot.cdWait or none
    if not (slot.auras or data or #cdActive > 0 or #cdWait > 0) then return end
    local parts = Parts(slot)
    local size = IconSize()
    -- Offensive effects bigger, within the row; long ones Icon size (L: no shrinking).
    local room = ns.db.style ~= "TOT" and ns.db.barHeight + ns.db.spacing or nil
    local big = math.floor(size * OFFENSIVE_SCALE + 0.5)
    if room then big = math.min(big, room) end
    big = math.max(big, size)
    local small = size
    -- L: every icon on one fixed grid step (the biggest icon + 1), centered in
    -- its cell, so columns line up across rows and big icons grow in place.
    -- Timer numbers beside the icons: each cell one fixed text column wider
    -- on its outer side, so the grid still lines up.
    local beside = ns.db.timerText == "BESIDE"
    local textGap, textWidth = 2, 0
    if beside then textWidth = textGap + math.ceil(BesideFontSize() * 1.3) end
    local step = big + 1 + textWidth
    local two = (slot.mirrored or slot.rightList) and true or false
    local pain = slot.onMe and not slot.rosterName
    local now = GetTime()
    local nextCross
    wipe(short)
    wipe(long)
    local function Sort(aura, active)
        aura.hot = active
        if active then
            short[#short + 1] = aura
            return
        end
        local left = TimeLeft(aura, now)
        if left and left <= SHORT then
            short[#short + 1] = aura
        else
            long[#long + 1] = aura
            if left and not aura.frozen and not aura.loop then
                local at = now + left - SHORT
                if not nextCross or at < nextCross then nextCross = at end
            end
        end
    end
    if data and data.ccIcon then
        data.ccIcon.look, data.ccIcon.tip = "CC", "Crowd control"
        Sort(data.ccIcon, true)
    end
    for _, cd in ipairs(cdActive) do Sort(cd, true) end
    if data and not two then
        for _, aura in ipairs(data.buffs) do Sort(aura, true) end
    end
    for _, cd in ipairs(cdWait) do
        if not two or cd.kind == "CONSUME" or cd.trinket then Sort(cd, false) end
    end
    if data and not two then
        for _, aura in ipairs(data.debuffs) do Sort(aura, false) end
    end
    table.sort(short, ByEnd)
    table.sort(long, ByEnd)
    local icons, used = parts.icons, 0
    local function Place(aura, x, iconSize, leftward)
        used = used + 1
        local icon = icons[used]
        if not icon then
            icon = NewIcon(parts.holder)
            icons[used] = icon
        end
        if icon.styledSize ~= iconSize then
            StyleIcon(icon, iconSize)
            icon.styledSize = iconSize
        end
        icon:ClearAllPoints()
        local at = x + math.floor((big - iconSize) / 2) -- (whole pixels: no blur)
        if leftward then
            icon:SetPoint("RIGHT", slot.cell, "LEFT", -at, 0)
        else
            icon:SetPoint("LEFT", slot.cell, "RIGHT", at, 0)
        end
        if beside then -- (from the icon area's outer edge: one column for all sizes)
            local timer, off = icon.timer, math.ceil((big - iconSize) / 2) + textGap
            timer:ClearAllPoints()
            if leftward then
                timer:SetPoint("RIGHT", icon, "LEFT", -off, 0)
                timer:SetJustifyH("RIGHT")
            else
                timer:SetPoint("LEFT", icon, "RIGHT", off, 0)
                timer:SetJustifyH("LEFT")
            end
        end
        ShowIcon(icon, aura)
        if aura.hot then
            local glow = pain and aura.look ~= "CC" and PAIN_GLOW
                or not TYPE_COLORS[aura.kind or ""] and ACTIVE_GLOW -- (a dispel type keeps its own)
            if glow then
                icon.glow:SetGlowColor(glow[1], glow[2], glow[3], glow[4])
                icon.glow:Show()
            end
        end
        return x + step
    end
    local function SizeOf(aura, isShort)
        if not isShort then return small end
        return aura.hot and aura.offensive and big or size
    end
    local outward = slot.mirrored and true or false
    local x, count = STRIP_START, 0
    if two then -- one row outward on fixed spots: short, a gap, long
        for _, aura in ipairs(short) do
            if count >= ROW_ZONE then break end
            count = count + 1
            x = Place(aura, x, SizeOf(aura, true), outward)
        end
        count, x = 0, STRIP_START + ROW_ZONE * step - 1 + ROW_GAP
        for _, aura in ipairs(long) do
            if count >= ROW_ZONE then break end
            count = count + 1
            x = Place(aura, x, small, outward)
        end
    else -- short on the outer side, long on the other
        for _, aura in ipairs(short) do
            if count >= MAX_SHORT then break end
            count = count + 1
            x = Place(aura, x, SizeOf(aura, true), outward)
        end
        count, x = 0, STRIP_START
        for _, aura in ipairs(long) do
            if count >= MAX_LONG then break end
            count = count + 1
            x = Place(aura, x, small, not outward)
        end
    end
    WatchCrossing(slot, nextCross)
    for i = used + 1, #icons do
        if icons[i]:IsShown() or icons[i].auraName then HideIcon(icons[i]) end
    end
end

-- From the settings: sizes and fonts (Kronos.lua's UpdateSize calls it).
local function StyleAuras(slot)
    local parts = slot.auras
    if not parts then return end
    for _, icon in ipairs(parts.icons) do icon.styledSize = nil end
    StyleCrowdControlBar(parts.ccBar)
    parts.styled = true
    Layout(slot)
end

-- An enemy's auras: crowd control that breaks covers the bar; the rest go
-- beside it (Layout).
local function Show(slot, debuffs, buffs, cc, ccIcon)
    if not (slot.auras or #debuffs > 0 or #buffs > 0 or cc or ccIcon) then return end
    local parts = Parts(slot)
    if not parts.styled then StyleAuras(slot) end
    for _, aura in ipairs(buffs) do aura.tip, aura.look = "Buff", "BUFF" end
    for _, aura in ipairs(debuffs) do aura.tip, aura.look = "Debuff", "DEBUFF" end
    slot.auraData = { debuffs = debuffs, buffs = buffs, ccIcon = ccIcon }
    Layout(slot)
    if cc then ShowCrowdControlBar(slot, parts.ccBar, cc) else HideCrowdControlBar(parts.ccBar) end
end

local function UpdateAuras(slot)
    if not slot.unit or not UnitExists(slot.unit) then
        Show(slot, {}, {}, nil, nil)
        return
    end
    Show(slot, Sort(Gather(slot.unit)))
end

-- The Test samples' auras (Test.lua): as an enemy's would be, all yours.
local function ShowSampleAuras(slot, harmful, helpful)
    for _, aura in ipairs(harmful) do aura.mine = true end
    Show(slot, Sort(harmful, helpful))
end

-- /efk auras: what the game (and LibClassicDurations) says about your
-- target's auras, to check this server's data.
local function PrintAuras()
    local unit = "target"
    local say = function(text) print("|cffff5e00Enemy Frames|r: " .. text) end
    if not UnitExists(unit) then say("no target.") return end
    say(("auras on %s (LibClassicDurations %s):"):format(UnitName(unit) or "?", LCD and "loaded" or "missing"))
    for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
        for i = 1, 40 do
            local name, _, count, kind, duration, expiration, caster, _, _, spellId = UnitAura(unit, i, filter)
            if not name then break end
            local filled, filledExpiration = FillDuration(unit, name, spellId, caster, duration, expiration)
            local left = filledExpiration and filledExpiration > 0 and filledExpiration - GetTime() or 0
            say(("%s %d: %s id=%s type=%s stacks=%s game=%.1fs filled=%.1fs left=%.1fs caster=%s mine=%s"):format(
                filter, i, name, tostring(spellId), tostring(kind), tostring(count), duration or 0, filled or 0, left,
                tostring(caster), tostring(IsMine(caster, UnitGUID(unit), name))))
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- Aura changes are gathered and shown once per frame. The combat log can
-- tell of your debuff after the game's aura event, so an aura event in it
-- shows that enemy's auras again (then they're known as yours, with times).

local dirty = {}
local updater = CreateFrame("Frame")
updater:Hide()
updater:SetScript("OnUpdate", function(self)
    self:Hide()
    local ListedSlot = ns.ListedSlot
    for unit in pairs(dirty) do
        dirty[unit] = nil
        local slot = ListedSlot and ListedSlot(unit)
        if slot then UpdateAuras(slot) end
    end
end)
local function MarkDirty(unit)
    if unit and unit:find("^nameplate") then
        dirty[unit] = true
        updater:Show()
    end
end
local function MarkGUID(guid)
    for _, slot in ipairs(byIndex) do
        if slot.cell:IsShown() and UnitGUID(slot.unit) == guid then
            MarkDirty(slot.unit)
            return
        end
    end
end

local AURA_EVENTS = { SPELL_AURA_APPLIED = true, SPELL_AURA_REFRESH = true, SPELL_AURA_APPLIED_DOSE = true,
    SPELL_AURA_REMOVED = true, SPELL_AURA_REMOVED_DOSE = true }
local events = CreateFrame("Frame")
events:RegisterEvent("UNIT_AURA")
events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_AURA" then
        MarkDirty(unit)
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, subevent, _, srcGUID, _, _, _, dstGUID, _, _, _, _, spellName, _, auraType = CombatLogGetCurrentEventInfo()
        if subevent == "UNIT_DIED" then
            mine[dstGUID] = nil
        elseif AURA_EVENTS[subevent] and auraType == "DEBUFF" then
            if srcGUID == playerGUID and spellName then
                if subevent == "SPELL_AURA_REMOVED" then
                    if mine[dstGUID] then mine[dstGUID][spellName] = nil end
                else
                    mine[dstGUID] = mine[dstGUID] or {}
                    mine[dstGUID][spellName] = true
                end
            end
            MarkGUID(dstGUID)
        end
    else -- PLAYER_ENTERING_WORLD
        playerGUID = UnitGUID("player")
        wipe(mine)
    end
end)

-- LibClassicDurations reads the combat log only while something is
-- registered with it, and enemy players' buffs only while a callback is.
if LCD then
    LCD:Register(ns)
    LCD.RegisterCallback(ns, "UNIT_BUFF", function(_, unit) MarkDirty(unit) end)
end

---------------------------------------------------------------------------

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
    if ns.UpdateCooldowns then ns.UpdateCooldowns(slot) end
    UpdateCast(slot)
end

ns.aurasPorted = true -- (List.lua keeps the icons' room)
ns.UpdateAuras, ns.UpdateSlot, ns.StyleAuras = UpdateAuras, UpdateSlot, StyleAuras
ns.ShowSampleAuras, ns.PrintAuras = ShowSampleAuras, PrintAuras
ns.NewAuraIcon, ns.StyleAuraIcon, ns.ShowAuraIcon, ns.HideAuraIcon = NewIcon, StyleIcon, ShowIcon, HideIcon -- (Cooldowns.lua)
ns.LayoutIcons = Layout -- (Cooldowns.lua: its lists changed)

-- (L: a shape explanation in config mode) a row of the shapes, each with its
-- label, for the config bar (Settings.lua frames and places it; shown and
-- hidden with the bar).
function ns.NewShapeLegend(bar)
    local legend = CreateFrame("Frame", nil, bar)
    legend:SetHeight(24)
    local x = 12
    for _, key in ipairs(LEGEND) do
        local file = SHAPES .. LOOKS[key][1]
        local shape = legend:CreateTexture(nil, "ARTWORK")
        shape:SetTexture(file)
        shape:SetVertexColor(0, 0, 0, 1)
        shape:SetSize(16, 16)
        shape:SetPoint("LEFT", x, 0)
        local face = legend:CreateTexture(nil, "ARTWORK", nil, 1)
        face:SetTexture(file .. "_mask")
        face:SetVertexColor(0.78, 0.78, 0.8, 1)
        face:SetAllPoints(shape)
        local label = legend:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetPoint("LEFT", shape, "RIGHT", 4, 0)
        label:SetText(LOOKS[key][2])
        x = x + 16 + 4 + math.ceil(label:GetStringWidth()) + 12
    end
    legend:SetWidth(x)
    return legend
end
ns.PlaceAuras = Layout -- (List.lua: a row moved to the other side, or into one or two lists)
