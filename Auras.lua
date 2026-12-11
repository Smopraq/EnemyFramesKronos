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
-- in the bar's own thin black edge; a dark swipe as the time runs out; the
-- time left in big outlined numbers over it; the stack count in the corner.
-- A debuff with a dispel type, and a buff you can dispel, get a soft glow of
-- the type's color inside the edge instead of a hard colored border.

local timed = {} -- timed[widget]: icons and bars whose time left the ticker counts down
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
local function SetShape(icon, shape)
    if icon.shape == shape then return end
    icon.shape = shape
    local file = SHAPES .. shape
    icon.edge:SetTexture(file)
    icon.glowTexture:SetTexture(file .. "_glow")
    if icon.mask then
        icon.mask:SetTexture(file .. "_mask", CLAMP, CLAMP)
        if icon.cooldown.SetSwipeTexture then icon.cooldown:SetSwipeTexture(file .. "_mask") end
    end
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
    local edge = icon:CreateTexture(nil, "BACKGROUND") -- (the shape in its kind's color: SetShape)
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
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(false)
    if cooldown.SetDrawBling then cooldown:SetDrawBling(false) end
    cooldown:SetHideCountdownNumbers(true)
    cooldown:SetSwipeColor(0, 0, 0, 0.15) -- (L: a darker shade hid which spell it is)
    cooldown.noCooldownCount = true -- (OmniCC: the icon has its own timer)
    cooldown:SetFrameLevel(icon:GetFrameLevel() + 1)
    local glow = CreateFrame("Frame", nil, icon) -- (a soft glow inside the shape's edge)
    glow:SetAllPoints()
    glow:SetFrameLevel(icon:GetFrameLevel() + 2)
    glow.texture = glow:CreateTexture(nil, "OVERLAY")
    glow.texture:SetAllPoints()
    glow.SetGlowColor = SetGlowColor
    glow:Hide() -- (until ShowIcon gives it a color)
    -- The numbers over the swipe and the glow.
    local overlay = CreateFrame("Frame", nil, icon)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(icon:GetFrameLevel() + 3)
    -- (L: a dark band behind the numbers cut a line across the art) no
    -- band: the numbers stand on the art in a thick black outline.
    local timer = overlay:CreateFontString(nil, "OVERLAY")
    timer:SetPoint("BOTTOM", 1, 1)
    timer:SetShadowOffset(1, -1)
    timer:SetShadowColor(0, 0, 0, 1)
    local count = overlay:CreateFontString(nil, "OVERLAY")
    count:SetPoint("BOTTOMRIGHT", 2, -1)
    count:SetJustifyH("RIGHT")
    count:SetShadowOffset(1, -1)
    count:SetShadowColor(0, 0, 0, 1)
    -- A new aura fades in.
    local fade = icon:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0)
    alpha:SetToAlpha(1)
    alpha:SetDuration(0.2)
    alpha:SetSmoothing("OUT")
    icon.texture, icon.cooldown, icon.glow, icon.timer, icon.count, icon.fade = texture, cooldown, glow, timer, count, fade
    icon.edge, icon.glowTexture = edge, glow.texture
    edge:SetVertexColor(0, 0, 0, 1)
    SetShape(icon, "square")
    icon.isBar = false
    icon:Hide()
    return icon
end

-- The original's colors for the time left: white, yellow under a minute,
-- orange under 10 seconds, red under 5. A bare number like OmniCC's: "12",
-- "2m", "1h"; seconds rounded up, minutes and hours down.
local function TimeColor(left)
    if left < 5 then return 1, 0.1, 0.1 end
    if left < 10 then return 1, 0.5, 0.1 end
    if left < 60 then return 1, 0.82, 0 end
    return 1, 1, 1
end
local function ShowIconTime(icon, left)
    local timer = icon.timer
    if left <= 0 then timer:SetText("") return end
    local text
    if left >= 3600 then text = ("%dh"):format(left / 3600)
    elseif left >= 60 then text = ("%dm"):format(left / 60)
    else text = ("%d"):format(math.ceil(left)) end -- (up, like Blizzard's countdowns: never a "0")
    if text ~= icon.shownText then
        icon.shownText = text
        timer:SetText(text)
        timer:SetTextColor(TimeColor(left))
    end
end

-- Size and fonts, from the Icon size, Timer size and Show settings.
local function StyleIcon(icon, size)
    size = size or IconSize()
    icon:SetSize(size, size)
    local numbers = NumberFontNormal and NumberFontNormal:GetFont() or STANDARD_TEXT_FONT
    icon.timer:SetFont(numbers, math.max(8, math.floor(size * 0.56 * ns.db.timerSize + 0.5)), "THICKOUTLINE")
    icon.count:SetFont(numbers, math.max(7, math.floor(size * 0.42 + 0.5)), "OUTLINE")
    icon.shownText = nil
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
    local hasTime = duration > 0 and expiration > 0
    icon.duration, icon.expiration, icon.loop, icon.frozen = duration, expiration, aura.loop, aura.frozen
    local cooldown = icon.cooldown
    if hasTime and ns.db.showSwipe then
        -- (Paused before it's set, as Blizzard's CooldownFrame_SetDisplayAsPercentage does.)
        if aura.frozen then cooldown:Pause() else cooldown:Resume() end
        cooldown:SetCooldown(expiration - duration, duration)
        cooldown:Show()
    else
        cooldown:Clear()
        cooldown:Hide()
    end
    icon.shownText = nil
    icon.timer:SetShown(hasTime and ns.db.showTimer)
    if hasTime then
        ShowIconTime(icon, aura.frozen or (expiration - GetTime()))
        if not aura.frozen then
            timed[icon] = true
            ticker:Show()
        end
    else
        icon.timer:SetText("")
    end
    if not hasTime or aura.frozen then timed[icon] = nil end
    icon:Show()
    if fresh then icon.fade:Play() end
end

local function HideIcon(icon)
    icon:Hide()
    icon.auraName = nil
    timed[icon] = nil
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

-- Bars run smoothly every frame; icon numbers change at most ten times a
-- second. A test sample's aura starts over at its end.
local nextText = 0
ticker:SetScript("OnUpdate", function()
    local now = GetTime()
    local texts = now >= nextText
    if texts then nextText = now + 0.1 end
    local any = false
    for widget in pairs(timed) do
        local shown = widget.isBar and widget.frame:IsVisible() or (not widget.isBar and widget:IsVisible())
        if not shown then
            timed[widget] = nil
        else
            any = true
            if widget.loop and now >= widget.expiration then
                widget.expiration = now + widget.duration
                if not widget.isBar and ns.db.showSwipe then widget.cooldown:SetCooldown(now, widget.duration) end
            end
            local left = widget.expiration - now
            if widget.isBar then
                ShowBarTime(widget, left)
            elseif texts then
                ShowIconTime(widget, left)
            end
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

-- The strips beside the bar (L): one dark backing each, with the addon's
-- thin black edge and soft shadow.
-- One list (WSG, AB, the world), L: on the bar's right what is ACTIVE now
-- (crowd control on them, effects of their potions, gear and skills, their
-- buffs you can dispel), bigger and glowing in its kind's color, the one
-- that ends soonest nearest the bar; on its left what is waiting: their
-- cooldowns (the soonest back nearest), a thin separator, then their
-- debuffs. Two lists (AV), L: one row on each list's outer side, at most
-- MAX_ROW icons: the active ones first, then PvP trinket and consumable
-- cooldowns.
local STRIP_PAD, SEPARATOR = 2, 5 -- (the separator line sits in the middle of its gap)
local STRIP_START = ICON_GAP + STRIP_PAD -- (the first icon: the backing keeps a gap from the bar)
local MAX_ACTIVE, MAX_WAITING, MAX_WAIT_COOLDOWNS, MAX_ROW = 4, 8, 5, 4
local none = {}
local hot, waiting = {}, {}

local function NewBacking(slot)
    local strip = CreateFrame("Frame", nil, slot.cell)
    strip:SetFrameLevel(slot.health:GetFrameLevel() + 13) -- (under the icons' holder, + 14)
    strip:SetIgnoreParentAlpha(true) -- (as the icons: an out-of-sight row is dimmed, its strip isn't)
    local edge = strip:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0, 0, 0, 1)
    local fill = strip:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.06, 0.06, 0.08, 0.85)
    NewGlow(strip, strip, 0, 0, 0, 0.55, 4, true) -- (soft shadow around it)
    local halo = strip:CreateTexture(nil, "ARTWORK", nil, 1) -- (the separator's faint glow)
    halo:SetWidth(3)
    local line = strip:CreateTexture(nil, "ARTWORK", nil, 2)
    line:SetWidth(1)
    strip.line, strip.halo = line, halo
    return strip
end

-- A backing (key: "strip" outer side, "sideStrip" the other) from the bar
-- to width (where the last icon ends; 0: none), height the tallest icon's;
-- separator: where the cooldowns end (nil: no separator).
local function FitStrip(slot, key, leftward, width, height, separator)
    local strip = slot[key]
    if width == 0 then
        if strip then strip:Hide() end
        return
    end
    if not strip then
        strip = NewBacking(slot)
        slot[key] = strip
    end
    local from = STRIP_START - STRIP_PAD
    strip:ClearAllPoints()
    strip:SetSize(width + STRIP_PAD - from, height + 2 * STRIP_PAD)
    if leftward then
        strip:SetPoint("RIGHT", slot.cell, "LEFT", -from, 0)
    else
        strip:SetPoint("LEFT", slot.cell, "RIGHT", from, 0)
    end
    strip.line:SetShown(separator ~= nil)
    strip.halo:SetShown(separator ~= nil)
    if separator then
        local at = separator + math.floor(SEPARATOR / 2) - from -- (from the strip's edge at the bar)
        local r, g, b = ns.ColorRGB("highlightColor")
        strip.line:SetColorTexture(r, g, b, 0.9)
        strip.halo:SetColorTexture(r, g, b, 0.3)
        for _, part in ipairs({ { strip.line, 0 }, { strip.halo, -1 } }) do
            local texture, x = part[1], at + part[2]
            texture:ClearAllPoints()
            if leftward then
                texture:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -x, -STRIP_PAD)
                texture:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", -x, STRIP_PAD)
            else
                texture:SetPoint("TOPLEFT", strip, "TOPLEFT", x, -STRIP_PAD)
                texture:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, STRIP_PAD)
            end
        end
    end
    strip:Show()
end

-- Ending soonest first; no end (a buff without a known duration) last.
local function ByEnd(a, b)
    local x, y = a.frozen or a.expiration or 0, b.frozen or b.expiration or 0
    if (x > 0) ~= (y > 0) then return x > 0 end
    return x < y
end

-- Everything on a frame's sides: its auras (slot.auraData, Show below) and
-- its cooldowns (slot.cdActive, slot.cdWait: Cooldowns.lua). Runs only when
-- one of them changes, or the frame moves to another side.
local function Layout(slot)
    local data, cdActive, cdWait = slot.auraData, slot.cdActive or none, slot.cdWait or none
    if not (slot.auras or data or #cdActive > 0 or #cdWait > 0) then return end
    local parts = Parts(slot)
    local size = IconSize()
    -- Active icons a step bigger (L: emphasized), kept within the row.
    local big = math.floor(size * 1.18 + 0.5)
    if ns.db.style ~= "TOT" then big = math.min(big, ns.db.barHeight + ns.db.spacing) end
    big = math.max(big, size)
    local two = (slot.mirrored or slot.rightList) and true or false
    wipe(hot)
    wipe(waiting)
    if data and data.ccIcon then
        data.ccIcon.look, data.ccIcon.tip = "CC", "Crowd control"
        hot[#hot + 1] = data.ccIcon
    end
    for _, cd in ipairs(cdActive) do hot[#hot + 1] = cd end
    if data and not two then
        for _, aura in ipairs(data.buffs) do hot[#hot + 1] = aura end
    end
    table.sort(hot, ByEnd)
    for _, cd in ipairs(cdWait) do -- (in order already: the soonest back first)
        if not two or cd.kind == "CONSUME" or cd.trinket then waiting[#waiting + 1] = cd end
    end
    local icons, used = parts.icons, 0
    local function Place(aura, x, iconSize, leftward, emphasized)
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
        if leftward then
            icon:SetPoint("RIGHT", slot.cell, "LEFT", -x, 0)
        else
            icon:SetPoint("LEFT", slot.cell, "RIGHT", x, 0)
        end
        ShowIcon(icon, aura)
        if emphasized and not TYPE_COLORS[aura.kind or ""] then -- (a soft neutral glow; a dispel type keeps its own)
            icon.glow:SetGlowColor(ACTIVE_GLOW[1], ACTIVE_GLOW[2], ACTIVE_GLOW[3], ACTIVE_GLOW[4])
            icon.glow:Show()
        end
        return x + iconSize + 1
    end
    -- The outer side: the active icons (two lists: the whole row).
    local outward = slot.mirrored and true or false
    local x, count, tallest = STRIP_START, 0, 0
    for _, aura in ipairs(hot) do
        if count >= (two and MAX_ROW or MAX_ACTIVE) then break end
        count = count + 1
        x = Place(aura, x, big, outward, true)
        tallest = big
    end
    if two then
        for _, cd in ipairs(waiting) do
            if count >= MAX_ROW then break end
            count = count + 1
            x = Place(cd, x, size, outward)
            tallest = math.max(tallest, size)
        end
    end
    FitStrip(slot, "strip", outward, count > 0 and x - 1 or 0, tallest)
    -- The other side (one list): cooldowns, the separator, debuffs.
    count, x = 0, STRIP_START
    local separator
    if not two then
        local leftward = not outward
        for _, cd in ipairs(waiting) do
            if count >= MAX_WAIT_COOLDOWNS then break end
            count = count + 1
            x = Place(cd, x, size, leftward)
        end
        if data and #data.debuffs > 0 and count < MAX_WAITING then
            if count > 0 then
                separator = x - 1
                x = separator + SEPARATOR
            end
            for _, aura in ipairs(data.debuffs) do
                if count >= MAX_WAITING then break end
                count = count + 1
                x = Place(aura, x, size, leftward)
            end
        end
    end
    FitStrip(slot, "sideStrip", not outward, count > 0 and x - 1 or 0, size, separator)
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
-- label, under the config bar (Settings.lua): shown and hidden with it.
function ns.NewShapeLegend(bar)
    local legend = CreateFrame("Frame", nil, bar)
    legend:SetPoint("TOP", bar, "BOTTOM", 0, -6)
    legend:SetHeight(26)
    local edge = legend:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0, 0, 0, 1)
    local fill = legend:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.06, 0.06, 0.08, 0.9)
    NewGlow(legend, legend, 0, 0, 0, 0.55, 6, true) -- (soft shadow around it)
    local x = 8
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
    legend:SetWidth(x - 4)
    return legend
end
ns.PlaceAuras = Layout -- (List.lua: a row moved to the other side, or into one or two lists)
