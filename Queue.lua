-- PvP queue info: how many players of each faction wait in each
-- battleground's queue. The server answers its .qi command with two system
-- lines per battleground (L's test, 2026-12-11):
--   Queue info for wsg:
--   Players in queue: Alliance: 0, Horde: 7
-- The commands go out as whispers to yourself: a "SAY" line sent from a
-- timer is blocked on 1.14.2, a whisper is not. Their reply lines are hidden
-- from the chat for a few seconds after each ask (a .qi you type yourself in
-- that moment hides too).
-- Lean: it asks only while a display wants it (the Battleground settings
-- tab, the config bar's Battleground state) or you're queued; never in a
-- battleground, a fight or while AFK (a sent line ends AFK); at most once every 30 s. Timers, no per-frame work.

local _, ns = ...

local BGS = { "wsg", "ab", "av" }
local SHORT = { wsg = "WSG", ab = "AB", av = "AV" }
local NAMES = { wsg = "Warsong Gulch", ab = "Arathi Basin", av = "Alterac Valley" }
local REFRESH, HIDE_FOR, ASK_GAP = 30, 3, 1
local HEAD = "^Queue info for (%a+):"
local COUNT = "^Players in queue: Alliance: (%d+), Horde: (%d+)"
local ALLIANCE, HORDE, MUTED = "ff4d9eff", "ffff4f40", "ff85858f"

local counts = {} -- counts.wsg = { alliance, horde }
local watchers = {} -- watchers[owner] = function called after new numbers
local queued = false -- in a battleground queue now
local hideUntil, lastAsk, current, waiting = 0, -REFRESH, nil, false

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

local function Wanted()
    return (queued or next(watchers) ~= nil) and not InBattleground() and not InCombatLockdown()
        and not UnitIsAFK("player") -- (any line you send ends AFK)
end

local function Ask()
    lastAsk = GetTime()
    hideUntil = lastAsk + (#BGS - 1) * ASK_GAP + HIDE_FOR
    local me = UnitName("player")
    for i, key in ipairs(BGS) do
        C_Timer.After((i - 1) * ASK_GAP, function()
            if not UnitIsAFK("player") then SendChatMessage(".qi " .. key, "WHISPER", nil, me) end
        end)
    end
end

-- One timer at most: asks when the last ask is 30 s old, then waits again
-- while something still wants the numbers.
local function Tick()
    waiting = false
    if not Wanted() then return end
    local wait = lastAsk + REFRESH - GetTime()
    if wait <= 0 then
        Ask()
        wait = REFRESH
    end
    waiting = true
    C_Timer.After(wait, Tick)
end
local function Wake()
    if not waiting then Tick() end
end

-- "A 0 · H 7" in the faction colors; "..." before the first answer.
local function Counts(key)
    local c = counts[key]
    if not c then return "|c" .. MUTED .. "...|r" end
    return ("|c%sA %d|r |c%s·|r |c%sH %d|r"):format(ALLIANCE, c[1], MUTED, HORDE, c[2])
end

-- The one-line form: "WSG A 0 · H 7    AB ...    AV ...".
local function QueueLine()
    local parts = {}
    for i, key in ipairs(BGS) do
        parts[i] = ("|c%s%s|r  %s"):format(MUTED, SHORT[key], Counts(key))
    end
    return table.concat(parts, "     ")
end

---------------------------------------------------------------------------
-- The line by the enemy list while you're queued
---------------------------------------------------------------------------

local line = ns.holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
line:SetShadowOffset(1, -1)
line:SetShadowColor(0, 0, 0, 1)
line:Hide()

local function ShowLine()
    local show = queued and not InBattleground()
    if show then
        line:ClearAllPoints()
        if ns.db and ns.db.rowGrowth == "UP" then -- (the bars go up: under the title)
            line:SetPoint("TOPLEFT", ns.holder, "BOTTOMLEFT", 2, -3)
        else
            line:SetPoint("BOTTOMLEFT", ns.holder, "TOPLEFT", 2, 3)
        end
        line:SetText(QueueLine())
    end
    line:SetShown(show)
end

local function Notify()
    for _, changed in pairs(watchers) do changed() end
    ShowLine()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function Queued()
    for i = 1, MAX_BATTLEFIELD_QUEUES or 3 do
        if GetBattlefieldStatus(i) == "queued" then return true end
    end
    return false
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "CHAT_MSG_SYSTEM", "UPDATE_BATTLEFIELD_STATUS", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_FLAGS_CHANGED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, msg)
    if event == "CHAT_MSG_SYSTEM" then
        if GetTime() > hideUntil then return end
        local key = msg:match(HEAD)
        if key then
            current = key:lower()
            return
        end
        local alliance, horde = msg:match(COUNT)
        if alliance and current then
            counts[current] = { tonumber(alliance), tonumber(horde) }
            current = nil
            Notify()
        end
        return
    end
    if event == "PLAYER_FLAGS_CHANGED" then
        if msg ~= "player" then return end -- (AFK ended: ask again)
    elseif event ~= "PLAYER_REGEN_ENABLED" then
        queued = Queued()
        ShowLine()
    end
    Wake()
end)

-- Hides the reply lines of our own asks (each chat frame showing system
-- messages calls this once per line).
ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
    if GetTime() <= hideUntil and (msg:find(HEAD) or msg:find(COUNT)) then return true end
end)

---------------------------------------------------------------------------
-- For the displays (Settings.lua)
---------------------------------------------------------------------------

-- A display shown (changed: called with each new answer) or hidden (nil).
function ns.QueueWatch(owner, changed)
    watchers[owner] = changed
    if changed then Wake() end
end

ns.QUEUE_BGS, ns.QUEUE_NAMES, ns.QueueCounts, ns.QueueLine = BGS, NAMES, Counts, QueueLine
