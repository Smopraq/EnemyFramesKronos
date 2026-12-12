-- Battlegrounds: an enemy whose nameplate isn't up can still be targeted by
-- a raid member. Then "raidNtarget" has their health, so their stand-in row
-- (Roster.lua) shows it instead of a gray bar.
--
-- Lean on purpose: nothing per frame. Outside a battleground no timer runs.
-- Inside, one 1 s ticker looks at each raid member's target (health events
-- don't fire for "raidNtarget" units, so a slow look is the only way).

local _, ns = ...

local rows = ns.RosterRows
if not rows then return end -- (Roster.lua didn't load)

local EVERY = 1

local ticker
local lit = {} -- lit[row] = true: shows health from a raid target now

local function Plain(name)
    return name and name:match("^[^-]+")
end

-- Back to the stand-in look (the values Roster.lua's StyleStandIn sets).
local function Unlight(row)
    lit[row] = nil
    row.hp:SetText("")
    row.health:SetMinMaxValues(0, 1)
    row.health:SetValue(1)
    row.health:SetStatusBarColor(unpack(row.standColor or { 0.35, 0.35, 0.38 }))
    row.health:SetAlpha(1)
end

local function Light(row, unit)
    local hp, max = UnitHealth(unit), UnitHealthMax(unit)
    if not max or max <= 0 then return false end
    local c = row.classColor or row.nameColor
    row.health:SetMinMaxValues(0, max)
    row.health:SetValue(hp)
    if c then row.health:SetStatusBarColor(c[1], c[2], c[3]) else row.health:SetStatusBarColor(0.2, 0.8, 0.2) end
    row.health:SetAlpha(1)
    row.hp:SetText(math.floor(hp / max * 100 + 0.5) .. "%")
    lit[row] = true
    return true
end

local seen = {}

local function Look()
    if not next(rows) then return end
    wipe(seen)
    local n = GetNumGroupMembers()
    local prefix = IsInRaid() and "raid" or "party"
    for i = 1, n do
        local unit = prefix .. i .. "target"
        if UnitExists(unit) and UnitIsPlayer(unit) then
            local row = rows[Plain(UnitName(unit))]
            if row and not seen[row] and row.cell:IsShown() and Light(row, unit) then
                seen[row] = true
            end
        end
    end
    for row in pairs(lit) do
        if not seen[row] then Unlight(row) end
    end
end

local function Stop()
    if ticker then ticker:Cancel() ticker = nil end
    for row in pairs(lit) do Unlight(row) end
end

local function CheckZone()
    local _, instanceType = IsInInstance()
    if instanceType == "pvp" then
        if not ticker then ticker = C_Timer.NewTicker(EVERY, Look) end
    else
        Stop()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", CheckZone)
