-- Test mode: sample frames of the addon's own, not enemies, in the current
-- look, so you can judge it (and drag the list) without pulling mobs. They
-- lose and gain health, switch targets, and two of them cast over and over.
-- /efk test turns them on and off (/efk test still: nothing moves or casts);
-- a fight or a loading screen ends them.
-- (A port of 12.x's Test.lua without the debuff and crowd control samples,
-- which come with Phase 4.)

local _, ns = ...

local ApplyStyle, HideCast, NewCell, Park = ns.ApplyStyle, ns.HideCast, ns.NewCell, ns.Park
local PlaceCastBar, PlaceName, ShowAggro = ns.PlaceCastBar, ns.PlaceName, ns.ShowAggro
local ShowClassification, ShowMarker, ShowTargetOf = ns.ShowClassification, ns.ShowMarker, ns.ShowTargetOf
local StartCast, StyleAggro, ShowGradient, ColorRGB = ns.StartCast, ns.StyleAggro, ns.ShowGradient, ns.ColorRGB
local InfoText, ShortNumber, Layout, samples = ns.InfoText, ns.ShortNumber, ns.Layout, ns.samples
if not (NewCell and Layout and InfoText) then return end -- (a file before this one didn't load)

-- name, health left (0-1), neutral, attacking you, your target, raid marker,
-- cast, its target (true: you; or { name, class }), classification, your
-- focus, health when full, level, creature type, class (a token), not
-- fighting yet (it doesn't move).
local SAMPLE_ENEMIES = {
    { "Defias Thug", 0.15, false, true, true, 8, nil, true, "elite", nil, 2400, 20, "Humanoid", "ROGUE" },
    { "Kobold Geomancer", 0.45, false, true, false, 7,
        { name = "Fireball", icon = "Interface\\Icons\\Spell_Fire_FlameBolt", seconds = 3 },
        true, nil, true, 1100, 9, "Humanoid", "MAGE" },
    { "Adult Plainstrider", 0.9, true, false, false, nil, nil, nil, "rare", nil, 860, 12, "Beast", nil },
    { "Draconic Mageweaver", 0.7, false, false, false, nil,
        { name = "Frostbolt", icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", seconds = 2.5 },
        { "Uther", "PALADIN" }, "elite", nil, 5700, 52, "Dragonkin", "PALADIN" },
    { "Riverpaw Mystic", 0.6, false, false, false, nil,
        { name = "Healing Wave", icon = "Interface\\Icons\\Spell_Nature_MagicImmunity", seconds = 3, locked = true },
        { "Jaina", "MAGE" }, nil, nil, 1300, 15, "Humanoid", "SHAMAN" },
    { "Mangy Wolf", 1, false, false, false, nil, nil, nil, nil, nil, 280, 7, "Beast", nil, true },
}
-- Who the Kobold Geomancer and the Riverpaw Mystic switch between.
local SAMPLE_TARGETS = { [2] = { true, { "Uther", "PALADIN" } }, [5] = { { "Jaina", "MAGE" }, true } }
local MOVE_SECONDS, SWITCH_EVERY = 2, 3
-- They add up to nothing, so each one's health goes round near where it started.
local HEALTH_STEPS = { -0.06, -0.04, 0.05, -0.08, 0.03, -0.05, 0.1, 0.05 }

local live = {} -- live[i]: the i-th sample's health and target (StartTest)
local still = false -- /efk test still: nothing moves or casts, to look at the bars

local function SampleColor(enemy)
    local mode = ns.db.barColor
    if mode == "CUSTOM" then return ColorRGB("barCustomColor") end
    if mode == "HEALTH" then return ColorRGB("healthFullColor") end
    return ColorRGB(enemy[3] and "neutralColor" or "hostileColor")
end

-- What a sample's fight changes: its health, who it's attacking.
local function ShowSampleLife(sample, enemy, state)
    local target = state.target
    if target == true then
        ShowTargetOf(sample, nil, nil, nil, true)
    elseif target then
        ShowTargetOf(sample, target[1], target[2], true)
    else
        ShowTargetOf(sample, nil)
    end
    local health = math.max(0, math.min(1, state.health))
    sample.health:SetValue(health)
    sample.lowHealth:SetAlpha(ns.db.lowHealthGlow and health < ns.db.lowHealth and 1 or 0)
    local shown = ns.db.barColor == "HEALTH"
    ShowGradient(sample.health, shown)
    if shown then
        sample.health.gradient.mid:SetAlpha(math.min(1, 2 * (1 - health)))
        sample.health.gradient.low:SetAlpha(math.max(0, 1 - 2 * health))
    end
    sample.hp:SetText(ShortNumber(health * enemy[11]))
    ShowAggro(sample, target == true)
end

local function ShowSampleCast(sample, spell)
    PlaceCastBar(sample)
    if not spell or not ns.db.showCasts then
        HideCast(sample)
        return
    end
    local now = GetTime() * 1000
    sample.cast.repeatMs, sample.cast.endMs = spell.seconds * 1000, now + spell.seconds * 1000
    StartCast(sample, false, spell.name, spell.icon, now, sample.cast.endMs, spell.locked or false)
end

local function ShowSamples()
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        local sample = samples[i]
        if not sample then
            sample = NewCell()
            sample.cell:EnableMouse(false)
            samples[i] = sample
        end
        ApplyStyle(sample)
        ShowClassification(sample, enemy[9])
        sample.focus:SetAlpha(ns.db.showFocus and enemy[10] and 1 or 0)
        sample.caster = enemy[7] and true or nil -- (the casting ones go in the Casters list)
        sample.name:SetText(enemy[1])
        sample.aggroParts.name:SetText(enemy[1])
        local className = enemy[14] and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[enemy[14]] or enemy[14])
        sample.info:SetText(InfoText(enemy[12], enemy[9], enemy[13], className, enemy[14], false))
        sample.health:SetMinMaxValues(0, 1)
        sample.health:SetStatusBarColor(SampleColor(enemy))
        StyleAggro(sample)
        ShowMarker(sample, enemy[6])
        PlaceName(sample)
        ShowSampleLife(sample, enemy, live[i])
        sample.selection:SetAlpha(enemy[5] and 1 or 0)
        sample.health:SetAlpha(enemy[15] and ns.FADED or 1)
        ShowSampleCast(sample, not still and enemy[7] or nil)
    end
end

local function MoveSamples()
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        local state = live[i]
        if not enemy[15] then
            state.moves = state.moves + 1
            state.health = state.health + HEALTH_STEPS[(state.moves + i) % #HEALTH_STEPS + 1]
            local targets = SAMPLE_TARGETS[i]
            if targets and state.moves % SWITCH_EVERY == 0 then
                state.target = targets[state.moves / SWITCH_EVERY % #targets + 1]
            end
            ShowSampleLife(samples[i], enemy, state)
        end
    end
end

local ticker = CreateFrame("Frame")
ticker:Hide()
local nextMove = 0
ticker:SetScript("OnUpdate", function()
    if not ns.testing or still then return end
    local now = GetTime()
    if now >= nextMove then
        nextMove = now + MOVE_SECONDS
        MoveSamples()
    end
end)

local function EndTest()
    if not ns.testing then return end
    ns.testing = false
    ticker:Hide()
    for _, sample in ipairs(samples) do
        Park(sample.cell)
        HideCast(sample)
    end
    Layout()
end

-- Not in a fight (the frames can't be moved then).
local function StartTest(frozen)
    still = frozen and true or false
    if InCombatLockdown() then
        print("|cffff5e00Enemy Frames|r: test mode can't start in combat.")
        return
    end
    for i, enemy in ipairs(SAMPLE_ENEMIES) do
        live[i] = { health = enemy[2], target = enemy[8], moves = 0 }
    end
    ns.testing = true
    ShowSamples()
    nextMove = GetTime() + MOVE_SECONDS
    ticker:Show()
    Layout()
end

local function ToggleTest(frozen)
    if ns.testing then EndTest() else StartTest(frozen) end
end

SLASH_ENEMYFRAMESKRONOS1, SLASH_ENEMYFRAMESKRONOS2 = "/efk", "/enemyframes"
SlashCmdList.ENEMYFRAMESKRONOS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "test" then
        ToggleTest()
    elseif msg == "test still" or msg == "still" then
        ToggleTest(true)
    else
        print("|cffff5e00Enemy Frames|r: /efk test - sample frames with casts, on or off")
        print("|cffff5e00Enemy Frames|r: /efk test still - the same, standing still and not casting")
    end
end

ns.ShowSamples, ns.EndTest, ns.ToggleTest = ShowSamples, EndTest, ToggleTest
