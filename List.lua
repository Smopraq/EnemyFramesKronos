-- Who's listed: which enemies get a frame, in what order, and where each
-- frame goes. Also the mouseover border, the low health pulse and casters.
--
-- Sections: Who's listed, Mouseover and pulse, Layout, Refresh, Casters.

local _, ns = ...

local Active, FrameSize, GridCorner, ICON_GAP = ns.Active, ns.FrameSize, ns.GridCorner, ns.ICON_GAP
local IconSize, MAX_DISPEL, NewFrame, TitleShown = ns.IconSize, ns.MAX_DISPEL, ns.NewFrame, ns.TitleShown
local SOUNDS, SOUND_GAP, TITLE, TOT, casterList = ns.SOUNDS, ns.SOUND_GAP, ns.TITLE, ns.TOT, ns.casterList
local grid, holder, title = ns.grid, ns.holder, ns.title
local CastRoom, HideCast, Park, Present, byIndex = ns.CastRoom, ns.HideCast, ns.Park, ns.Present, ns.byIndex
local Reveal = ns.Reveal
local casting, slots = ns.casting, ns.slots
local UpdateSlot = ns.UpdateSlot
if not NewFrame then return end -- (a file before this one didn't load)

-- 1.14.2 has no secret values (see Frames.lua).
local function issecretvalue() return false end

---------------------------------------------------------------------------
-- Who's listed
---------------------------------------------------------------------------

-- A secret answer can't be told, so it counts as no.
local function IsTarget(unit)
    local isTarget = UnitIsUnit(unit, "target")
    return not issecretvalue(isTarget) and isTarget
end

-- Hide minor enemies: the game's Minor enemies (Options > Nameplates),
-- classification "minus". Their nameplates keep Blizzard's click area
-- (Clicking.lua). A secret classification keeps the enemy.
local function LeftOut(unit)
    if not ns.db.hideMinor then return false end
    local classification = UnitClassification(unit)
    return not issecretvalue(classification) and classification == "minus"
end

-- In a fight (or not, with Show enemies not in combat), or your target. Not
-- if someone outside your group tagged it. None of these calls is secret.
local function IsFighting(unit)
    return Active() and UnitCanAttack("player", unit)
        and (ns.db.showIdle or UnitAffectingCombat(unit) or IsTarget(unit) or (ns.InRoster and ns.InRoster(unit)))
        and not UnitIsTapDenied(unit)
        and not LeftOut(unit)
        and not (ns.InBG and ns.InBG() and not UnitIsPlayer(unit)) -- (battlegrounds: players only)
end

local listed = {} -- the slots shown, in the order their enemies joined
local listedSet = {} -- listedSet[slot] while it's in listed
ns.testing = false -- the Test button's samples show instead
local samples = {}

---------------------------------------------------------------------------
-- Mouseover and pulse
---------------------------------------------------------------------------

-- The enemy under the mouse gets the white border, as Blizzard's nameplates
-- give it. Matched by nameplate: addon code may only compare "player" or
-- "target" with any unit. The game says when a unit comes under the mouse,
-- not when it goes, so a watcher runs while a border shows.
local UpdateHover
do
    local hoverSlot, hoverPlate
    local watcher = CreateFrame("Frame")
    watcher:Hide()
    function UpdateHover()
        local plate = ns.db.showHover and C_NamePlate.GetNamePlateForUnit("mouseover")
        local found
        if plate then
            for _, slot in ipairs(listed) do
                if C_NamePlate.GetNamePlateForUnit(slot.unit) == plate then found = slot break end
            end
        end
        if hoverSlot and hoverSlot ~= found then hoverSlot.hover:SetAlpha(0) end
        if found then found.hover:SetAlpha(1) end
        hoverSlot, hoverPlate = found, found and plate
        watcher:SetShown(found ~= nil)
    end
    watcher:SetScript("OnUpdate", function()
        if C_NamePlate.GetNamePlateForUnit("mouseover") ~= hoverPlate then UpdateHover() end
    end)
end

-- Blizzard's low health pulse: 1 to 0.15 and back, 0.5236 s each way. A
-- child of the grid, so it only runs while the grid shows.
do
    local pulse = NewFrame("Frame", grid)
    pulse:SetScript("OnUpdate", function()
        if not ns.db.lowHealthGlow then return end
        local phase = GetTime() / 0.5236 % 2
        if phase > 1 then phase = 2 - phase end
        local alpha = 1 - 0.85 * phase
        for _, slot in ipairs(listed) do slot.lowHealthGlow:SetAlpha(alpha) end
        if ns.testing then
            for _, sample in ipairs(samples) do sample.lowHealthGlow:SetAlpha(alpha) end
        end
    end)
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

local function GroupInCombat()
    if UnitAffectingCombat("player") then return true end
    local prefix, count = "party", GetNumSubgroupMembers()
    if IsInRaid() then prefix, count = "raid", GetNumGroupMembers() end
    for i = 1, count do
        if UnitAffectingCombat(prefix .. i) then return true end
    end
    return false
end

-- The room right of a bar that its icons can take (and in the target of
-- target style the cast bar under them), so the next column starts after it.
local function IconRoom()
    local room, size = 0, IconSize()
    -- (No icons until Phase 4 ports them: no room kept for them, or the list
    -- can't be dragged to the screen's right edge.)
    if not ns.aurasPorted then return 0 end
    if ns.db.showDebuffs then room = room + ICON_GAP + ns.db.maxDebuffs * (size + 1) end
    if ns.db.showDispellable then room = room + ICON_GAP + MAX_DISPEL * (size + 1) end
    if ns.db.style == "TOT" and ns.db.showCasts and ns.db.castPosition ~= "BELOW" then
        room = math.max(room, ICON_GAP + TOT.castWidth)
    end
    return room
end

-- One list in its frame, in columns of Rows. The title goes over the first
-- column's bar (with columns growing left, the right column's). width and
-- height: a column's and a row's; left: the crowd control icon's room, which
-- the first column leaves out (its icon hangs outside).
-- Where the index-th bar goes, from the list's corner (the corner it grows
-- from), so a spot doesn't move when the count changes: the bar's top point,
-- the frame point it hangs from, and the offsets. The click buttons use it
-- too (Targeting.lua).
-- Battleground frames (Arrangement): one list, or two lists side by side
-- (Auto: two only for more than 20 players, Alterac Valley). ns.shownCount is
-- the listed count (Layout sets it before placing anything).
local TWO_GAP = 4 -- (between the two lists' bars)
local function TwoLists()
    if not ns.bgProfile then return false end
    local arrange = ns.db.bgArrange
    return arrange == "TWO" or (arrange ~= "ONE" and (ns.shownCount or 0) > 20)
end

-- Bars per column.
local function Rows()
    if ns.bgProfile then
        if TwoLists() then return math.max(1, math.ceil((ns.shownCount or 1) / 2)) end
        return 40
    end
    return ns.db.rows
end

-- Two lists: the bars close together in the middle, the left list's
-- debuffs on its left (slot.mirrored, Auras.lua), the right list's on its
-- right. total: the whole width.
local function TwoSpot(index, height, rows, up, leftward, titleRoom)
    local frameWidth = FrameSize()
    local room = IconRoom()
    local column, row = math.floor((index - 1) / rows), (index - 1) % rows
    local x = room + column * (frameWidth + TWO_GAP)
    if leftward then x = x + frameWidth - (2 * room + 2 * frameWidth + TWO_GAP) end
    local side = leftward and "RIGHT" or "LEFT"
    local y = up and (titleRoom + (row + 1) * height - ns.db.spacing) or -(titleRoom + row * height)
    return "TOP" .. side, (up and "BOTTOM" or "TOP") .. side, x, y, column == 0, column > 0
end

local function Spot(index, width, height)
    local rows, up, leftward = Rows(), ns.db.rowGrowth == "UP", ns.db.columnGrowth == "LEFT"
    local titleRoom = TitleShown() and TITLE or 0
    if TwoLists() then return TwoSpot(index, height, rows, up, leftward, titleRoom) end
    local column, row = math.floor((index - 1) / rows), (index - 1) % rows
    local side = leftward and "RIGHT" or "LEFT"
    local x = leftward and -(column * width + IconRoom()) or column * width
    local y = up and (titleRoom + (row + 1) * height - ns.db.spacing) or -(titleRoom + row * height)
    return "TOP" .. side, (up and "BOTTOM" or "TOP") .. side, x, y
end

-- count: the list's length with empty spots (false) in it; #list without.
local function PlaceList(list, frame, label, name, width, height, left, count)
    local rows = Rows()
    count = count or #list
    local columns, rowsShown = math.ceil(count / rows), math.min(count, rows)
    local titleRoom = TitleShown() and TITLE or 0
    local bars = 0
    for index = 1, count do
        local slot = list[index]
        if slot then
            bars = bars + 1
            local point, relPoint, x, y, mirrored, rightList = Spot(index, width, height)
            slot.cell:ClearAllPoints()
            slot.cell:SetPoint(point, frame, relPoint, x, y)
            mirrored, rightList = mirrored or nil, rightList or nil
            if slot.mirrored ~= mirrored or slot.rightList ~= rightList then
                slot.mirrored, slot.rightList = mirrored, rightList
                if ns.PlaceCooldowns then ns.PlaceCooldowns(slot) end -- (cooldowns, debuffs and strip: all to the other side)
                if ns.PlaceAuras then ns.PlaceAuras(slot) end -- (debuffs to the other side)
            end
            Reveal(slot.cell)
        end
    end
    label:ClearAllPoints()
    label:SetText(ns.db.showCount and bars > 0 and ("%s (%d)"):format(name, bars) or name)
    if TwoLists() then -- (the title over the left list's bars)
        local frameWidth = FrameSize()
        local room, leftward = IconRoom(), ns.db.columnGrowth == "LEFT"
        label:SetPoint(GridCorner(), leftward and -(room + frameWidth + TWO_GAP) or room, 0)
        if count > 0 then
            frame:SetSize(2 * room + 2 * frameWidth + TWO_GAP, titleRoom + rowsShown * height - ns.db.spacing)
        end
        return
    end
    label:SetPoint(GridCorner(), ns.db.columnGrowth == "LEFT" and -IconRoom() or 0, 0)
    if count > 0 then
        frame:SetSize(columns * width - ns.db.spacing - left, titleRoom + rowsShown * height - ns.db.spacing)
    end
end

-- The listed enemies, or the samples. Frames not shown are parked, so their
-- click areas don't stay where they were. With Casters in their own list,
-- the Casters list goes next to the main one (where the main one would be
-- when it's empty), or on its own spot.
local function Layout()
    local left = ns.aurasPorted and ns.db.showCC and ns.db.ccBreakableOnly and IconSize() + ICON_GAP or 0
    local frameWidth, frameHeight = FrameSize()
    if ns.db.style ~= "TOT" then frameHeight = math.max(frameHeight, IconSize()) end -- (icons bigger than the bar)
    local width, height = left + frameWidth + IconRoom() + ns.db.spacing, frameHeight + CastRoom() + ns.db.spacing
    local shown = listed
    if ns.testing or (ns.db.groupCombatOnly and not GroupInCombat()) then
        shown = ns.testing and samples or {}
        for _, slot in ipairs(listed) do Park(slot.cell) end
        if ns.ParkRoster then ns.ParkRoster() end
    elseif ns.RosterList then
        shown = ns.RosterList(listed) -- (battlegrounds: Roster.lua)
    end
    -- Outside battlegrounds at most Max bars: the first ones, which out of
    -- combat are the closest (sorted below). The rest wait, parked.
    local maxBars = ns.db.maxBars
    if not ns.testing and not (ns.InBG and ns.InBG()) and #shown > maxBars then
        local capped = {}
        for i, slot in ipairs(shown) do
            if i <= maxBars then capped[i] = slot else Park(slot.cell) end
        end
        shown = capped
    end
    ns.shownCount = #shown
    local main, casters, count = shown, {}, nil
    local clicking = ns.clicking and not ns.testing
    if clicking then main, count = ns.ArrangeForClicks(shown) end -- (in combat bars go to their name's spot)
    ns.shownCount = count or #main -- (with empty spots: two lists split it in half)
    if ns.db.castersOwnList and not ns.clicking then
        main = {}
        for _, slot in ipairs(shown) do
            if slot.caster then casters[#casters + 1] = slot else main[#main + 1] = slot end
        end
    end
    PlaceList(main, grid, title, ENEMY, width, height, left, count)
    PlaceList(casters, casterList.frame, casterList.title, "Casters", width, height, left)
    if ns.clicking then
        local _, barHeight = FrameSize()
        local hidden = ns.testing or (ns.db.groupCombatOnly and not GroupInCombat())
        ns.PlaceButtons(clicking and main or {}, clicking and (count or #main) or 0,
            function(k) return Spot(k, width, height) end, frameWidth, barHeight + CastRoom(), hidden, not Active())
    end
    title:SetShown(TitleShown() and (#main > 0 or #casters == 0))
    casterList.title:SetShown(TitleShown())
    ns.gridKeep = #main + #casters > 0
    if ns.gridKeep then grid:Show() elseif not ns.Fading() then grid:Hide() end -- (after the last fade: Frames.lua)
    if #main == 0 and #casters > 0 then grid:SetSize(1, 1) end -- (shown: the casters' bars are its children)
    local frame, corner = casterList.frame, GridCorner()
    frame:ClearAllPoints()
    if ns.db.castersPlace == "MOVABLE" then
        frame:SetPoint(corner, casterList.spot, corner)
    elseif #main == 0 then
        frame:SetPoint(corner, holder, corner)
    else
        local leftward = ns.db.columnGrowth == "LEFT"
        local gap = ns.db.spacing + left
        frame:SetPoint(corner, grid, (ns.db.rowGrowth == "UP" and "BOTTOM" or "TOP") .. (leftward and "LEFT" or "RIGHT"),
            leftward and -gap or gap, 0)
    end
    frame:SetShown(#casters > 0)
    if ns.clicking then ns.SendHovered() end -- (another mob under the mouse now: Targeting.lua)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local lastSound = -SOUND_GAP

local function SoundKit()
    for _, choice in ipairs(SOUNDS) do
        if choice[1] == ns.db.joinSoundKit then return choice[3] end
    end
    return SOUNDS[1][3]
end

local MoveCasterUp -- (below)

-- Listed enemies keep their places, new ones go at the end. gone: a unit
-- whose nameplate is being removed (the game still has it then).
local function Refresh(gone)
    local kept, isListed, joined, joinedCasting = {}, {}, false, {}
    for _, slot in ipairs(listed) do
        if slot.unit ~= gone and IsFighting(slot.unit) then
            kept[#kept + 1] = slot
            isListed[slot] = true
        end
    end
    for _, slot in ipairs(byIndex) do
        if not isListed[slot] and slot.unit ~= gone and IsFighting(slot.unit) then
            UpdateSlot(slot)
            kept[#kept + 1] = slot
            isListed[slot] = true
            joined = joined or UnitAffectingCombat(slot.unit)
            if (ns.db.castersFirst or ns.db.castersOwnList)
                and (Present(ns.UnitCastingInfo(slot.unit)) or Present(ns.UnitChannelInfo(slot.unit))) then
                joinedCasting[#joinedCasting + 1] = slot
            end
        end
    end
    -- At most every few seconds, so a big pull plays it once.
    if joined and ns.db.joinSound and GetTime() - lastSound >= SOUND_GAP and UnitAffectingCombat("player") then
        lastSound = GetTime()
        PlaySound(SoundKit())
    end
    for _, slot in ipairs(byIndex) do
        if not isListed[slot] then slot.caster, slot.casterPending = nil, nil end -- (a new enemy on that nameplate)
        -- Also a casting one whose frame was already hidden, or its cast
        -- would keep updating.
        if not isListed[slot] and (slot.cell:IsShown() or casting[slot]) then
            Park(slot.cell)
            HideCast(slot)
        end
    end
    listed, listedSet = kept, isListed
    Layout()
    UpdateHover()
    for _, slot in ipairs(joinedCasting) do MoveCasterUp(slot) end
end

---------------------------------------------------------------------------
-- Casters
---------------------------------------------------------------------------
-- An enemy that casts is a caster until it leaves the list: it goes to the
-- Casters list, or to the top. Not while the mouse is over the lists: a bar
-- moving under a click would target the wrong enemy.

do
    local waiting = {} -- in the order they started casting
    local waiter = CreateFrame("Frame")
    waiter:Hide()
    local function MouseOverLists()
        return grid:IsMouseOver() or casterList.frame:IsMouseOver()
    end
    local function MoveUp()
        waiter:Hide()
        for _, slot in ipairs(waiting) do
            if slot.casterPending then -- still the same enemy
                slot.casterPending, slot.caster = nil, true
                for i, other in ipairs(ns.db.castersFirst and listed or {}) do
                    if other == slot then
                        table.remove(listed, i)
                        table.insert(listed, 1, slot) -- the latest caster ends up first
                        break
                    end
                end
            end
        end
        waiting = {}
        Layout()
    end
    waiter:SetScript("OnUpdate", function()
        if not MouseOverLists() then MoveUp() end
    end)
    function MoveCasterUp(slot)
        if not (ns.db.castersFirst or ns.db.castersOwnList) then
            slot.caster = true -- known, for when the setting is turned on
            return
        end
        if slot.caster and not ns.db.castersFirst then return end -- already in the Casters list
        slot.casterPending = true
        waiting[#waiting + 1] = slot -- twice is fine: the last move decides
        if MouseOverLists() then waiter:Show() else MoveUp() end
    end
end

---------------------------------------------------------------------------
-- Closest first
---------------------------------------------------------------------------
-- Out of combat the list is sorted by distance, closest on top, from the
-- range bands of LibRangeCheck (embedded, copied from RangeDisplay; public
-- domain). Once a second from a timer (nothing per frame), and not while the
-- mouse is over the list, so a bar doesn't move under a click. With Max bars
-- this also picks which enemies are shown: the closest ones. In combat the click spots fix the order
-- (Targeting.lua).

do
    local RC = LibStub and LibStub("LibRangeCheck-2.0", true)
    local SORT_EVERY = 1
    C_Timer.NewTicker(SORT_EVERY, function()
        if not RC or ns.testing or #listed < 2 or InCombatLockdown() then return end
        if ns.RosterActive and ns.RosterActive() then return end -- (the roster fixes the order)
        if grid:IsMouseOver() then return end
        local keys, place = {}, {}
        for i, slot in ipairs(listed) do
            local minRange, maxRange = RC:GetRange(slot.unit)
            keys[slot] = (minRange or 1000) * 1000 + (maxRange or 999)
            place[slot] = i
        end
        local sorted = {}
        for i, slot in ipairs(listed) do sorted[i] = slot end
        table.sort(sorted, function(a, b)
            if keys[a] ~= keys[b] then return keys[a] < keys[b] end
            return place[a] < place[b] -- (same band: the order they joined)
        end)
        for i, slot in ipairs(sorted) do
            if listed[i] ~= slot then
                listed = sorted
                Layout()
                return
            end
        end
    end)
end

local function ForEachListed(update)
    for _, slot in ipairs(listed) do update(slot) end
end

local function ListedSlot(unit)
    local slot = slots[unit]
    if slot and listedSet[slot] then return slot end
end

-- Whether a nameplate unit joined or left since the last refresh.
local function Changed(unit)
    return slots[unit] ~= nil and IsFighting(unit) ~= (ListedSlot(unit) ~= nil)
end

ns.LeftOut, ns.samples, ns.UpdateHover, ns.Layout, ns.SoundKit = LeftOut, samples, UpdateHover, Layout, SoundKit
ns.MoveCasterUp, ns.Refresh, ns.ForEachListed, ns.ListedSlot = MoveCasterUp, Refresh, ForEachListed, ListedSlot
ns.Changed = Changed
