-- Battlegrounds: every enemy player on the scoreboard gets a fixed row for
-- the match. While their nameplate is up the row is their live bar; while
-- it isn't, a dimmed stand-in with their name in class color.
--
-- Lean on purpose: nothing runs per frame. Outside a battleground no events
-- are registered. Inside, the scoreboard is asked for every 5 seconds and
-- read at most once a second, and rows only change when a name joins or
-- leaves. A name counts once the scoreboard showed it on two reads in a row
-- (the game has looked it up by then, so the proxy sends its real class).
-- An enemy: on the scoreboard with the other faction, not in your group,
-- and never seen as friendly (target or mouseover).
--
-- The faction field comes from the proxy (jimsproxy BattleGroundHandler):
-- 1.12 sends GUIDs only, the proxy adds race/class/faction from its player
-- cache. A player it hasn't cached yet comes through as a Horde Human
-- Warrior, which can't exist: such a line is skipped until it's real.

local _, ns = ...

local NewCell, ApplyStyle, PlaceName, Park, Refresh = ns.NewCell, ns.ApplyStyle, ns.PlaceName, ns.Park, ns.Refresh
if not (NewCell and ApplyStyle and Refresh) then return end -- (a file before this one didn't load)

local REQUEST_EVERY, READ_GAP = 5, 1

local inBG = false
local enemies = {} -- names, in the order they joined
local isEnemy = {} -- isEnemy[name] = class token, or false when unknown
local seenOnce = {} -- names on the last read, not yet confirmed
local friends, friendCount = {}, 0
local friendly = {} -- friendly[name]: seen as friendly on a unit; never an enemy
local HUMAN = C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(1)
HUMAN = HUMAN and HUMAN.raceName or "Human"
local rows, spare = {}, {} -- rows[name]: its stand-in; spare: unused ones
local ticker, readPending, lastRead = nil, false, -READ_GAP

local function Plain(name)
    return name and name:match("^[^-]+") -- (without a realm)
end

---------------------------------------------------------------------------
-- Stand-in rows
---------------------------------------------------------------------------

local function Release(name)
    local row = rows[name]
    if not row then return end
    rows[name] = nil
    Park(row.cell)
    row.rosterName = nil
    spare[#spare + 1] = row
end

-- A stand-in's look (a player not visible now): full-strength class bar,
-- no glow or health number. Config mode's battleground samples use it too (Test.lua).
local function StyleStandIn(row, name, class)
    local color = class and RAID_CLASS_COLORS[class]
    local nameColor = ns.db.bgClassColor ~= "BAR" and color -- (Class color on: Name or Both)
    row.rosterName = name
    row.nameColor = nameColor and { nameColor.r, nameColor.g, nameColor.b } or nil
    row.dimmed = nil -- (Targeting.lua's Dim sets the name color again)
    row.name:SetText(name)
    row.name:SetTextColor(nameColor and nameColor.r or 1, nameColor and nameColor.g or 1, nameColor and nameColor.b or 1)
    row.info:SetText("") -- (no class name: the class color says it)
    row.hp:SetText("")
    row.health:SetMinMaxValues(0, 1)
    row.health:SetValue(1)
    -- The bar in the class color (with Bar color Class colors), full
    -- strength like a live bar (L, 2026-12-12: no fade); out of sight shows
    -- only in what's missing: the glow and the health number.
    local onBar = color and ns.db.barColor == "CLASS"
    row.standColor = { onBar and color.r or 0.35, onBar and color.g or 0.35, onBar and color.b or 0.38 }
    row.classColor = color and { color.r, color.g, color.b } or nil -- (GroupTarget.lua's health)
    row.health:SetStatusBarColor(unpack(row.standColor))
    row.health:SetAlpha(1)
    -- No red marks: nothing is known about a player out of sight. Hidden,
    -- not just clear (L still saw a red border on every stand-in), so no
    -- later alpha change can bring them back: the aggro mark, the threat
    -- warning and the low health glow. (ShowStandInMarks shows them again.)
    row.aggro:Hide()
    if row.warning then row.warning.aggro:Hide() end
    row.lowHealth:Hide()
    row.cell:SetAlpha(1)
    row.top:SetAlpha(1)
    if ns.UpdateCooldowns then ns.UpdateCooldowns(row) end -- (cooldowns are known out of sight too)
end

-- A config mode sample that is a live bar again (Test.lua).
local function ShowStandInMarks(row)
    row.aggro:Show()
    if row.warning then row.warning.aggro:SetShown(ns.db.threatWarning) end
    row.lowHealth:Show()
end

local function Row(name)
    local row = rows[name]
    if row then return row end
    row = table.remove(spare)
    if not row then
        row = NewCell()
        row.cell:EnableMouse(false)
        ApplyStyle(row)
        PlaceName(row)
    end
    StyleStandIn(row, name, isEnemy[name])
    rows[name] = row
    return row
end

-- From Kronos.lua's UpdateSize: the settings changed.
local function StyleRoster()
    for _, row in pairs(rows) do ApplyStyle(row) PlaceName(row) end
    for _, row in ipairs(spare) do ApplyStyle(row) PlaceName(row) end
end

---------------------------------------------------------------------------
-- For the list (List.lua, Targeting.lua)
---------------------------------------------------------------------------

local function InRoster(unit)
    return inBG and UnitIsPlayer(unit) and isEnemy[Plain(UnitName(unit))] ~= nil
end

local function RosterActive()
    return inBG and #enemies > 0
end

-- Battleground frames' order (Sort by): class, name, health (stand-ins,
-- not visible, after the visible ones) or the order they joined. entries:
-- { slot, name, class, health, joined }; config mode's samples use it too.
local function SortRoster(entries)
    local by = ns.db.bgSort
    if by == "JOIN" then return entries end
    table.sort(entries, function(a, b)
        if by == "CLASS" and a.class ~= b.class then return (a.class or "~") < (b.class or "~") end
        if by == "HEALTH" and a.health ~= b.health then return a.health < b.health end
        if by ~= "JOIN" and a.name ~= b.name then return a.name < b.name end
        return a.joined < b.joined
    end)
    return entries
end

-- A live player's name in class color (Class color on: Name or Both).
local function ColorName(slot, class)
    local color = class and ns.db.bgClassColor ~= "BAR" and RAID_CLASS_COLORS[class]
    slot.nameColor = color and { color.r, color.g, color.b } or nil
    slot.bgColored = color and true or nil
    slot.dimmed = nil
    slot.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
end

-- The listed bars in roster order: an enemy's live bar where it has one,
-- else its stand-in (Out-of-sight players: Hidden leaves those out); listed
-- bars that aren't on the roster go after them.
local function RosterList(listed)
    if not RosterActive() or not ns.Active() then return listed end
    local live = {}
    for _, slot in ipairs(listed) do
        local name = Plain(UnitName(slot.unit))
        if name and isEnemy[name] ~= nil then live[name] = slot end
    end
    local hide = ns.db.bgOutOfSight == "HIDE"
    local entries = {}
    for i, name in ipairs(enemies) do
        local slot, health = live[name], 2
        if slot then
            if rows[name] then Park(rows[name].cell) end
            ColorName(slot, isEnemy[name])
            local max = UnitHealthMax(slot.unit)
            health = max and max > 0 and UnitHealth(slot.unit) / max or 1
        elseif hide then
            if rows[name] then Park(rows[name].cell) end
        else
            slot = Row(name)
        end
        if slot then
            entries[#entries + 1] = { slot = slot, name = name, class = isEnemy[name] or nil, health = health, joined = i }
        end
    end
    local out = {}
    for _, entry in ipairs(SortRoster(entries)) do out[#out + 1] = entry.slot end
    for _, slot in ipairs(listed) do
        local name = Plain(UnitName(slot.unit))
        if not (name and live[name] == slot) then out[#out + 1] = slot end
    end
    return out
end

local function ParkRoster()
    for _, row in pairs(rows) do Park(row.cell) end
end

---------------------------------------------------------------------------
-- The scoreboard
---------------------------------------------------------------------------

-- Teammates by unit token (raid1..raid40, party1..party4): the same group
-- the raid frames show, whichever list the game keeps it in.
local function ReadFriends()
    wipe(friends)
    friendCount = 0
    for i = 1, 40 do
        local name = Plain(UnitName("raid" .. i))
        if name then friends[name] = true friendCount = friendCount + 1 end
    end
    for i = 1, 4 do
        local name = Plain(UnitName("party" .. i))
        if name then friends[name] = true friendCount = friendCount + 1 end
    end
end

local function Read()
    readPending, lastRead = false, GetTime()
    if not inBG then return end
    local me, unknown = UnitName("player"), UNKNOWNOBJECT
    local count = GetNumBattlefieldScores()
    -- My faction as the scoreboard writes it (0 Horde, 1 Alliance): from my
    -- own line, else from the game.
    local mine
    for i = 1, count do
        local name, _, _, _, _, faction = GetBattlefieldScore(i)
        if Plain(name) == me then mine = faction break end
    end
    if mine ~= 0 and mine ~= 1 then
        local group = UnitFactionGroup("player")
        mine = group == "Horde" and 0 or group == "Alliance" and 1 or nil
    end
    if not mine then return end
    local now, order = {}, {}
    for i = 1, count do
        local name, _, _, _, _, faction, _, race, _, class = GetBattlefieldScore(i)
        name = Plain(name)
        if name and name ~= "" and name ~= unknown and name ~= me and not friends[name] and not friendly[name] then
            local uncached = faction == 0 and race == HUMAN and class == "WARRIOR"
            if uncached then
                if isEnemy[name] ~= nil then now[name] = isEnemy[name] end -- (keep a known enemy)
            elseif (faction == 0 or faction == 1) and faction ~= mine then
                now[name] = class and RAID_CLASS_COLORS[class] and class or false
                order[#order + 1] = name
            end
        end
    end
    local changed = false
    for i = #enemies, 1, -1 do
        local name = enemies[i]
        if now[name] == nil then
            table.remove(enemies, i)
            isEnemy[name] = nil
            Release(name)
            changed = true
        end
    end
    local waiting = {}
    for _, name in ipairs(order) do
        if isEnemy[name] == nil then
            if seenOnce[name] then
                enemies[#enemies + 1] = name
                isEnemy[name] = now[name]
                changed = true
            else
                waiting[name] = true
            end
        end
    end
    seenOnce = waiting
    if changed then Refresh() end
end

-- The scoreboard updates often (every frame while Blizzard's window is
-- open): only one read per READ_GAP, from one timer.
local function OnScore()
    if readPending then return end
    readPending = true
    C_Timer.After(math.max(0, lastRead + READ_GAP - GetTime()), Read)
end

local function Request()
    if WorldStateScoreFrame and WorldStateScoreFrame:IsShown() then return end -- (it asks itself)
    if SetBattlefieldScoreFaction then SetBattlefieldScoreFaction(nil) end
    RequestBattlefieldScoreData()
end

local function Drop(name)
    for i = #enemies, 1, -1 do
        if enemies[i] == name then
            table.remove(enemies, i)
            isEnemy[name] = nil
            Release(name)
            return true
        end
    end
end

-- Target or mouseover on a player who can't be attacked: never an enemy.
local function CheckUnit(unit)
    if not UnitIsPlayer(unit) or UnitCanAttack("player", unit) then return end
    local name = Plain(UnitName(unit))
    if not name or friendly[name] then return end
    friendly[name] = true
    seenOnce[name] = nil
    if Drop(name) then Refresh() end
end

-- A raid change: someone counted as an enemy may turn out to be a friend.
local function OnRoster()
    ReadFriends()
    local changed = false
    for i = #enemies, 1, -1 do
        local name = enemies[i]
        if friends[name] then
            table.remove(enemies, i)
            isEnemy[name] = nil
            Release(name)
            changed = true
        end
    end
    if changed then Refresh() end
end

local events = CreateFrame("Frame")

local function Leave()
    inBG = false
    events:UnregisterEvent("UPDATE_BATTLEFIELD_SCORE")
    events:UnregisterEvent("GROUP_ROSTER_UPDATE")
    events:UnregisterEvent("PLAYER_TARGET_CHANGED")
    events:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
    if ticker then ticker:Cancel() ticker = nil end
    local had = #enemies > 0
    for _, name in ipairs(enemies) do Release(name) end
    if ns.ForEachListed then -- (live bars colored by class: white again)
        ns.ForEachListed(function(slot)
            if slot.bgColored then
                slot.nameColor, slot.bgColored, slot.dimmed = nil, nil, nil
                slot.name:SetTextColor(1, 1, 1)
            end
        end)
    end
    wipe(enemies) wipe(isEnemy) wipe(seenOnce) wipe(friends) wipe(friendly)
    friendCount = 0
    if had then Refresh() end
    if ns.UseProfile and not ns.configuring then ns.UseProfile(false) end -- (the world's frames again)
end

local function CheckZone()
    local _, instanceType = IsInInstance()
    if instanceType ~= "pvp" then
        if inBG then Leave() end
        return
    end
    if inBG then return end
    inBG = true
    events:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    ReadFriends()
    if ns.UseProfile and not ns.configuring then
        ns.UseProfile(true) -- (the battleground's frames)
        if ns.UseBGScale then ns.UseBGScale(ns.BGKind()) end -- (and this battleground's size)
    end
    ticker = C_Timer.NewTicker(REQUEST_EVERY, Request)
    Request()
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", function(_, event)
    if event == "UPDATE_BATTLEFIELD_SCORE" then
        OnScore()
    elseif event == "GROUP_ROSTER_UPDATE" then
        OnRoster()
    elseif event == "PLAYER_TARGET_CHANGED" then
        CheckUnit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        CheckUnit("mouseover")
    else
        CheckZone()
    end
end)

ns.InRoster, ns.RosterActive, ns.RosterList, ns.ParkRoster, ns.StyleRoster =
    InRoster, RosterActive, RosterList, ParkRoster, StyleRoster
ns.RosterRows = rows
ns.InBG = function() return inBG end
ns.StyleStandIn, ns.SortRoster, ns.ShowStandInMarks = StyleStandIn, SortRoster, ShowStandInMarks -- (GroupTarget.lua reads it)
