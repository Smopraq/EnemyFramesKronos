local _, ns = ...

-- Enemy cooldowns (L): timer icons beside an enemy player's bar for the
-- important spells, consumables and gear they used; while an effect of one
-- lasts, it shows on the active side (Auras.lua Layout places them).
-- Event driven: one combat log listener, one timer per cooldown or effect
-- for its end; the icons' numbers run on Auras.lua's shared ticker.
--
-- How it knows: the 1.12.1 server sends every cast that isn't triggered
-- by another spell to everyone near the caster (vmangos Spell.cpp,
-- IsNeedSendToClient and SendSpellGo: SendObjectMessageToSet); jimsproxy
-- passes SMSG_SPELL_GO on (SpellHandler.cs HandleSpellGo); the client turns
-- it into SPELL_CAST_SUCCESS. This client gives 0 as the spell ID for
-- players (LibClassicCasterino reads the name for that), so spells are
-- matched by name, in your client's language (GetSpellInfo of the IDs).

if not ns.LayoutIcons then return end -- (Auras.lua, which places the icons, didn't load)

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
local TRINKETS = { [5579] = true, [23273] = true, [23274] = true, [23276] = true, [23277] = true } -- (AV keeps their cooldowns: L)

-- (L: active skills emphasized) how long a skill's effect stays on, in
-- seconds: the 1.12.1 Spell.dbc duration of its highest rank (Divine Shield
-- rank 2, Blessing of Protection rank 3, Divine Protection rank 2; the
-- Berserking racial's buff is spell 26635). While it lasts, the icon is on
-- the active side; then it shows its cooldown. Cast on another enemy
-- player (Blessing of Protection, Power Infusion, ...), the effect shows on
-- that player's frame and the cooldown on the caster's.
-- (L: offensive effects drawn bigger) the damage skills of EFFECTS and the
-- damage trinkets of GEAR, by spell ID.
local OFFENSIVE = {
    [1719] = true, [12328] = true, [13750] = true, [13877] = true, [12042] = true, -- Recklessness, Death Wish, Adrenaline Rush, Blade Flurry, Arcane Power
    [10060] = true, [19574] = true, [3045] = true, [20554] = true, [20572] = true, -- Power Infusion, Bestial Wrath, Rapid Fire, Berserking, Blood Fury
    [25891] = true, [28866] = true, [24352] = true, [26480] = true, [24658] = true, -- Earthstrike, Kiss of the Spider, Devilsaur Fury, Badge of the Swarmguard, Unstable Power
    [24661] = true, [23271] = true, [28200] = true, [23723] = true, [15646] = true, -- Restless Strength, Ephemeral Power, Ascendance, Mind Quickening, Burst of Knowledge
    [23721] = true, [24389] = true, -- Arcane Infused, Chaos Fire
}

local EFFECTS = {
    [1719] = 15, -- Recklessness
    [871] = 10, -- Shield Wall
    [20230] = 15, -- Retaliation
    [12328] = 30, -- Death Wish
    [18499] = 10, -- Berserker Rage
    [5277] = 15, -- Evasion
    [2983] = 15, -- Sprint
    [13750] = 15, -- Adrenaline Rush
    [13877] = 15, -- Blade Flurry
    [11958] = 10, -- Ice Block
    [12042] = 15, -- Arcane Power
    [10060] = 15, -- Power Infusion
    [22812] = 15, -- Barkskin
    [29166] = 20, -- Innervate
    [1850] = 15, -- Dash
    [22842] = 10, -- Frenzied Regeneration
    [19263] = 10, -- Deterrence
    [19574] = 18, -- Bestial Wrath
    [3045] = 15, -- Rapid Fire
    [642] = 12, -- Divine Shield
    [1022] = 10, -- Blessing of Protection
    [1044] = 10, -- Blessing of Freedom
    [498] = 8, -- Divine Protection
    [7744] = 5, -- Will of the Forsaken
    [20594] = 8, -- Stoneform
    [20600] = 20, -- Perception
    [20554] = 10, -- Berserking
    [20572] = 25, -- Blood Fury
}

-- (L) on-use auras of trinkets and gear: spell ID = { cooldown, effect
-- seconds, engineering }. Cooldowns: the item's (jimsproxy CSV
-- ItemEffect1/2.csv, CoolDownMSec or CategoryCoolDownMSec, on-use effects);
-- effects: the 1.12.1 Spell.dbc duration. Same-name spells checked in
-- Spell.dbc: most names are the item's alone (Damage Absorb: the four
-- ranks of Defiler's Talisman / Talisman of Arathor; the other Jom Gabbar,
-- Unstable Power, Restless Strength, Brittle Armor, Mercurial Shield,
-- Persistent Shield and Ascendance spells are their triggered stacks). The
-- rocket boots' and dragonlings' names are also their crafting spells.
-- Left out for a shared name: Fearless, Cloak of Fire, Goblin Dragon Gun,
-- Slow Fall, Speed (the Swiftness Potion).
local GEAR = {
    [23506] = { 1800, 20 }, -- Aura of Protection (Arena Grand Master)
    [26480] = { 180, 30 }, -- Badge of the Swarmguard
    [23991] = { 180, 15 }, -- Damage Absorb (Defiler's Talisman, Talisman of Arathor)
    [24352] = { 120, 20 }, -- Devilsaur Fury (Devilsaur Eye)
    [24427] = { 360, 60 }, -- Diamond Flask
    [25891] = { 120, 20 }, -- Earthstrike
    [28773] = { 120, 20 }, -- Glyph of Deflection
    [28866] = { 120, 15 }, -- Kiss of the Spider
    [29602] = { 120, 20 }, -- Jom Gabbar
    [23723] = { 300, 20 }, -- Mind Quickening (Mind Quickening Gem)
    [24658] = { 120, 20 }, -- Unstable Power (Zandalarian Hero Charm)
    [24574] = { 120, 20 }, -- Brittle Armor (Zandalarian Hero Badge)
    [24661] = { 120, 20 }, -- Restless Strength (Zandalarian Hero Medallion)
    [23271] = { 90, 15 }, -- Ephemeral Power (Talisman of Ephemeral Power)
    [28200] = { 60, 20 }, -- Ascendance (Talisman of Ascendance)
    [15646] = { 900, 10 }, -- Burst of Knowledge
    [26400] = { 180, 20 }, -- Arcane Shroud (Fetish of the Sand Reaver)
    [26463] = { 180, 60 }, -- Mercurial Shield (Petrified Scarab)
    [26467] = { 180, 30 }, -- Persistent Shield (Scarab Brooch)
    [15604] = { 900, 10 }, -- Second Wind
    [28777] = { 120, 20 }, -- Slayer's Crest
    [21956] = { 1800, 10 }, -- Physical Protection (Mark of Resolution)
    [27675] = { 75, 15 }, -- Chromatic Infusion (Draconic Infused Emblem)
    [28862] = { 120, 20 }, -- The Eye of Diminution
    [23724] = { 300, 20 }, -- Metamorphosis Rune (Rune of Metamorphosis)
    [23734] = { 300, 20 }, -- Nature Aligned (Natural Alignment Crystal)
    [23733] = { 300, 20 }, -- Blinding Light (Scrolls of Blinding Light)
    [24499] = { 180, 20 }, -- Energized Shield (Wushoolay's Charm of Spirits)
    [24542] = { 180, 15 }, -- Nimble Healing Touch (Wushoolay's Charm of Nature)
    [24498] = { 180, 15 }, -- Brilliant Light (Gri'lek's Charm of Valor)
    [24389] = { 180, 60 }, -- Chaos Fire (Fire Ruby)
    [23721] = { 120, 10 }, -- Arcane Infused (Arcane Infused Gem)
    [23780] = { 300, 20 }, -- Aegis of Preservation
    [24998] = { 90, 15 }, -- Healing of the Ages (Hibernation Crystal)
    [24354] = { 120, 20 }, -- Prayer Beads Blessing (Blessed Prayer Beads)
    [9774] = { 1800, 5 }, -- Immune Root (Spider Belt, Ornate Mithril Boots)
    [9175] = { 3600, 15 }, -- Running Speed (Swift Boots)
    [5024] = { 300, 10 }, -- Flee (Skull of Impending Doom)
    [128] = { 180, 60 }, -- Spellstone
    [17729] = { 180, 60 }, -- Greater Spellstone
    [17730] = { 180, 60 }, -- Major Spellstone
    -- Engineering
    [4079] = { 3600, 10, true }, -- Cloaking (Gnomish Cloaking Device)
    [23131] = { 300, 5, true }, -- Frost Reflector (Gyrofreeze Ice Reflector)
    [23097] = { 300, 5, true }, -- Fire Reflector (Hyper-Radiant Flame Reflector)
    [23132] = { 300, 5, true }, -- Shadow Reflector (Ultra-Flash Shadow Reflector)
    [13141] = { 1800, 20, true }, -- Gnomish Rocket Boots
    [8892] = { 300, 20, true }, -- Goblin Rocket Boots
    [19804] = { 1200, 60, true }, -- Arcanite Dragonling
    [12749] = { 1200, 60, true }, -- Mithril Mechanical Dragonling
    [4073] = { 1200, 60, true }, -- Mechanical Dragonling
}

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
            key = type(spell[2]) == "number" and spell[2] or name, kind = ENGINEERING[id] and "ENGI" or "MAJOR",
            buff = EFFECTS[id], trinket = TRINKETS[id], offensive = OFFENSIVE[id] }
    end
end
for id, gear in pairs(GEAR) do
    local name, _, icon = GetSpellInfo(id)
    if name then
        byName[name] = { id = id, name = name, seconds = gear[1], icon = icon, key = name, buff = gear[2],
            kind = gear[3] and "ENGI" or "GEAR", offensive = OFFENSIVE[id] }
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
-- Icons (placed by Auras.lua's Layout, with the debuffs)
---------------------------------------------------------------------------

-- (L: tell the kinds apart) each kind its own shape and edge color
-- (Auras.lua LOOKS): consumables, engineering, gear by kind; a class
-- cooldown SKILL, its effect on them BUFF. An active effect also glows.
local LABELS = { CONSUME = "Consumable", ENGI = "Engineering", GEAR = "Gear", MAJOR = "Skill" } -- (the tooltip)

local function BySoonest(a, b) return (a.frozen or a.expiration) < (b.frozen or b.expiration) end

-- list: cooldowns as ShowIcon takes them (name, icon, duration, expiration,
-- loop, frozen, kind), plus active (an effect on the enemy). A cooldown
-- whose effect still lasts shows as that effect (cd.effect) until it ends.
local function Show(slot, list)
    local now = GetTime()
    local hot, waiting = slot.cdActive, slot.cdWait
    if not hot then
        if next(list) == nil then return end
        hot, waiting = {}, {}
        slot.cdActive, slot.cdWait = hot, waiting
    end
    local had = #hot + #waiting
    wipe(hot)
    wipe(waiting)
    for _, cd in pairs(list) do
        local effect = cd.effect
        local shown = effect and effect.expiration > now and effect or cd
        if shown.active then
            shown.look = shown.kind == "MAJOR" and "BUFF" or shown.kind
            shown.tip = LABELS[shown.kind]
            hot[#hot + 1] = shown
        else
            shown.look, shown.tip = shown.kind == "MAJOR" and "SKILL" or shown.kind, "Cooldown"
            waiting[#waiting + 1] = shown
        end
    end
    if had == 0 and #hot + #waiting == 0 then return end
    table.sort(waiting, BySoonest)
    if ns.LayoutIcons then ns.LayoutIcons(slot) end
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

local function ListOf(player)
    local list = active[player]
    if not list then
        list = {}
        active[player] = list
    end
    return list
end

-- target: the enemy player it was cast on, when that's another one (its
-- effect shows there).
local function Used(player, spell, now, target)
    local list = ListOf(player)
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
        local effect = { name = spell.name, icon = spell.icon, duration = spell.buff,
            expiration = now + spell.buff, active = true, kind = spell.kind, offensive = spell.offensive }
        if target then
            ListOf(target)["effect " .. spell.name] = effect -- (gone with its end: Prune)
            C_Timer.After(spell.buff + 0.05, function() Refresh(target) end)
            Refresh(target)
        else
            cd.effect = effect
            C_Timer.After(spell.buff + 0.05, Later)
        end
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
    local _, subevent, _, _, srcName, srcFlags, _, _, dstName, dstFlags, _, spellId, spellName = CombatLogGetCurrentEventInfo()
    if subevent ~= "SPELL_CAST_SUCCESS" or not srcName then return end
    if band(srcFlags, PLAYER) == 0 or band(srcFlags, HOSTILE) == 0 then return end
    local spell = byName[spellName]
    if not spell then
        local name = spellId and spellId ~= 0 and (SPELLS[spellId] or ITEMS[spellId]) and GetSpellInfo(spellId)
        spell = name and byName[name]
        if not spell then return end
    end
    local player, target = srcName:match("^[^-]+"), nil -- (without a realm)
    if spell.buff and dstName and dstFlags and band(dstFlags, PLAYER) ~= 0 and band(dstFlags, HOSTILE) ~= 0 then
        target = dstName:match("^[^-]+")
        if target == player then target = nil end
    end
    Used(player, spell, GetTime(), target)
end)

---------------------------------------------------------------------------
-- Config mode's samples (Test.lua)
---------------------------------------------------------------------------

-- Per class: spell ID, seconds left at the start. Every third sample also
-- has its PvP trinket on cooldown.
local SAMPLES = {
    WARRIOR = { { 20252, 22 }, { 5246, 140 }, { 25891, 14, 20, true } },
    MAGE = { { 2139, 18 }, { 1953, 6 }, { 11958, 7, 10, true } },
    PRIEST = { { 8122, 21 }, { 15487, 33 } },
    ROGUE = { { 1766, 7 }, { 1856, 190 }, { 5277, 9, 15, true } },
    DRUID = { { 5211, 41 }, { 22812, 25 } },
    HUNTER = { { 19503, 12 }, { 19263, 170 }, { 28866, 11, 15, true } },
    WARLOCK = { { 6789, 95 }, { 5484, 28 } },
    PALADIN = { { 853, 38 }, { 642, 8, 12, true } },
    SHAMAN = { { 8042, 4 }, { 8177, 11 } },
}
local TRINKET = { 23276, 280 }
-- The other samples: a Free Action Potion still on them (its 30 s effect
-- counting down), or (L: both looks in config mode) a Free Action Potion
-- after its effect (the 2 min potion cooldown) and a Thorium Grenade's
-- explosives cooldown.
local POTION = { 6615, 18, 30, true }
local POTION_WAIT = { 6615, 75, 120 }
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
            local seconds = spec[3] or (SPELLS[spec[1]] or GEAR[spec[1]])[1]
            local known = name and byName[name]
            list[#list + 1] = { name = name, icon = icon, duration = seconds, expiration = now + spec[2],
                loop = not still or nil, frozen = still and spec[2] or nil, active = spec[4],
                kind = known and known.kind or "MAJOR", trinket = known and known.trinket,
                offensive = known and known.offensive }
        end
        for _, spec in ipairs(specs) do Add(spec) end
        local third = index % 3
        Add(third == 0 and TRINKET or third == 1 and POTION or GRENADE)
        if third == 2 then Add(POTION_WAIT) end
    end
    sample.sampleCooldowns = list
    Show(sample, list)
end

ns.UpdateCooldowns, ns.ShowSampleCooldowns = UpdateCooldowns, ShowSampleCooldowns
ns.PlaceCooldowns = UpdateCooldowns -- (List.lua: a row moved to the other side, or into one or two lists)
