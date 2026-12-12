-- Config mode (was test mode): sample frames of the addon's own, not
-- enemies, in the current look, so you can set it up (and drag the list)
-- without pulling mobs. Two states: World, and Battleground (a made-up enemy
-- team, with the battleground frames' own position and settings). They
-- lose and gain health, switch targets, and two of them cast over and over.
-- /efkc turns them on and off (/efkc still: nothing moves or casts;
-- /efk alone opens the settings window, Settings.lua);
-- a fight or a loading screen ends them.
-- They also show debuffs (with stacks and the time left), buffs you can
-- dispel, crowd control over the bar (Polymorph, Freezing Trap) and a stun
-- left of it; the times run down and start over (test still: they stand).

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
-- Each sample's auras: spell ID (for its name and icon in your language),
-- the icon if the game has no such spell, its English name, the dispel
-- type, its duration, the seconds left at the start, stacks. The first list
-- is harmful, the second helpful. Crowd control is told apart by name, as
-- an enemy's is (Auras.lua).
local I = "Interface\\Icons\\"
local SAMPLE_AURAS = {
    { {
        { 772, I .. "Ability_Gouge", "Rend", nil, 21, 14 },
        { 7386, I .. "Ability_Warrior_Sunder", "Sunder Armor", nil, 30, 26, 5 },
        { 1160, I .. "Ability_Warrior_WarCry", "Demoralizing Shout", nil, 30, 8 },
        { 1715, I .. "Ability_ShockWave", "Hamstring", nil, 15, 4 },
        { 853, I .. "Spell_Holy_SealOfMight", "Hammer of Justice", "Magic", 6, 4 },
    }, {} },
    { {
        { 172, I .. "Spell_Shadow_AbominationExplosion", "Corruption", "Magic", 18, 11 },
        { 980, I .. "Spell_Shadow_CurseOfSargeras", "Curse of Agony", "Curse", 24, 19 },
    }, {
        { 168, I .. "Spell_Frost_FrostArmor02", "Frost Armor", "Magic", 1800, 1420 },
    } },
    { {
        { 118, I .. "Spell_Nature_Polymorph", "Polymorph", "Magic", 50, 37 },
    }, {} },
    { {
        { 589, I .. "Spell_Shadow_ShadowWordPain", "Shadow Word: Pain", "Magic", 18, 7 },
    }, {
        { 8269, I .. "Ability_Druid_ChallangingRoar", "Frenzy", nil, 0, 0 },
        { 1459, I .. "Spell_Holy_MagicalSentry", "Arcane Intellect", "Magic", 1800, 95 },
    } },
    { {
        { 770, I .. "Spell_Nature_FaerieFire", "Faerie Fire", "Magic", 40, 33 },
        { 8921, I .. "Spell_Nature_StarFall", "Moonfire", "Magic", 12, 9 },
        { 5570, I .. "Spell_Nature_InsectSwarm", "Insect Swarm", nil, 12, 2.5 },
    }, {
        { 324, I .. "Spell_Nature_LightningShield", "Lightning Shield", "Magic", 600, 340 },
    } },
    { {
        { 3355, I .. "Spell_Frost_ChainsOfIce", "Freezing Trap Effect", "Magic", 20, 16 },
    }, {} },
}

-- Who the Kobold Geomancer and the Riverpaw Mystic switch between.
local SAMPLE_TARGETS = { [2] = { true, { "Uther", "PALADIN" } }, [5] = { { "Jaina", "MAGE" }, true } }
local MOVE_SECONDS, SWITCH_EVERY = 2, 3
-- They add up to nothing, so each one's health goes round near where it started.
local HEALTH_STEPS = { -0.06, -0.04, 0.05, -0.08, 0.03, -0.05, 0.1, 0.05 }

-- Config mode's Battleground state: a made-up enemy team. Every third player
-- is "in sight" (a live bar, some casting); the rest are dimmed stand-ins,
-- as the roster shows players whose nameplate isn't up (Roster.lua).
local BG_NAMES = {
    "Grommash", "Zulkara", "Thrallion", "Vexmora", "Draknor", "Selyra", "Murgash", "Kaelith", "Bonecrush", "Nyxara",
    "Tarvok", "Rhuzak", "Lyssandra", "Gorvak", "Shadowmend", "Ketra", "Brakkus", "Ilvanna", "Snagtooth", "Morwen",
    "Durgan", "Zethra", "Krull", "Asheya", "Volgrim", "Tessaly", "Ruknar", "Ophira", "Grimtusk", "Faelis",
    "Hrogar", "Senna", "Barthok", "Ylvara", "Skarn", "Mirelle", "Jorruk", "Qelith", "Torvash", "Elunara",
}
local BG_CASTS = {
    MAGE = { name = "Frostbolt", icon = I .. "Spell_Frost_FrostBolt02", seconds = 3 },
    PRIEST = { name = "Greater Heal", icon = I .. "Spell_Holy_GreaterHeal", seconds = 3 },
    WARLOCK = { name = "Shadow Bolt", icon = I .. "Spell_Shadow_ShadowBolt", seconds = 3 },
    DRUID = { name = "Healing Touch", icon = I .. "Spell_Nature_HealingTouch", seconds = 3.5 },
    SHAMAN = { name = "Healing Wave", icon = I .. "Spell_Nature_MagicImmunity", seconds = 3 },
    PALADIN = { name = "Holy Light", icon = I .. "Spell_Holy_HolyBolt", seconds = 2.5 },
}
local BG_SIZES = { 10, 15, 40 }

local function BGSamples(size)
    local hybrid = UnitFactionGroup("player") == "Horde" and "PALADIN" or "SHAMAN" -- (the other side's)
    local classes = { "WARRIOR", "MAGE", "PRIEST", "ROGUE", "DRUID", "HUNTER", "WARLOCK", hybrid }
    local list = {}
    for i = 1, size do
        local class = classes[(i * 5) % #classes + 1]
        local inSight = i % 3 == 1
        -- (L, 2026-12-12) every player in sight with a cast casts, so the
        -- 10-player preview shows casts too (a Druid and a Priest).
        local cast = inSight and BG_CASTS[class] or nil
        -- (the sample format above; 16: a player, 17: a stand-in, 18: its auras)
        -- (L: incoming pain) every sixth player, casting, has you as their target.
        list[i] = { BG_NAMES[i], 0.25 + (i * 37 % 70) / 100, false, i == 4, false, nil, cast, i % 6 == 1 or nil, nil, nil,
            3600 + i * 40, i == 4 and 57 or 60, nil, class, -- (one below 60: its level shows)
            false, true, not inSight, inSight and SAMPLE_AURAS[i % #SAMPLE_AURAS + 1] }
    end
    return list
end

local live = {} -- live[i]: the i-th sample's health and target (StartTest)
local still = false -- still: nothing moves or casts, to look at the bars
local state, bgSize = "WORLD", 10 -- config mode's state, and the made-up team's size
local enemies = SAMPLE_ENEMIES -- the samples shown now (World or Battleground)
local worldCells, bgCells = {}, {} -- cells[i]: the i-th sample's frame

local function Cells() return state == "BG" and bgCells or worldCells end

local function SampleColor(enemy)
    local mode = ns.db.barColor
    if mode == "CUSTOM" then return ColorRGB("barCustomColor") end
    if mode == "HEALTH" then return ColorRGB("healthFullColor") end
    local color = mode == "CLASS" and enemy[16] and RAID_CLASS_COLORS[enemy[14]]
    if color then return color.r, color.g, color.b end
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
        local see = sample.seeAlpha or 1 -- (a cast behind the bar, Frames.lua SeeThrough)
        sample.health.gradient.mid:SetAlpha(math.min(1, 2 * (1 - health)) * see)
        sample.health.gradient.low:SetAlpha(math.max(0, 1 - 2 * health) * see)
    end
    sample.hp:SetText(ShortNumber(health * enemy[11]))
    ShowAggro(sample, target == true)
    if ns.SetOnMe then ns.SetOnMe(sample, target == true and enemy[16]) end -- (an enemy player on you)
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

-- A sample's auras as UnitAura would give them: running (starting over at
-- their end) or, standing still, frozen at their seconds left.
local function SampleAuraList(list)
    local now, auras = GetTime(), {}
    for _, spec in ipairs(list) do
        local name, _, icon = GetSpellInfo(spec[1])
        local duration, left = spec[5], spec[6]
        auras[#auras + 1] = { name = name or spec[3], icon = icon or spec[2], kind = spec[4], count = spec[7] or 0,
            duration = duration, expiration = duration > 0 and now + left or 0,
            loop = not still or nil, frozen = still and duration > 0 and left or nil }
    end
    return auras
end

local function ShowSampleAuras(sample, spec)
    if not ns.ShowSampleAuras then return end
    if ns.StyleAuras then ns.StyleAuras(sample) end
    spec = spec or { {}, {} }
    ns.ShowSampleAuras(sample, SampleAuraList(spec[1]), SampleAuraList(spec[2]))
end

local function ShowSample(sample, enemy, i)
    ApplyStyle(sample)
    ShowClassification(sample, enemy[9])
    sample.focus:SetAlpha(ns.db.showFocus and enemy[10] and 1 or 0)
    sample.caster = enemy[7] and true or nil -- (the casting ones go in the Casters list)
    sample.name:SetText(enemy[1])
    sample.aggroParts.name:SetText(enemy[1])
    -- A player's name in class color (battleground frames: Class color on).
    local color = enemy[16] and ns.db.bgClassColor ~= "BAR" and RAID_CLASS_COLORS[enemy[14]]
    sample.nameColor, sample.dimmed = color and { color.r, color.g, color.b } or nil, nil
    sample.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
    local className = enemy[14] and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[enemy[14]] or enemy[14])
    sample.info:SetText(InfoText(enemy[12], enemy[9], enemy[13], className, enemy[14], enemy[16] or false))
    sample.health:SetMinMaxValues(0, 1)
    sample.health:SetStatusBarColor(SampleColor(enemy))
    StyleAggro(sample)
    ShowMarker(sample, enemy[6])
    PlaceName(sample)
    sample.cell:SetAlpha(1)
    sample.top:SetAlpha(1)
    if enemy[17] then -- a battleground stand-in: not visible now
        ShowAggro(sample, false)
        if ns.SetOnMe then ns.SetOnMe(sample, false) end
        ShowTargetOf(sample, nil)
        sample.selection:SetAlpha(0)
        HideCast(sample)
        ShowSampleAuras(sample, nil)
        if ns.StyleStandIn then ns.StyleStandIn(sample, enemy[1], enemy[14]) end
        if ns.ShowSampleCooldowns then ns.ShowSampleCooldowns(sample, enemy[14], i, still) end
        return
    end
    if ns.ShowStandInMarks then ns.ShowStandInMarks(sample) end
    ShowSampleLife(sample, enemy, live[i])
    sample.selection:SetAlpha(enemy[5] and 1 or 0)
    sample.health:SetAlpha(enemy[15] and ns.FADED or 1)
    ShowSampleCast(sample, not still and enemy[7] or nil)
    ShowSampleAuras(sample, enemy[18] or (not enemy[16] and SAMPLE_AURAS[i]) or nil)
    if ns.ShowSampleCooldowns then ns.ShowSampleCooldowns(sample, enemy[14], i, still) end
end

-- The samples into the list Layout shows (ns.samples): the world's in their
-- order; a battleground's sorted like the roster, stand-ins left out with
-- Out-of-sight players: Hidden.
local function ShowSamples()
    local cells, entries = Cells(), {}
    for i, enemy in ipairs(enemies) do
        local sample = cells[i]
        if not sample then
            sample = NewCell()
            -- Config mode: click and hold anywhere on a sample to drag the
            -- list (the title's own drag, Core.lua).
            local cell = sample.cell
            cell:EnableMouse(true)
            cell:RegisterForDrag("LeftButton")
            cell:SetScript("OnDragStart", function() ns.title:GetScript("OnDragStart")(ns.title) end)
            cell:SetScript("OnDragStop", function() ns.title:GetScript("OnDragStop")(ns.title) end)
            -- The mouse wheel over a sample: the frames' size (Shift: fine steps).
            cell:EnableMouseWheel(true)
            cell:SetScript("OnMouseWheel", function(_, delta) if ns.WheelScale then ns.WheelScale(delta) end end)
            cells[i] = sample
        end
        if enemy[17] and ns.db.bgOutOfSight == "HIDE" then
            Park(sample.cell, true)
            HideCast(sample)
        else
            ShowSample(sample, enemy, i)
            entries[#entries + 1] = { slot = sample, name = enemy[1], class = enemy[14],
                health = enemy[17] and 2 or live[i].health, joined = i }
        end
    end
    if state == "BG" and ns.SortRoster then ns.SortRoster(entries) end
    wipe(samples)
    for i, entry in ipairs(entries) do samples[i] = entry.slot end
end

local function MoveSamples()
    local cells = Cells()
    for i, enemy in ipairs(enemies) do
        local state = live[i]
        if not enemy[15] and not enemy[17] then
            state.moves = state.moves + 1
            state.health = state.health + HEALTH_STEPS[(state.moves + i) % #HEALTH_STEPS + 1]
            local targets = SAMPLE_TARGETS[i]
            if not enemy[16] and targets and state.moves % SWITCH_EVERY == 0 then
                state.target = targets[state.moves / SWITCH_EVERY % #targets + 1]
            end
            ShowSampleLife(cells[i], enemy, state)
        end
    end
end

local ticker -- (a timer, not per frame)

-- (L) the mouse wheel sizes the frames anywhere over them in config mode:
-- the gaps between bars and the icon strips too. One frame under the list
-- (the bars and strips take no wheel of their own: it falls through to it).
local WHEEL_MARGIN = 320
local wheel = CreateFrame("Frame", nil, ns.grid)
wheel:SetPoint("TOPLEFT", -WHEEL_MARGIN, 20)
wheel:SetPoint("BOTTOMRIGHT", WHEEL_MARGIN, -20)
wheel:SetFrameLevel(ns.grid:GetFrameLevel())
wheel:EnableMouseWheel(true)
wheel:SetScript("OnMouseWheel", function(_, delta) if ns.WheelScale then ns.WheelScale(delta) end end)
wheel:Hide()

local function ParkSamples()
    for _, cells in ipairs({ worldCells, bgCells }) do
        for _, sample in ipairs(cells) do
            Park(sample.cell, true)
            HideCast(sample)
        end
    end
end

-- The samples for the current state, from the start.
local function Restart()
    enemies = state == "BG" and BGSamples(bgSize) or SAMPLE_ENEMIES
    for i, enemy in ipairs(enemies) do
        live[i] = { health = enemy[2], target = enemy[8], moves = 0 }
    end
    ParkSamples()
    ShowSamples()
    Layout()
end

local function EndTest()
    if not ns.testing then return end
    ns.testing, ns.configuring = false, false
    if ticker then ticker:Cancel() ticker = nil end
    ParkSamples()
    wipe(samples)
    wheel:Hide()
    if ns.UseProfile then ns.UseProfile(ns.InBG and ns.InBG()) end -- (the frames for where you are)
    if ns.UseBGScale then ns.UseBGScale(ns.BGKind()) end
    Layout()
    if ns.OnTestToggled then ns.OnTestToggled() end -- (the settings window and the config bar)
end

-- Config mode: the samples, the list draggable, the settings window and the
-- config bar (Settings.lua). Not in a fight (the frames can't move then).
local function StartTest(frozen)
    still = frozen and true or false
    if InCombatLockdown() then
        print("|cffff5e00Enemy Frames|r: config mode can't start in combat.")
        return
    end
    state = ns.InBG and ns.InBG() and "BG" or "WORLD"
    ns.testing, ns.configuring = true, true
    wheel:Show()
    if ns.UseProfile then ns.UseProfile(state == "BG") end
    if state == "BG" then bgSize = ns.db.bgPreview or bgSize end
    if ns.UseBGScale then ns.UseBGScale(ns.BGKind(bgSize)) end
    Restart()
    if ticker then ticker:Cancel() end
    ticker = C_Timer.NewTicker(MOVE_SECONDS, function()
        if ns.testing and not still then MoveSamples() end
    end)
    if ns.OnTestToggled then ns.OnTestToggled() end
end

-- World or Battleground (state "WORLD" / "BG"), and the made-up team's size.
local function SetConfigState(newState, size)
    if not ns.testing then return end
    state = newState
    if ns.UseProfile then ns.UseProfile(state == "BG") end
    bgSize = size or (state == "BG" and ns.db.bgPreview) or bgSize
    if ns.UseBGScale then ns.UseBGScale(ns.BGKind(bgSize)) end
    Restart()
    if ns.OnTestToggled then ns.OnTestToggled() end
end

local function ConfigState() return state, bgSize end

local function ToggleTest(frozen)
    if ns.testing then EndTest() else StartTest(frozen) end
end

SLASH_ENEMYFRAMESKRONOS1, SLASH_ENEMYFRAMESKRONOS2 = "/efk", "/enemyframes"
SlashCmdList.ENEMYFRAMESKRONOS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "auras" and ns.PrintAuras then
        ns.PrintAuras()
    elseif (msg == "" or msg == "options") and ns.ToggleSettings then
        ns.ToggleSettings()
    else
        print("|cffff5e00Enemy Frames|r: /efk - the settings window, open or closed")
        print("|cffff5e00Enemy Frames|r: /efkc - config mode: sample frames to set up the world's and the battleground's frames")
        print("|cffff5e00Enemy Frames|r: /efkc still - the same, standing still and not casting")
        print("|cffff5e00Enemy Frames|r: /efk auras - your target's auras as the game gives them (to check timers)")
    end
end

-- /efkc: config mode on or off (/efkc still: nothing moves or casts).
SLASH_ENEMYFRAMESKRONOSCONFIG1 = "/efkc"
SlashCmdList.ENEMYFRAMESKRONOSCONFIG = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    ToggleTest(msg == "still")
end

ns.ShowSamples, ns.EndTest, ns.ToggleTest = ShowSamples, EndTest, ToggleTest
ns.SetConfigState, ns.ConfigState, ns.BG_SIZES = SetConfigState, ConfigState, BG_SIZES
