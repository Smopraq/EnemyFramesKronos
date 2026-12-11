-- Battlegrounds: every enemy player on the scoreboard gets a fixed row for
-- the match. While their nameplate is up the row is their live bar; while
-- it isn't, a dimmed stand-in with their name in class color.
--
-- Lean on purpose: nothing runs per frame. Outside a battleground no events
-- are registered. Inside, the scoreboard is asked for every 5 seconds and
-- read at most once a second, and rows only change when a name joins or
-- leaves. A name counts once the scoreboard showed it on two reads in a row
-- (the game has looked it up by then, so the proxy sends its real class).
-- An enemy: on the scoreboard, not you, not in your raid.

local _, ns = ...

local NewCell, ApplyStyle, PlaceName, Park, Refresh = ns.NewCell, ns.ApplyStyle, ns.PlaceName, ns.Park, ns.Refresh
if not (NewCell and ApplyStyle and Refresh) then return end -- (a file before this one didn't load)

local REQUEST_EVERY, READ_GAP = 5, 1

local inBG = false
local enemies = {} -- names, in the order they joined
local isEnemy = {} -- isEnemy[name] = class token, or false when unknown
local seenOnce = {} -- names on the last read, not yet confirmed
local friends, friendCount = {}, 0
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
    local class = isEnemy[name]
    local color = class and RAID_CLASS_COLORS[class]
    row.rosterName = name
    row.nameColor = color and { color.r, color.g, color.b } or nil
    row.dimmed = nil -- (Targeting.lua's Dim sets the name color again)
    row.name:SetText(name)
    row.name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
    row.info:SetText(class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or "")
    row.hp:SetText("")
    row.health:SetMinMaxValues(0, 1)
    row.health:SetValue(1)
    row.health:SetStatusBarColor(0.35, 0.35, 0.38)
    row.health:SetAlpha(ns.FADED or 0.4)
    row.cell:SetAlpha(0.6) -- not visible now
    row.top:SetAlpha(0.75) -- (the text ignores the cell's alpha)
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

-- The listed bars in roster order: an enemy's live bar where it has one,
-- else its stand-in; listed bars that aren't on the roster go after them.
local function RosterList(listed)
    if not RosterActive() or not ns.Active() then return listed end
    local live = {}
    for _, slot in ipairs(listed) do
        local name = Plain(UnitName(slot.unit))
        if name and isEnemy[name] ~= nil then live[name] = slot end
    end
    local out = {}
    for _, name in ipairs(enemies) do
        local slot = live[name]
        if slot then
            if rows[name] then Park(rows[name].cell) end
        else
            slot = Row(name)
        end
        out[#out + 1] = slot
    end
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

local function ReadFriends()
    wipe(friends)
    friendCount = GetNumGroupMembers()
    for i = 1, friendCount do
        local name = Plain(GetRaidRosterInfo(i))
        if name then friends[name] = true end
    end
end

local function Read()
    readPending, lastRead = false, GetTime()
    if not inBG or friendCount == 0 then return end -- (no raid yet: friend and foe can't be told apart)
    local me, unknown = UnitName("player"), UNKNOWNOBJECT
    local now, order = {}, {}
    for i = 1, GetNumBattlefieldScores() do
        local name, _, _, _, _, _, _, _, _, class = GetBattlefieldScore(i)
        name = Plain(name)
        if name and name ~= "" and name ~= unknown and name ~= me and not friends[name] then
            now[name] = class and RAID_CLASS_COLORS[class] and class or false
            order[#order + 1] = name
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
    if ticker then ticker:Cancel() ticker = nil end
    local had = #enemies > 0
    for _, name in ipairs(enemies) do Release(name) end
    wipe(enemies) wipe(isEnemy) wipe(seenOnce) wipe(friends)
    friendCount = 0
    if had then Refresh() end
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
    ReadFriends()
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
    else
        CheckZone()
    end
end)

ns.InRoster, ns.RosterActive, ns.RosterList, ns.ParkRoster, ns.StyleRoster =
    InRoster, RosterActive, RosterList, ParkRoster, StyleRoster
ns.RosterRows = rows -- (GroupTarget.lua reads it)
