local _, ns = ...

-- Enemy cooldowns (L): big timer icons right of an enemy player's bar
-- (left of it in a mirrored list) for the important spells and trinkets
-- they used. Event driven: one combat log listener, one timer per cooldown
-- for its end; the icons' numbers run on Auras.lua's shared ticker.
--
-- How it knows: the 1.12.1 server sends every cast that isn't triggered
-- by another spell to everyone near the caster (vmangos Spell.cpp,
-- IsNeedSendToClient and SendSpellGo: SendObjectMessageToSet); jimsproxy
-- passes SMSG_SPELL_GO on (SpellHandler.cs HandleSpellGo); the client turns
-- it into SPELL_CAST_SUCCESS. This client gives 0 as the spell ID for
-- players (LibClassicCasterino reads the name for that), so spells are
-- matched by name, in your client's language (GetSpellInfo of the IDs).

local NewIcon, StyleIcon, ShowIcon, HideIcon = ns.NewAuraIcon, ns.StyleAuraIcon, ns.ShowAuraIcon, ns.HideAuraIcon
local IconSize, STRIP_START = ns.IconSize, ns.STRIP_START -- (STRIP_START: the first icon in the strip beside the bar, Auras.lua)
if not (NewIcon and IconSize and STRIP_START) then return end -- (a file before this one didn't load)

local MAX_COOLDOWNS = 4 -- icons on one side of a bar, the soonest back first
local PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0x400
local HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0x40
local band, GetTime = bit.band, GetTime

-- Spell ID = { seconds, group }. Seconds: the 1.12.1 Spell.dbc's
-- RecoveryTime or CategoryRecoveryTime (the bigger), without talents.
-- Trinkets: their item's cooldown (jimsproxy CSV ItemEffect: 300000 ms for
-- every PvP trinket, 600000 for the Net-o-Matic Projector). Group: what
-- Preparation ("ROGUE") and Cold Snap ("FROST") finish; a number is a
-- shared cooldown (Spell.dbc category 19: the three shocks).
local SPELLS = {
    -- Warrior
    [6552] = { 10 }, -- Pummel
    [72] = { 12 }, -- Shield Bash
    [20252] = { 30 }, -- Intercept
    [100] = { 15 }, -- Charge
    [18499] = { 30 }, -- Berserker Rage
    [5246] = { 180 }, -- Intimidating Shout
    [1719] = { 1800 }, -- Recklessness
    [871] = { 1800 }, -- Shield Wall
    [20230] = { 1800 }, -- Retaliation
    [12328] = { 180 }, -- Death Wish
    [676] = { 60 }, -- Disarm
    [12809] = { 45 }, -- Concussion Blow
    -- Rogue
    [1766] = { 10, "ROGUE" }, -- Kick
    [1776] = { 10, "ROGUE" }, -- Gouge
    [2094] = { 300, "ROGUE" }, -- Blind
    [1856] = { 300, "ROGUE" }, -- Vanish
    [5277] = { 300, "ROGUE" }, -- Evasion
    [2983] = { 300, "ROGUE" }, -- Sprint
    [408] = { 20, "ROGUE" }, -- Kidney Shot
    [14177] = { 180, "ROGUE" }, -- Cold Blood
    [13750] = { 300, "ROGUE" }, -- Adrenaline Rush
    [13877] = { 120, "ROGUE" }, -- Blade Flurry
    [14183] = { 120, "ROGUE" }, -- Premeditation
    [14185] = { 600 }, -- Preparation
    -- Mage
    [2139] = { 30 }, -- Counterspell
    [1953] = { 15 }, -- Blink
    [11958] = { 300, "FROST" }, -- Ice Block
    [122] = { 25, "FROST" }, -- Frost Nova
    [12472] = { 600 }, -- Cold Snap
    [12051] = { 480 }, -- Evocation
    [12043] = { 180 }, -- Presence of Mind
    [12042] = { 180 }, -- Arcane Power
    [11129] = { 180 }, -- Combustion
    -- Priest
    [8122] = { 30 }, -- Psychic Scream
    [15487] = { 45 }, -- Silence
    [10060] = { 180 }, -- Power Infusion
    [14751] = { 180 }, -- Inner Focus
    [6346] = { 30 }, -- Fear Ward
    [13908] = { 600 }, -- Desperate Prayer
    -- Warlock
    [6789] = { 120 }, -- Death Coil
    [5484] = { 40 }, -- Howl of Terror
    [18708] = { 900 }, -- Fel Domination
    [18288] = { 180 }, -- Amplify Curse
    -- Druid
    [5211] = { 60 }, -- Bash
    [16979] = { 15 }, -- Feral Charge
    [22812] = { 60 }, -- Barkskin
    [17116] = { 180 }, -- Nature's Swiftness (the shaman's has the same name and time)
    [29166] = { 360 }, -- Innervate
    [1850] = { 300 }, -- Dash
    [22842] = { 180 }, -- Frenzied Regeneration
    -- Hunter
    [19503] = { 30 }, -- Scatter Shot
    [1499] = { 15 }, -- Freezing Trap
    [19577] = { 60 }, -- Intimidation
    [19263] = { 300 }, -- Deterrence
    [5384] = { 30 }, -- Feign Death
    [19574] = { 120 }, -- Bestial Wrath
    [3045] = { 300 }, -- Rapid Fire
    [19386] = { 120 }, -- Wyvern Sting
    -- Paladin
    [853] = { 60 }, -- Hammer of Justice
    [642] = { 300 }, -- Divine Shield
    [1022] = { 300 }, -- Blessing of Protection
    [1044] = { 20 }, -- Blessing of Freedom
    [633] = { 3600 }, -- Lay on Hands
    [20216] = { 120 }, -- Divine Favor
    [20066] = { 60 }, -- Repentance
    [498] = { 300 }, -- Divine Protection
    -- Shaman
    [8042] = { 6, 19 }, -- Earth Shock
    [8050] = { 6, 19 }, -- Flame Shock
    [8056] = { 6, 19 }, -- Frost Shock
    [8177] = { 15 }, -- Grounding Totem
    [16190] = { 300 }, -- Mana Tide Totem
    [16166] = { 180 }, -- Elemental Mastery
    -- Racials
    [7744] = { 120 }, -- Will of the Forsaken
    [20589] = { 60 }, -- Escape Artist
    [20594] = { 180 }, -- Stoneform
    [20600] = { 180 }, -- Perception
    [20549] = { 120 }, -- War Stomp
    [20554] = { 180 }, -- Berserking
    [20572] = { 120 }, -- Blood Fury
    [20580] = { 10 }, -- Shadowmeld
    -- Trinkets and items (the PvP trinket's spell is named by what it frees from)
    [5579] = { 300 }, -- Immune Root/Snare/Stun
    [23273] = { 300 }, -- Immune Charm/Fear/Polymorph
    [23274] = { 300 }, -- Immune Fear/Polymorph/Snare
    [23276] = { 300 }, -- Immune Fear/Polymorph/Stun
    [23277] = { 300 }, -- Immune Charm/Fear/Stun
    [13120] = { 600 }, -- Net-o-Matic
}
local RESETS = { [14185] = "ROGUE", [12472] = "FROST" } -- Preparation, Cold Snap

-- Potions, healthstones / runes and explosives: each group shares one
-- cooldown, so one icon per group shows the last one used. Item cooldown
-- categories from jimsproxy CSV ItemEffect1.csv (SpellCategoryID 4 = 120 s,
-- 1153 = 120 s, 24 = 60 s). Spell ID = { group, buff seconds, own seconds }.
-- Buff: how long its effect stays on the user (1.12.1 Spell.dbc duration),
-- only where that's shorter than the group's cooldown; while it lasts the
-- icon glows green and counts the effect down, then shows the cooldown.
-- Own: an item cooldown of its own besides the group's (a second icon).
-- Names as Spell.dbc has them; same-name spells checked: the battleground
-- power-ups "Speed" / "Restoration" are cast by their object, not a player.
local GROUPS = { POTION = 120, STONE = 120, EXPLOSIVE = 60 }
local ITEMS = {
    -- Potions (item category 4)
    [6615] = { "POTION", 30 }, -- Free Action
    [24364] = { "POTION", 5 }, -- Living Free Action
    [3169] = { "POTION", 6 }, -- Invulnerability (Limited Invulnerability Potion)
    [2379] = { "POTION", 15 }, -- Speed (Swiftness Potion)
    [11359] = { "POTION", 30 }, -- Restoration (Restorative Potion)
    [17528] = { "POTION", 20 }, -- Mighty Rage
    [11392] = { "POTION", 18, 600 }, -- Invisibility
    [3680] = { "POTION", 15, 600 }, -- Lesser Invisibility
    [17534] = { "POTION" }, -- Healing Potion (Major; every rank has this name)
    [17531] = { "POTION" }, -- Restore Mana (Major; every rank has this name)
    [17540] = { "POTION" }, -- Greater Stoneshield
    [17543] = { "POTION" }, -- Fire Protection (also the lesser potion's name)
    [17544] = { "POTION" }, -- Frost Protection
    [17546] = { "POTION" }, -- Nature Protection
    [17548] = { "POTION" }, -- Shadow Protection
    [17549] = { "POTION" }, -- Arcane Protection
    [11364] = { "POTION" }, -- Resistance (Magic Resistance Potion)
    -- Healthstones and runes (item category 1153)
    [11732] = { "STONE" }, -- Major Healthstone (and its talented versions)
    [5723] = { "STONE" }, -- Greater Healthstone
    [5720] = { "STONE" }, -- Healthstone
    [6263] = { "STONE" }, -- Lesser Healthstone
    [6262] = { "STONE" }, -- Minor Healthstone
    [15700] = { "STONE" }, -- Whipper Root Tuber
    [15701] = { "STONE" }, -- Night Dragon's Breath
    [16666] = { "STONE" }, -- Demonic Rune
    [27869] = { "STONE" }, -- Dark Rune
    -- Explosives (item category 24)
    [19769] = { "EXPLOSIVE" }, -- Thorium Grenade
    [4068] = { "EXPLOSIVE" }, -- Iron Grenade
    [13808] = { "EXPLOSIVE" }, -- M73 Frag Grenade
    [23063] = { "EXPLOSIVE" }, -- Dense Dynamite
    [12419] = { "EXPLOSIVE" }, -- Solid Dynamite
    [8331] = { "EXPLOSIVE" }, -- Ez-Thro Dynamite (I and II)
    [19821] = { "EXPLOSIVE" }, -- Arcane Bomb
    [5134] = { "EXPLOSIVE" }, -- Flash Bomb
    [4060] = { "EXPLOSIVE" }, -- Discombobulate (Discombobulator Ray)
    [13241] = { "EXPLOSIVE", nil, 300 }, -- Goblin Sapper Charge
    [19784] = { "EXPLOSIVE" }, -- Dark Iron Bomb
    [12543] = { "EXPLOSIVE" }, -- Hi-Explosive Bomb
    [12421] = { "EXPLOSIVE" }, -- Mithril Frag Bomb
    [4069] = { "EXPLOSIVE" }, -- Big Iron Bomb
}

-- byName[spell name] = { id, seconds, group, icon, key, buff, own, kind };
-- key: what a cast puts on cooldown (the shared category, or the name).
-- kind (L: tell them apart): "CONSUME" (potions, healthstones, runes),
-- "ENGI" (explosives, engineering trinkets) or "MAJOR" (class cooldowns,
-- PvP trinkets).
local ENGINEERING = { [13120] = true } -- Net-o-Matic
local byName = {}
for id, spell in pairs(SPELLS) do
    local name, _, icon = GetSpellInfo(id)
    if name then
        byName[name] = { id = id, name = name, seconds = spell[1], group = spell[2], icon = icon,
            key = type(spell[2]) == "number" and spell[2] or name, kind = ENGINEERING[id] and "ENGI" or "MAJOR" }
    end
end
for id, item in pairs(ITEMS) do
    local name, _, icon = GetSpellInfo(id)
    if name then
        byName[name] = { id = id, name = name, seconds = GROUPS[item[1]], icon = icon, key = item[1],
            buff = item[2], own = item[3], kind = item[1] == "EXPLOSIVE" and "ENGI" or "CONSUME" }
    end
end

-- active[player name][key] = { name, icon, duration, expiration, group }
local active = {}

local function Prune(list, now)
    for key, cd in pairs(list) do
        if cd.expiration <= now then list[key] = nil end
    end
end

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------

local function Parts(slot)
    local parts = slot.cooldowns
    if parts then return parts end
    local holder = CreateFrame("Frame", nil, slot.cell)
    holder:SetAllPoints(slot.cell)
    holder:SetFrameLevel(slot.health:GetFrameLevel() + 14) -- (with the auras: above the bar, its glows, text and cast bar)
    holder:SetIgnoreParentAlpha(true) -- (an out-of-sight row is dimmed; its cooldowns stay bright)
    parts = { holder = holder, icons = {} } -- (icons made as they're needed: Show)
    slot.cooldowns = parts
    return parts
end

-- The room the icons take beside the bar, which the debuffs (and crowd
-- control's icon in a mirrored list) move past (Auras.lua).
local function Room(slot) return slot.cooldownRoom or 0 end

-- An icon on its side of the bar: rightward, or leftward in a mirrored
-- list (the left one of two BG lists); other: the other side (consumables
-- in one list).
local function Anchor(slot, icon, x, other)
    icon:ClearAllPoints()
    if (slot.mirrored and true or false) ~= other then
        icon:SetPoint("RIGHT", slot.cell, "LEFT", -x, 0)
    else
        icon:SetPoint("LEFT", slot.cell, "RIGHT", x, 0)
    end
end

local function SetRoom(slot, room)
    local old = slot.cooldownRoom or 0
    if room == old then return end
    slot.cooldownRoom = room
    if ns.ShiftAuras then ns.ShiftAuras(slot, room, old) end
end

-- Effects still on the enemy first (a potion's Free Action), then the
-- soonest back.
local function Order(a, b)
    if not a.active ~= not b.active then return a.active == true end
    return a.expiration < b.expiration
end
local sorted = {}
-- (L: tell the kinds apart) consumables green, engineering orange: a 1 px
-- edge, and while its effect lasts a soft inner glow too. Class cooldowns
-- keep the black edge.
local EDGES = { CONSUME = { 0.2, 0.85, 0.3 }, ENGI = { 1, 0.55, 0.1 } }
local left, right = {}, {}

-- list: cooldowns as ShowIcon takes them (name, icon, duration, expiration,
-- loop, frozen), plus active (its effect is on the enemy). A cooldown whose
-- effect still lasts is shown by its effect (cd.effect) until that ends.
local function Show(slot, list)
    wipe(sorted)
    local now = GetTime()
    for _, cd in pairs(list) do
        local effect = cd.effect
        sorted[#sorted + 1] = effect and effect.expiration > now and effect or cd
    end
    if #sorted == 0 and not slot.cooldowns then return end
    local parts = Parts(slot)
    table.sort(sorted, Order)
    -- (L) one list (WSG, AB, the world): consumables and engineering on the
    -- bar's other side, class cooldowns with the debuffs. Two lists (AV):
    -- all of them in the strip on the outer side.
    local split = not (slot.mirrored or slot.rightList)
    wipe(left)
    wipe(right)
    for _, cd in ipairs(sorted) do
        local side = (split and cd.kind ~= "MAJOR" and cd.kind ~= nil) and left or right
        if #side < MAX_COOLDOWNS then side[#side + 1] = cd end
    end
    local size, icons, used = IconSize(), parts.icons, 0
    local function Place(cd, index, other)
        used = used + 1
        local icon = icons[used]
        if not icon then
            icon = NewIcon(parts.holder)
            icons[used] = icon
        end
        if icon.cooldownSize ~= size then
            StyleIcon(icon, size)
            icon.cooldownSize = size
        end
        Anchor(slot, icon, STRIP_START + (index - 1) * (size + 1), other)
        cd.edge = EDGES[cd.kind]
        ShowIcon(icon, cd) -- (no glow unless it's a dispel type)
        if cd.active and cd.edge then
            icon.glow:SetGlowColor(cd.edge[1], cd.edge[2], cd.edge[3], 0.9)
            icon.glow:Show()
        end
    end
    for i, cd in ipairs(right) do Place(cd, i, false) end
    for i, cd in ipairs(left) do Place(cd, i, true) end
    for i = used + 1, #icons do
        if icons[i]:IsShown() then HideIcon(icons[i]) end
    end
    if ns.PlaceSideStrip then ns.PlaceSideStrip(slot, #left > 0 and STRIP_START + #left * (size + 1) - 1 or 0) end
    local count = #right
    SetRoom(slot, count > 0 and STRIP_START + count * (size + 1) - 1 or 0)
end

-- Who a frame shows: a stand-in's name, or its nameplate unit's when
-- that's a player.
local function PlayerOf(slot)
    if slot.rosterName then return slot.rosterName end
    local unit = slot.unit
    if unit and UnitIsPlayer(unit) then return UnitName(unit) end
end

local none = {}
local function UpdateCooldowns(slot)
    if slot.sampleCooldowns then Show(slot, slot.sampleCooldowns) return end
    local name = PlayerOf(slot)
    local list = name and active[name]
    if list then Prune(list, GetTime()) end
    Show(slot, list or none)
end

-- Every frame that shows this player: their stand-in and their nameplate's.
local function Refresh(name)
    local row = ns.RosterRows and ns.RosterRows[name]
    if row and row.rosterName == name then UpdateCooldowns(row) end
    if ns.ForEachListed then
        ns.ForEachListed(function(slot)
            if slot.unit and not slot.rosterName and UnitName(slot.unit) == name then UpdateCooldowns(slot) end
        end)
    end
end

---------------------------------------------------------------------------
-- The combat log
---------------------------------------------------------------------------

local function Used(player, spell, now)
    local list = active[player]
    if not list then
        list = {}
        active[player] = list
    end
    local finishes = RESETS[spell.id]
    if finishes then
        for key, cd in pairs(list) do
            if cd.group == finishes then list[key] = nil end
        end
    end
    local cd = { name = spell.name, icon = spell.icon, duration = spell.seconds,
        expiration = now + spell.seconds, group = spell.group, kind = spell.kind }
    list[spell.key] = cd
    local function Later() Refresh(player) end
    if spell.buff then -- (its effect on them first, glowing; then this cooldown)
        cd.effect = { name = spell.name, icon = spell.icon, duration = spell.buff,
            expiration = now + spell.buff, active = true, kind = spell.kind }
        C_Timer.After(spell.buff + 0.05, Later)
    end
    if spell.own then -- (the item's own, longer cooldown: a second icon)
        list[spell.name] = { name = spell.name, icon = spell.icon, duration = spell.own,
            expiration = now + spell.own, kind = spell.kind }
        C_Timer.After(spell.own + 0.05, Later)
    end
    Refresh(player)
    C_Timer.After(spell.seconds + 0.05, Later) -- (then it's gone)
end

local events = CreateFrame("Frame")
events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        wipe(active) -- (a new place, new enemies)
        return
    end
    local _, subevent, _, _, srcName, srcFlags, _, _, _, _, _, spellId, spellName = CombatLogGetCurrentEventInfo()
    if subevent ~= "SPELL_CAST_SUCCESS" or not srcName then return end
    if band(srcFlags, PLAYER) == 0 or band(srcFlags, HOSTILE) == 0 then return end
    local spell = byName[spellName]
    if not spell then
        local name = spellId and spellId ~= 0 and (SPELLS[spellId] or ITEMS[spellId]) and GetSpellInfo(spellId)
        spell = name and byName[name]
        if not spell then return end
    end
    Used(srcName:match("^[^-]+"), spell, GetTime()) -- (without a realm)
end)

---------------------------------------------------------------------------
-- Config mode's samples (Test.lua)
---------------------------------------------------------------------------

-- Per class: spell ID, seconds left at the start. Every third sample also
-- has its PvP trinket on cooldown.
local SAMPLES = {
    WARRIOR = { { 20252, 22 }, { 5246, 140 }, { 18499, 9 } },
    MAGE = { { 2139, 18 }, { 1953, 6 }, { 11958, 240 } },
    PRIEST = { { 8122, 21 }, { 15487, 33 } },
    ROGUE = { { 1766, 7 }, { 1856, 190 }, { 2094, 260 } },
    DRUID = { { 5211, 41 }, { 22812, 25 } },
    HUNTER = { { 19503, 12 }, { 19263, 170 } },
    WARLOCK = { { 6789, 95 }, { 5484, 28 } },
    PALADIN = { { 853, 38 }, { 642, 210 } },
    SHAMAN = { { 8042, 4 }, { 8177, 11 } },
}
local TRINKET = { 23276, 280 }
-- The other samples: a Free Action Potion still on them (green glow, its
-- 30 s effect counting down), or a Thorium Grenade's explosives cooldown.
local POTION = { 6615, 18, 30, true }
local GRENADE = { 19769, 41, 60 }

-- still: the times stand (/efkc still); otherwise they run down and start
-- over. class nil: none.
local function ShowSampleCooldowns(sample, class, index, still)
    local specs = class and SAMPLES[class]
    local list = {}
    if specs then
        local now = GetTime()
        local function Add(spec) -- { spell ID, seconds left, seconds (from SPELLS if nil), active }
            local name, _, icon = GetSpellInfo(spec[1])
            local seconds = spec[3] or SPELLS[spec[1]][1]
            local known = name and byName[name]
            list[#list + 1] = { name = name, icon = icon, duration = seconds, expiration = now + spec[2],
                loop = not still or nil, frozen = still and spec[2] or nil, active = spec[4],
                kind = known and known.kind or "MAJOR" }
        end
        for _, spec in ipairs(specs) do Add(spec) end
        local third = index % 3
        Add(third == 0 and TRINKET or third == 1 and POTION or GRENADE)
    end
    sample.sampleCooldowns = list
    Show(sample, list)
end

ns.UpdateCooldowns, ns.CooldownRoom, ns.ShowSampleCooldowns = UpdateCooldowns, Room, ShowSampleCooldowns
ns.PlaceCooldowns = UpdateCooldowns -- (List.lua: a row moved to the other side, or into one or two lists)
