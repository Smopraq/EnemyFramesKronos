-- Enemy Frames (Kronos): raid frames for the enemies you're fighting, in a
-- list like Terciob's Enemy Grid. Each enemy with a nameplate gets a bar with
-- its health, name, who it's attacking, its casts, and a mark while it's
-- attacking you. Drag the "Enemy" title to move the list.
--
-- A port of Enemy Frames 1.4.0 (12.x) to the 1.14.2 client on a 1.12.1
-- server (through HermesProxy). Enemies come from nameplates, so enemy
-- nameplates must be on. 1.14.2 has no secret values: everything is read
-- directly. Dropped from the 12.x version: click to target (giant
-- nameplates), the Show Offscreen Nameplates prompt and the target of target
-- style (their APIs, CVar and atlases don't exist in 1.14.2), and the threat
-- warning (a 1.12.1 server sends no threat values).
--
-- Files, in load order (they share what they need through the addon table
-- `ns`; only this one switches anything on):
--   Core.lua         constants, defaults and the grid
--   Frames.lua       an enemy's frame, and casts
--   Auras.lua        debuffs, buffs you can dispel and crowd control
--   List.lua         who's listed, and the layout
--   Test.lua         /efkc config mode samples and the slash commands
--   Kronos.lua       what Clicking provided in 12.x, and stand-ins
--   Settings.lua     the settings window (/efk)
--   EnemyFrames.lua  loading and events

local ADDON_NAME, ns = ...

local PlaceGrid, UpdateScale = ns.PlaceGrid, ns.UpdateScale
local casterList, defaults, holder, db = ns.casterList, ns.defaults, ns.holder, ns.db
local ShowInterrupted, UpdateCast = ns.ShowInterrupted, ns.UpdateCast
local UpdateClassification, UpdateEnemyTarget = ns.UpdateClassification, ns.UpdateEnemyTarget
local UpdateFade, UpdateFocus, UpdateHealth = ns.UpdateFade, ns.UpdateFocus, ns.UpdateHealth
local UpdateLook, UpdateMarker, UpdatePower = ns.UpdateLook, ns.UpdateMarker, ns.UpdatePower
local UpdateTarget, UpdateThreat, slots = ns.UpdateTarget, ns.UpdateThreat, ns.slots
local UpdateLevel, UpdateRole = ns.UpdateLevel, ns.UpdateRole
local Changed, ForEachListed, Layout, ListedSlot = ns.Changed, ns.ForEachListed, ns.Layout, ns.ListedSlot
local MoveCasterUp, Refresh, UpdateHover = ns.MoveCasterUp, ns.Refresh, ns.UpdateHover
local EndTest, RetryDebuffLook, UpdateSize = ns.EndTest, ns.RetryDebuffLook, ns.UpdateSize
local RegisterSettings, OnAggroChanged = ns.RegisterSettings, ns.OnAggroChanged

-- Every file must have loaded. After an update, a /reload before the game
-- is restarted loads only the files the old .toc listed: then nothing is
-- switched on.
if not (ns.UpdateScale and ns.UpdateLook and ns.UpdateSlot and ns.Refresh and ns.EndTest
    and ns.RegisterSettings) then return end

---------------------------------------------------------------------------
-- Loading and events
---------------------------------------------------------------------------

-- Events that can mean an enemy joined or left. Health and target too: when
-- only your group fights a mob you aren't on its threat list, and the combat
-- flag's event doesn't always come. (UNIT_HEALTH_FREQUENT: 1.14.2's prompt
-- health event; UNIT_HEALTH comes less often there.)
local JOIN_OR_LEAVE = { NAME_PLATE_UNIT_ADDED = true, UNIT_CLASSIFICATION_CHANGED = true,
    UNIT_FLAGS = true, UNIT_THREAT_LIST_UPDATE = true, UNIT_FACTION = true, UNIT_HEALTH = true,
    UNIT_HEALTH_FREQUENT = true, UNIT_TARGET = true }

-- Events that can change whether you're the tank. (1.14.2 has no
-- specialization or talent group events: probe run 1.)
local ROLE = { PLAYER_ROLES_ASSIGNED = true, UPDATE_SHAPESHIFT_FORM = true, UNIT_AURA = true }

-- With Highlight set to By your role, the marks follow a change of role.
local function CheckRole()
    if db.aggroOn == "AUTO" and UpdateRole() then OnAggroChanged() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "UNIT_FLAGS", "UNIT_FACTION",
    "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_HEALTH", "UNIT_HEALTH_FREQUENT",
    "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE",
    "GROUP_ROSTER_UPDATE", "RAID_TARGET_UPDATE", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "PLAYER_FOCUS_CHANGED", "UNIT_TARGET", "UNIT_CLASSIFICATION_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED",
    "UNIT_LEVEL", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE", "PLAYER_ROLES_ASSIGNED", "UPDATE_SHAPESHIFT_FORM" }) do
    events:RegisterEvent(event)
end
events:RegisterUnitEvent("UNIT_AURA", "player") -- (a tank stance's buff)
-- Battlegrounds have their own frames: a second set of settings with its own
-- position (EnemyFramesKronosDB.bg), used inside a battleground and in
-- config mode's Battleground state. Made the first time from the world's
-- settings, so it starts out looking the same.
local BG_START = { barColor = "CLASS", bgClassColor = "BAR" } -- (class colors on the bar, white names as in the world: L)
local function BGProfile()
    local saved = EnemyFramesKronosDB
    local bg = saved.bg
    if not bg then
        bg = {}
        for key, value in pairs(saved) do
            if type(value) ~= "table" then bg[key] = value end
        end
        if saved.position then bg.position = CopyTable(saved.position) end
        for key, value in pairs(BG_START) do bg[key] = value end
        saved.bg = bg
    end
    for key, value in pairs(defaults) do
        if bg[key] == nil then bg[key] = value end
    end
    if bg.aggroSize > 3 then bg.aggroSize = 3 end -- (Thickness is 1 to 3 px now)
    -- Once (L, 2026-12-12: the world's look is the better one): Warsong Gulch
    -- and Arathi Basin take the world's layout (Alterac Valley stays as it
    -- is, Compact), and the class color goes on the bar only, names white.
    if not bg.worldLook then
        bg.worldLook = true
        bg.bgClassColor, bg.barColor = "BAR", "CLASS"
        local keys = ns.PRESET_KEYS
        if keys then
            bg.bgLayouts = bg.bgLayouts or {}
            local world = {}
            for _, key in ipairs(keys) do world[key] = saved[key] end
            for _, kind in ipairs({ "WSG", "AB" }) do
                bg.bgLayouts[kind] = CopyTable(world)
                if bg.layoutKind == kind or not bg.layoutKind then
                    for key, value in pairs(world) do bg[key] = value end
                end
            end
        end
    end
    -- Arrangement's raid grid and columns were dropped (L: one list for
    -- Warsong Gulch and Arathi Basin, two close lists for Alterac Valley).
    if bg.bgArrange ~= "ONE" and bg.bgArrange ~= "TWO" then bg.bgArrange = "AUTO" end
    return bg
end

local function UseProfile(bg)
    local wanted = bg and BGProfile() or EnemyFramesKronosDB
    if not wanted or ns.db == wanted then return end
    db, ns.db, ns.bgProfile = wanted, wanted, bg and true or nil
    holder:SetScale(db.frameScale)
    casterList.spot:SetScale(db.frameScale)
    PlaceGrid(db.position or ns.DEFAULT_POSITION)
    if db.castersPosition then PlaceGrid(db.castersPosition, casterList.spot) end
    UpdateScale()
    if ns.ApplyAllSettings then ns.ApplyAllSettings() else UpdateSize() end -- (also the aggro marks' color)
    ns.Refresh()
    if ns.RefreshSettings then ns.RefreshSettings() end
end
ns.UseProfile = UseProfile

-- Each battleground keeps its own spot and size (the list's position, the
-- Casters list's position and Scale) in the battleground frames' settings
-- (bgFrames; db.framesKind: which one db holds now). kind: "WSG", "AB" or
-- "AV" (config mode's preview team, or the battleground you're in: BGKind).
local BG_MAPS = { [489] = "WSG", [529] = "AB", [30] = "AV" } -- (GetInstanceInfo's instance ID)
local PREVIEW_KINDS = { [10] = "WSG", [15] = "AB", [40] = "AV" }
function ns.BGKind(previewSize)
    if previewSize then return PREVIEW_KINDS[previewSize] or "WSG" end
    local id = select(8, GetInstanceInfo())
    return BG_MAPS[id] or "OTHER"
end
-- Each battleground also keeps its own layout (the preset keys, bgLayouts;
-- db.layoutKind: which one the settings hold now). Alterac Valley starts
-- out Compact (L: 40 bars), the others as the settings are.
local function UseBGLayout(kind)
    local keys, layouts = ns.PRESET_KEYS, db.bgLayouts or {}
    db.bgLayouts = layouts
    local from = db.layoutKind
    if from == kind or not keys then return end
    if from then
        local saved = {}
        for _, key in ipairs(keys) do saved[key] = db[key] end
        layouts[from] = saved
    end
    db.layoutKind = kind
    local wanted = layouts[kind]
    if not wanted and kind == "AV" then
        for _, preset in ipairs(ns.PRESETS) do
            if preset[1] == "COMPACT" then wanted = preset[3] end
        end
    end
    if not wanted then return end
    local changed
    for _, key in ipairs(keys) do
        if wanted[key] ~= nil and db[key] ~= wanted[key] then db[key], changed = wanted[key], true end
    end
    if changed then
        if ns.ApplyAllSettings then ns.ApplyAllSettings() else UpdateSize() end
        if ns.RefreshSettings then ns.RefreshSettings() end
    end
end

local function Spot(position) return CopyTable(position or ns.DEFAULT_POSITION) end
local function UseBGFrames(kind)
    local all = db.bgFrames
    if not all then -- (the sizes saved before positions were kept too)
        all = {}
        for from, scale in pairs(db.bgScales or {}) do all[from] = { frameScale = scale } end
        db.bgFrames, db.bgScales = all, nil
    end
    local from = db.framesKind
    if from == kind then return end
    if from then
        all[from] = { position = Spot(db.position), castersPosition = db.castersPosition and CopyTable(db.castersPosition),
            frameScale = db.frameScale }
    end
    db.framesKind = kind
    local wanted = all[kind]
    if not wanted then return end -- (a new one starts where the last one was)
    db.position = wanted.position and CopyTable(wanted.position) or db.position
    db.castersPosition = wanted.castersPosition and CopyTable(wanted.castersPosition) or db.castersPosition
    db.frameScale = wanted.frameScale or db.frameScale
    -- The scale first, then the spots (saved in that scale): nothing converted.
    holder:SetScale(db.frameScale)
    casterList.spot:SetScale(db.frameScale)
    PlaceGrid(db.position or ns.DEFAULT_POSITION)
    if db.castersPosition then PlaceGrid(db.castersPosition, casterList.spot) end
    UpdateScale()
    Layout()
end

function ns.UseBGScale(kind)
    if not ns.bgProfile then ns.bgKind = nil return end
    ns.bgKind = kind
    UseBGLayout(kind)
    UseBGFrames(kind)
end

local function OnEvent(_, event, unit)
    if event == "ADDON_LOADED" then
        if unit ~= ADDON_NAME then return end
        EnemyFramesKronosDB = EnemyFramesKronosDB or {}
        local saved = EnemyFramesKronosDB
        -- The scale the saved position was saved in.
        local savedScale = saved.frameScale
        for key, value in pairs(defaults) do
            if saved[key] == nil then saved[key] = value end
        end
        -- Blizzard's color swatch only reads AARRGGBB.
        for key in pairs(ns.COLORS) do
            local color = saved[key]
            if type(color) ~= "string" or not color:find("^%x%x%x%x%x%x%x%x$") then saved[key] = defaults[key] end
        end
        -- Soft glow became the default after the first test builds, which
        -- saved Border: once, it's switched (there's no settings page yet).
        if not saved.softGlowDefault then saved.aggroStyle, saved.softGlowDefault = "SOFT", true end
        -- Casts over the bar, the original's look (a test build moved them
        -- under it): once, back.
        if not saved.castTopRestored then
            saved.castPosition, saved.castHeight, saved.castTopRestored = "TOP", 12, true
        end
        saved.castBelowDefault = nil
        -- A test build widened the bars to 200; you wanted them as they were:
        -- once, back to 150.
        if not saved.barWidthRestored then saved.barWidth, saved.barWidthRestored = 150, true end
        saved.wideBarsDefault = nil
        -- The second line shows the level and health: once, the single-line
        -- level and health text are turned off so they aren't shown twice.
        if not saved.infoLineDefault then
            saved.showInfo, saved.showLevel, saved.healthText, saved.infoLineDefault = true, false, "NONE", true
        end
        -- Readability: outlined text and a darker neutral yellow (white text
        -- on bright yellow was hard to read). Once.
        if not saved.contrastDefaults then
            saved.textOutline, saved.contrastDefaults = "OUTLINE", true
            if saved.neutralColor == "ffffff00" then saved.neutralColor = "ffd6a400" end
        end
        -- Not in this port (see the top of this file).
        saved.style, saved.giantPlates, saved.threatWarning = "BARS", false, false
        saved.clickTarget = nil -- (an on/off switch that was removed)
        -- The aggro border became a thin line: Thickness runs 1 to 3 px (a
        -- thick one flooded the bar and hid the text).
        if type(saved.aggroSize) ~= "number" or saved.aggroSize > 3 then saved.aggroSize = 3 end
        db = saved
        ns.db = db
        if saved.position then PlaceGrid(saved.position) end
        holder:SetScale(savedScale or db.frameScale)
        if saved.castersPosition then PlaceGrid(saved.castersPosition, casterList.spot) end
        casterList.spot:SetScale(db.frameScale)
        UpdateScale() -- the saved position into the setting's scale, staying where it was
        UpdateSize()
        RegisterSettings()
    elseif ROLE[event] then
        CheckRole()
    elseif event == "PLAYER_LEVEL_UP" then
        ForEachListed(UpdateLevel) -- (the colors are for your level)
    elseif event == "QUEST_LOG_UPDATE" then
        if db.questColor then ForEachListed(UpdateLook) end
    elseif event == "PLAYER_TARGET_CHANGED" then
        Refresh() -- your target is listed even out of combat
        ForEachListed(UpdateTarget)
    elseif event == "PLAYER_FOCUS_CHANGED" then
        ForEachListed(UpdateFocus)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        UpdateHover()
    elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
        ForEachListed(UpdateThreat)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        local fighting = event == "PLAYER_REGEN_DISABLED"
        if fighting or event == "PLAYER_ENTERING_WORLD" then EndTest() end -- (the Test samples)
        if event == "PLAYER_ENTERING_WORLD" then CheckRole() end
        Refresh()
        ForEachListed(UpdateThreat)
        ForEachListed(UpdateFade)
        if not fighting then RetryDebuffLook() end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if ListedSlot(unit) then Refresh(unit) end
    elseif event == "RAID_TARGET_UPDATE" then
        ForEachListed(UpdateMarker)
    elseif event == "GROUP_ROSTER_UPDATE" then
        CheckRole()
        if db.groupCombatOnly then Layout() end
    elseif event == "UNIT_FLAGS" and not slots[unit] then
        if db.groupCombatOnly then Layout() end -- you or a group member in or out of combat
    else
        if JOIN_OR_LEAVE[event] and Changed(unit) then Refresh() end
        local slot = ListedSlot(unit)
        if not slot or event == "NAME_PLATE_UNIT_ADDED" then return end -- (Refresh updated a new one)
        -- The combat flag's event doesn't always come, so health and threat
        -- changes update the fade too.
        if event == "UNIT_HEALTH" or event == "UNIT_HEALTH_FREQUENT" or event == "UNIT_MAXHEALTH" then
            UpdateHealth(slot)
            if db.showIdle then UpdateFade(slot) end
        elseif event == "UNIT_THREAT_LIST_UPDATE" then
            UpdateThreat(slot)
            UpdateFade(slot)
        elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_FACTION" or event == "UNIT_PORTRAIT_UPDATE"
            or event == "UNIT_MODEL_CHANGED" then
            UpdateLook(slot)
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            UpdatePower(slot)
        elseif event == "UNIT_FLAGS" then
            UpdateFade(slot)
        elseif event == "UNIT_TARGET" then
            UpdateEnemyTarget(slot)
            UpdateThreat(slot) -- (without threat data, the mark follows the enemy's target)
        elseif event == "UNIT_CLASSIFICATION_CHANGED" then
            UpdateClassification(slot)
        elseif event == "UNIT_LEVEL" then
            UpdateLevel(slot)
        elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
            ShowInterrupted(slot)
        elseif event:find("^UNIT_SPELLCAST_") then
            UpdateCast(slot)
            if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then MoveCasterUp(slot) end
        end
    end
end
events:SetScript("OnEvent", OnEvent)

-- Other units' casts come from LibClassicCasterino (see Core.lua), as the
-- same events for their nameplate units; the game's own cast events, which
-- it also passes on for you, aren't needed then.
local SPELLCAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP" }
if ns.LibCC then
    for _, event in ipairs(SPELLCAST_EVENTS) do
        events:UnregisterEvent(event)
        ns.LibCC.RegisterCallback(ns, event, function(_, unit) OnEvent(nil, event, unit) end)
    end
end
