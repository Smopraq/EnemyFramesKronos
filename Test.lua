-- The Test button's sample frames, and applying size and icon settings to
-- every frame.
--
-- Sections: Samples, Test mode, Applying the look.

local _, ns = ...

local AnchorGrid, FrameSize, ICON_GAP, IconSize = ns.AnchorGrid, ns.FrameSize, ns.ICON_GAP, ns.IconSize
local MAX_DISPEL, NewFrame, ColorRGB = ns.MAX_DISPEL, ns.NewFrame, ns.ColorRGB
local TOT, holder, title = ns.TOT, ns.holder, ns.title
local ApplyStyle, HideCast, NewCell, Park = ns.ApplyStyle, ns.HideCast, ns.NewCell, ns.Park
local PlaceCastBar, PlaceName, ShowAggro = ns.PlaceCastBar, ns.PlaceName, ns.ShowAggro
local ShowClassification, ShowHealthText, ShowMarker = ns.ShowClassification, ns.ShowHealthText, ns.ShowMarker
local ShowTargetOf, StartCast, StyleAggro, byIndex = ns.ShowTargetOf, ns.StartCast, ns.StyleAggro, ns.byIndex
local ApplyIconLook, LayoutIcons, NewCrowdControlBar = ns.ApplyIconLook, ns.LayoutIcons, ns.NewCrowdControlBar
local SizeCrowdControlBar, iconParts = ns.SizeCrowdControlBar, ns.iconParts
local ShowLevel, ShowWarning, ShowGradient = ns.ShowLevel, ns.ShowWarning, ns.ShowGradient
local Layout, samples = ns.Layout, ns.samples

---------------------------------------------------------------------------
-- Samples
---------------------------------------------------------------------------
-- Frames of the addon's own, not enemies, in the current look, so you can see
-- it and drag the grid. They stay until Test is pressed again, a fight or a
-- loading screen; the ones fighting lose and gain health and switch targets.

local SAMPLE_ENEMIES = {
    -- name, health left, neutral, attacking you, your target, buffs you can dispel ({ icon, seconds }s, or
    -- false), raid marker, crowd controlled (a SAMPLE_CC key), casting, its target (true: you), elite or rare,
    -- your focus, its health when full, its portrait in the target of target style, on a quest of yours,
    -- level, threat status (3 on you, 2 on you but someone is about to take it, 1 you're about to pull it),
    -- not fighting yet (no debuffs, and it doesn't move)
    { "Defias Thug", 0.15, false, true, true, false, 8, "STUN", nil, true, "elite", nil, 2400,
        "Interface\\Icons\\INV_Misc_Bandana_03", nil, 20, 3 },
    { "Kobold Miner", 0.45, false, true, false, { { "Interface\\Icons\\Spell_Fire_FireArmor", 25 } }, 7, false,
        { name = "Fireball", icon = "Interface\\Icons\\Spell_Fire_FlameBolt", seconds = 3 }, true, nil, true, 1100,
        "Interface\\Icons\\INV_Misc_Head_Kobold_01", true, 9, 2 },
    { "Adult Plainstrider", 0.9, true, false, false, false, nil, "POLYMORPH", nil, nil, "rare", nil, 860,
        "Interface\\Icons\\Ability_Hunter_Pet_TallStrider", nil, 12, 0 },
    { "Murloc Raider", 1, false, false, false,
        { { "Interface\\Icons\\Spell_Holy_Renew", 15 }, { "Interface\\Icons\\Spell_Nature_BloodLust", 10 } }, nil, "SAP",
        nil, nil, nil, nil, 950, "Interface\\Icons\\INV_Misc_Head_Murloc_01", nil, 13, 1 },
    { "Riverpaw Mystic", 0.6, false, false, false, { { "Interface\\Icons\\Ability_Druid_Enrage", 8 } }, nil, false,
        { name = "Healing Wave", icon = "Interface\\Icons\\Spell_Nature_MagicImmunity", seconds = 3, locked = true },
        { "Uther", "PALADIN" }, nil, nil, 1300, "Interface\\Icons\\INV_Misc_Head_Gnoll_01", nil, 15, 0 },
    { "Mangy Wolf", 1, false, false, false, false, nil, false, nil, nil, nil, nil, 280,
        "Interface\\Icons\\Ability_Hunter_Pet_Wolf", nil, 7, 0, true },
}
-- Who the Kobold Miner and the Riverpaw Mystic switch between as they fight,
-- each with its threat status (true: you).
local SAMPLE_TARGETS = {
    [2] = { { true, 2 }, { { "Uther", "PALADIN" }, 1 } },
    [5] = { { { "Uther", "PALADIN" }, 0 }, { { "Jaina", "MAGE" }, 0 } },
}
local MOVE_SECONDS, SWITCH_EVERY = 2, 3 -- a move every 2 seconds, a target switch every 3rd
-- They add up to nothing, so each one's health goes round within 15 points
-- of where it started.
local HEALTH_STEPS = { -0.06, -0.04, 0.05, -0.08, 0.03, -0.05, 0.1, 0.05 }
-- Each class's debuffs (icon, seconds); quiet ones do no damage, for the
-- crowd controlled samples.
local SAMPLE_DEBUFFS = {
    WARRIOR = { { "Interface\\Icons\\Ability_Warrior_Sunder", 30 }, { "Interface\\Icons\\Ability_Gouge", 21 }, { "Interface\\Icons\\Spell_Nature_ThunderClap", 26 },
        { "Interface\\Icons\\Ability_ShockWave", 15 }, { "Interface\\Icons\\Ability_Warrior_WarCry", 30 }, quiet = { { "Interface\\Icons\\Ability_Warrior_WarCry", 30 } } },
    ROGUE = { { "Interface\\Icons\\Ability_Rogue_Rupture", 16 }, { "Interface\\Icons\\Ability_Rogue_Garrote", 18 }, { "Interface\\Icons\\Ability_Warrior_Riposte", 30 },
        { "Interface\\Icons\\Ability_Rogue_DualWeild", 12 }, { "Interface\\Icons\\Ability_PoisonSting", 12 }, quiet = { { "Interface\\Icons\\Ability_Warrior_Riposte", 30 } } },
    MAGE = { { "Interface\\Icons\\Spell_Frost_FrostBolt02", 9 }, { "Interface\\Icons\\Spell_Fire_Incinerate", 4 }, { "Interface\\Icons\\Spell_Fire_FlameBolt", 8 },
        { "Interface\\Icons\\Spell_Frost_ChillingBlast", 15 }, { "Interface\\Icons\\Spell_Fire_SoulBurn", 30 }, quiet = {} },
    WARLOCK = { { "Interface\\Icons\\Spell_Shadow_AbominationExplosion", 18 }, { "Interface\\Icons\\Spell_Shadow_CurseOfSargeras", 24 },
        { "Interface\\Icons\\Spell_Fire_Immolation", 15 }, { "Interface\\Icons\\Spell_Shadow_Requiem", 30 }, { "Interface\\Icons\\Spell_Shadow_CurseOfMannoroth", 120 },
        quiet = { { "Interface\\Icons\\Spell_Shadow_CurseOfMannoroth", 120 }, { "Interface\\Icons\\Spell_Shadow_UnholyStrength", 120 } } },
    PRIEST = { { "Interface\\Icons\\Spell_Shadow_ShadowWordPain", 18 }, { "Interface\\Icons\\Spell_Shadow_BlackPlague", 24 },
        { "Interface\\Icons\\Spell_Shadow_UnsummonBuilding", 60 }, { "Interface\\Icons\\Spell_Shadow_SiphonMana", 3 }, { "Interface\\Icons\\Spell_Shadow_ShadowBolt", 15 },
        quiet = { { "Interface\\Icons\\Spell_Shadow_UnsummonBuilding", 60 } } },
    DRUID = { { "Interface\\Icons\\Spell_Nature_StarFall", 12 }, { "Interface\\Icons\\Spell_Nature_InsectSwarm", 12 }, { "Interface\\Icons\\Spell_Nature_FaerieFire", 40 },
        { "Interface\\Icons\\Ability_Druid_Disembowel", 9 }, { "Interface\\Icons\\Ability_GhoulFrenzy", 12 }, quiet = { { "Interface\\Icons\\Spell_Nature_FaerieFire", 40 } } },
    HUNTER = { { "Interface\\Icons\\Ability_Hunter_Quickshot", 15 }, { "Interface\\Icons\\Ability_Hunter_SniperShot", 120 }, { "Interface\\Icons\\Spell_Frost_Stun", 4 },
        { "Interface\\Icons\\Ability_Rogue_Trip", 10 }, { "Interface\\Icons\\Ability_Hunter_CriticalShot", 20 },
        quiet = { { "Interface\\Icons\\Ability_Hunter_SniperShot", 120 }, { "Interface\\Icons\\Ability_Hunter_CriticalShot", 20 } } },
    PALADIN = { { "Interface\\Icons\\Spell_Holy_HolySmite", 10 }, { "Interface\\Icons\\Spell_Holy_HealingAura", 10 }, { "Interface\\Icons\\Spell_Holy_RighteousnessAura", 10 },
        quiet = { { "Interface\\Icons\\Spell_Holy_HolySmite", 10 }, { "Interface\\Icons\\Spell_Holy_HealingAura", 10 } } },
    SHAMAN = { { "Interface\\Icons\\Spell_Fire_FlameShock", 12 }, { "Interface\\Icons\\Spell_Frost_FrostShock", 8 }, { "Interface\\Icons\\Spell_Holy_SealOfMight", 12 },
        { "Interface\\Icons\\Spell_Nature_StrengthOfEarthTotem02", 5 }, quiet = { { "Interface\\Icons\\Spell_Nature_StrengthOfEarthTotem02", 5 } } },
    -- Retail's
    DEATHKNIGHT = { { "Interface\\Icons\\Spell_DeathKnight_FrostFever", 24 }, { "Interface\\Icons\\Spell_DeathKnight_BloodPlague", 24 },
        { "Interface\\Icons\\Ability_Creature_Disease_02", 27 }, { "Interface\\Icons\\Spell_Shadow_DeathAndDecay", 10 }, { "Interface\\Icons\\Spell_Frost_ChainsOfIce", 8 },
        quiet = { { "Interface\\Icons\\Spell_Frost_ChainsOfIce", 8 } } },
    MONK = { { "Interface\\Icons\\Ability_Monk_BreathOfFire", 12 }, { "Interface\\Icons\\Ability_Monk_RisingSunKick", 10 }, { "Interface\\Icons\\Achievement_Brewery_2", 15 },
        { "Interface\\Icons\\Ability_ShockWave", 15 }, quiet = { { "Interface\\Icons\\Ability_ShockWave", 15 } } },
    DEMONHUNTER = { { "Interface\\Icons\\Ability_DemonHunter_SigilOfInquisition", 6 }, { "Interface\\Icons\\Ability_DemonHunter_FieryBrand", 10 },
        { "Interface\\Icons\\Ability_DemonHunter_EmpowerWards", 30 }, { "Interface\\Icons\\Ability_DemonHunter_SigilOfChains", 6 },
        quiet = { { "Interface\\Icons\\Ability_DemonHunter_EmpowerWards", 30 } } },
    EVOKER = { { "Interface\\Icons\\Ability_Evoker_FireBreath", 20 }, { "Interface\\Icons\\Ability_Evoker_OppressingRoar", 10 }, { "Interface\\Icons\\Spell_Frost_ColdHearted", 3 },
        { "Interface\\Icons\\Ability_Earthen_Pillar", 15 }, quiet = { { "Interface\\Icons\\Ability_Evoker_OppressingRoar", 10 } } },
}
local SAMPLE_CC = { -- icon, seconds (the top rank's), the debuff's name
    POLYMORPH = { "Interface\\Icons\\Spell_Nature_Polymorph", 50, "Polymorph" },
    SAP = { "Interface\\Icons\\Ability_Sap", 45, "Sap" },
    STUN = { "Interface\\Icons\\Spell_Holy_SealOfMight", 6, "Hammer of Justice" },
}

-- A sample icon like the real ones: icon, swipe and timer.
local function NewSampleIcon(sample)
    local icon = NewFrame("Frame", sample.cell)
    icon:SetFrameLevel(sample.health:GetFrameLevel() + 3)
    icon.texture = icon:CreateTexture(nil, "BACKGROUND")
    icon.texture:SetAllPoints()
    icon.swipe = NewFrame("Frame", icon)
    icon.swipe:SetAllPoints()
    local cooldown = CreateFrame("Cooldown", nil, nil, "CooldownFrameTemplate")
    cooldown:SetParent(icon.swipe)
    cooldown:SetAllPoints()
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(true)
    cooldown:SetHideCountdownNumbers(true)
    icon.cooldown = cooldown
    icon.timer = NewFrame("Frame", icon)
    icon.timer:SetAllPoints()
    icon.timer:SetFrameLevel(cooldown:GetFrameLevel() + 1)
    icon.text = icon.timer:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    icon.text:SetPoint("CENTER", 1, 0)
    return icon
end

local function StartSampleIcon(icon, texture, seconds)
    icon.texture:SetTexture(texture)
    icon.duration, icon.expires = seconds, GetTime() + seconds
    icon.cooldown:SetCooldown(GetTime(), seconds)
    icon.swipe:SetShown(ns.db.showSwipe)
    icon.timer:SetShown(ns.db.showTimer)
    icon.timer:SetScale(ns.db.timerSize)
    icon:Show()
end

-- In the real timers' format and colors.
local function SetSampleTimer(text, left)
    local color = left < 5 and RED_FONT_COLOR or left < 10 and ORANGE_FONT_COLOR or left < 60 and YELLOW_FONT_COLOR
        or WHITE_FONT_COLOR
    text:SetText(left >= 60 and ("%dm"):format(math.floor(left / 60)) or ("%d"):format(math.floor(left)))
    text:SetTextColor(color:GetRGB())
end

-- Samples start over at 0.
local function TickSampleIcon(icon, now)
    local left = icon.expires - now
    if left <= 0 then
        icon.expires = now + icon.duration
        icon.cooldown:SetCooldown(now, icon.duration)
        left = icon.duration
    end
    SetSampleTimer(icon.text, left)
end

local function TickSampleCrowdControl(cc, now)
    local left = cc.expires - now
    if left <= 0 then
        cc.expires = now + cc.seconds
        left = cc.seconds
    end
    cc.bar:SetValue(left)
    SetSampleTimer(cc.timer, left)
end

-- Debuffs, then buffs you can dispel ({ icon, seconds } each), placed like
-- the real ones.
local function ShowSampleIcons(sample, debuffs, buffs)
    local x, used = ICON_GAP, 0 -- the next icon's place right of the bar, and icons used
    local function Place(list, shown, most)
        local count = shown and math.min(#list, most) or 0
        for i = 1, count do
            used = used + 1
            local icon = sample.icons[used] or NewSampleIcon(sample)
            sample.icons[used] = icon
            icon:SetSize(IconSize(), IconSize())
            icon:ClearAllPoints()
            if ns.db.style == "TOT" then
                icon:SetPoint("TOPLEFT", sample.cell, "TOPRIGHT", x, TOT.auraY)
            else
                icon:SetPoint("LEFT", sample.cell, "RIGHT", x, 0)
            end
            StartSampleIcon(icon, list[i][1], list[i][2])
            x = x + IconSize() + 1
        end
        if count > 0 then x = x - 1 + ICON_GAP end
    end
    Place(debuffs, ns.db.showDebuffs, ns.db.maxDebuffs)
    Place(buffs, ns.db.showDispellable, MAX_DISPEL)
    for i = used + 1, #sample.icons do sample.icons[i]:Hide() end
end

-- Your class's, a different mix on each row; a crowd controlled one gets one
-- that does no damage.
local function SampleDebuffs(i, enemy)
    if enemy[18] then return {} end
    local _, class = UnitClass("player")
    local set = SAMPLE_DEBUFFS[class] or SAMPLE_DEBUFFS.WARRIOR
    local list, count, first = set, 5 - i % 3, math.min(i, 3)
    if enemy[8] == "POLYMORPH" or enemy[8] == "SAP" then list, count, first = set.quiet, 1, i end
    local out = {}
    for n = 1, math.min(count, #list) do
        local debuff = list[(first + n - 2) % #list + 1]
        out[n] = { debuff[1], math.max(3, debuff[2] - 2 * (i - 1)) }
    end
    return out
end

-- kind: a SAMPLE_CC key. With Only breakable crowd control on, the stun is
-- the icon left of the bar.
local function ShowSampleCrowdControl(sample, kind)
    local spell = ns.db.showCC and SAMPLE_CC[kind]
    local asIcon = kind == "STUN" and ns.db.ccBreakableOnly
    if sample.cc then sample.cc.frame:SetShown(spell and not asIcon or false) end
    if sample.stun then sample.stun:SetShown(spell and asIcon or false) end
    if not spell then return end
    if asIcon then
        sample.stun = sample.stun or NewSampleIcon(sample)
        sample.stun:SetSize(IconSize(), IconSize())
        sample.stun:ClearAllPoints()
        sample.stun:SetPoint("RIGHT", sample.cell, "LEFT", -ICON_GAP, 0)
        StartSampleIcon(sample.stun, spell[1], spell[2])
        return
    end
    sample.cc = sample.cc or NewCrowdControlBar(sample.cell, sample, NewFrame)
    sample.cc.icon:SetTexture(spell[1])
    sample.cc.name:SetText(spell[3])
    sample.cc.bar:SetMinMaxValues(0, spell[2])
    sample.cc.seconds, sample.cc.expires = spell[2], GetTime() + spell[2]
    SizeCrowdControlBar(sample.cc)
    TickSampleCrowdControl(sample.cc, GetTime())
    sample.cc.frame:Show()
end

-- The Bar color setting on a sample, as on a real bar (the samples are
-- monsters, so Class color is their reaction color).
local function SampleColor(enemy)
    local mode = ns.db.barColor
    if mode == "CUSTOM" then return ColorRGB("barCustomColor") end
    if mode == "HEALTH" then return ColorRGB("healthFullColor") end
    if ns.db.questColor and enemy[15] then return ColorRGB(enemy[3] and "questNeutralColor" or "questHostileColor") end
    return ColorRGB(enemy[3] and "neutralColor" or "hostileColor")
end

-- By health on a sample: its layers as the game would set them.
local function ShowSampleGradient(sample, health)
    local shown = ns.db.barColor == "HEALTH" and ns.db.style ~= "TOT"
    ShowGradient(sample.health, shown)
    if not shown then return end
    sample.health.gradient.mid:SetAlpha(math.min(1, 2 * (1 - health)))
    sample.health.gradient.low:SetAlpha(math.max(0, 1 - 2 * health))
end

-- Over and over (locked: it can't be interrupted).
local function ShowSampleCast(sample, spell)
    PlaceCastBar(sample)
    if not spell or not ns.db.showCasts then
        HideCast(sample)
        return
    end
    local now = GetTime() * 1000
    sample.cast.repeatMs, sample.cast.endMs = spell.seconds * 1000, now + spell.seconds * 1000
    StartCast(sample, spell.channel or false, spell.name, spell.icon, now, sample.cast.endMs, spell.locked or false)
end

-- What a sample's fight changes: its health, who it's attacking, its threat.
-- live[i] holds them for the i-th sample (StartTest sets them).
local live = {}
local function ShowSampleLife(sample, enemy, state)
    local target = state.target
    if target == true then
        local _, class = UnitClass("player")
        ShowTargetOf(sample, UnitName("player"), class, true)
    elseif target then
        ShowTargetOf(sample, target[1], target[2], true)
    else
        ShowTargetOf(sample, nil)
    end
    ShowHealthText(sample, math.floor(state.health * enemy[13] + 0.5), enemy[13], math.floor(state.health * 100 + 0.5))
    sample.lowHealth:SetAlpha(ns.db.lowHealthGlow and state.health < ns.db.lowHealth and 1 or 0)
    sample.health:SetValue(state.health)
    ShowSampleGradient(sample, state.health)
    ShowAggro(sample, state.onYou)
    ShowWarning(sample, state.onYou, state.status)
end

local function ShowSamples()
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        local sample = samples[i]
        if not sample then
            sample = NewCell()
            sample.icons = {}
            sample.cell:EnableMouse(false)
            samples[i] = sample
        end
        ApplyStyle(sample)
        sample.tot.portrait:SetTexture(enemy[14])
        sample.tot.power:SetMinMaxValues(0, 1)
        sample.tot.power:SetValue(1)
        ShowClassification(sample, enemy[11])
        ShowLevel(sample, enemy[16])
        sample.focus:SetAlpha(ns.db.showFocus and enemy[12] and 1 or 0)
        sample.healthText:SetShown(ns.db.healthText ~= "NONE" and ns.db.style ~= "TOT")
        sample.caster = enemy[9] and true or nil -- the casting ones go in the Casters list
        PlaceName(sample)
        sample.name:SetText(enemy[1])
        sample.aggroParts.name:SetText(enemy[1])
        sample.health:SetMinMaxValues(0, 1)
        if ns.db.style == "TOT" then
            sample.health:SetStatusBarColor(1, 1, 1) -- the art's own color
        else
            sample.health:SetStatusBarColor(SampleColor(enemy))
        end
        StyleAggro(sample)
        if sample.warning then sample.warning.parts.name:SetText(enemy[1]) end
        ShowSampleLife(sample, enemy, live[i])
        ShowMarker(sample, enemy[7])
        sample.selection:SetAlpha(enemy[5] and 1 or 0)
        sample.tot.target:SetAlpha(enemy[5] and 1 or 0)
        ShowSampleIcons(sample, SampleDebuffs(i, enemy), enemy[6] or {})
        ShowSampleCrowdControl(sample, enemy[8])
        ShowSampleCast(sample, enemy[9])
    end
end

-- A color changed (Blizzard's color picker sends every step of a drag): the
-- samples take it without starting over.
local function RecolorSamples()
    if not ns.testing then return end
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        local sample = samples[i]
        if ns.db.style ~= "TOT" then sample.health:SetStatusBarColor(SampleColor(enemy)) end
        StyleAggro(sample)
        ShowSampleLife(sample, enemy, live[i])
    end
end

-- The ones fighting (not crowd controlled to stand still, and not the one
-- that isn't fighting yet) lose and gain health, and two switch targets.
local function MoveSamples()
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        local state = live[i]
        if not enemy[18] and enemy[8] ~= "POLYMORPH" and enemy[8] ~= "SAP" then
            state.moves = state.moves + 1
            state.health = state.health + HEALTH_STEPS[(state.moves + i) % #HEALTH_STEPS + 1]
            local targets = SAMPLE_TARGETS[i]
            if targets and state.moves % SWITCH_EVERY == 0 then
                local pick = targets[state.moves / SWITCH_EVERY % #targets + 1]
                state.target, state.status, state.onYou = pick[1], pick[2], pick[1] == true
            end
            ShowSampleLife(samples[i], enemy, state)
        end
    end
end

---------------------------------------------------------------------------
-- Test mode
---------------------------------------------------------------------------

local ticker = CreateFrame("Frame")
ticker:Hide()
local nextMove = 0
ticker:SetScript("OnUpdate", function()
    local now = GetTime()
    for _, sample in ipairs(samples) do
        for _, icon in ipairs(sample.icons) do
            if icon:IsShown() then TickSampleIcon(icon, now) end
        end
        if sample.cc and sample.cc.frame:IsShown() then TickSampleCrowdControl(sample.cc, now) end
        if sample.stun and sample.stun:IsShown() then TickSampleIcon(sample.stun, now) end
    end
    if now >= nextMove then
        nextMove = now + MOVE_SECONDS
        MoveSamples()
    end
end)

-- The Test button shows Stop while the samples do.
local function TestToggled()
    if ns.OnTestToggled then ns.OnTestToggled() end
end

local function EndTest()
    if not ns.testing then return end
    ns.testing = false
    ticker:Hide()
    for _, sample in ipairs(samples) do
        Park(sample.cell)
        HideCast(sample)
    end
    Layout()
    TestToggled()
end

-- The samples' fight starts over each time. Not in a real one.
local function StartTest()
    if InCombatLockdown() then return end
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        live[i] = { health = enemy[2], target = enemy[10], onYou = enemy[4] or false, status = enemy[17], moves = 0 }
    end
    ShowSamples()
    ns.testing = true
    nextMove = GetTime() + MOVE_SECONDS
    ticker:Show()
    Layout()
    TestToggled()
end

local function ToggleTest()
    if ns.testing then EndTest() else StartTest() end
end

---------------------------------------------------------------------------
-- Applying the look
---------------------------------------------------------------------------

-- Bar size, Rows or Style changed.
local function UpdateSize()
    local width = FrameSize()
    title:SetWidth(width)
    holder:SetWidth(width)
    AnchorGrid()
    for _, slot in ipairs(byIndex) do
        ApplyStyle(slot)
        PlaceName(slot)
        PlaceCastBar(slot)
    end
    if ns.testing then ShowSamples() end
    Layout()
end

-- Blizzard's icons may refuse changes in a fight (their aura data is secret
-- then), so a refusal is tried again after it.
local lookPending = false
local function UpdateDebuffLook()
    lookPending = false
    local function Try(update, ...)
        if not pcall(update, ...) then lookPending = true end
    end
    for button, parts in pairs(iconParts) do Try(ApplyIconLook, button, parts) end
    for _, slot in ipairs(byIndex) do
        if slot.debuffs then Try(LayoutIcons, slot.debuffs, "mine", IconSize()) end
        if slot.dispellable then Try(LayoutIcons, slot.dispellable, "dispel", IconSize()) end
        if slot.crowdControlIcon then Try(LayoutIcons, slot.crowdControlIcon, "ccIcon", IconSize()) end
    end
    if ns.testing then ShowSamples() end
end

-- After a fight: the changes the icons refused during it.
local function RetryDebuffLook()
    if lookPending then UpdateDebuffLook() end
end

ns.SAMPLE_ENEMIES, ns.ShowSamples, ns.EndTest, ns.ToggleTest = SAMPLE_ENEMIES, ShowSamples, EndTest, ToggleTest
ns.UpdateSize, ns.UpdateDebuffLook, ns.RetryDebuffLook = UpdateSize, UpdateDebuffLook, RetryDebuffLook
ns.RecolorSamples = RecolorSamples
