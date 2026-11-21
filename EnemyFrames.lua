-- Enemy Frames: raid frames for the enemies you're fighting, in a list like
-- Terciob's Enemy Grid. Each enemy with a nameplate gets a bar with its
-- health, name, who it's attacking, its debuffs, crowd control and casts, and
-- a mark while it's attacking you. Click a bar to target its enemy, also in
-- combat. Drag the "Enemy" title to move the list. Settings: Options >
-- AddOns > Enemy Frames.
--
-- Enemies come from nameplates, so enemy nameplates must be on. Their health,
-- threat, auras and casts are secret values: addon code can't read them, but
-- can hand them to bars, texts and SetAlphaFromBoolean, and Blizzard's aura
-- container fills in the icons.
--
-- Files, in load order (they share what they need through the addon table
-- `ns`; only this one switches anything on):
--   Core.lua         constants, defaults and the grid
--   Frames.lua       an enemy's frame, and casts
--   Auras.lua        debuffs, buffs you can dispel, crowd control
--   List.lua         who's listed, and the layout
--   Test.lua         the Test button's samples, applying the look
--   Clicking.lua     click to target (giant nameplates), the Offscreen dialog
--   WhatsNew.lua     the patch notes dialog
--   Settings.lua     the settings pages
--   EnemyFrames.lua  loading, hooks and events

local ADDON_NAME, ns = ...

local OFFSCREEN, PlaceGrid, UpdateScale = ns.OFFSCREEN, ns.PlaceGrid, ns.UpdateScale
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
local AskAboutOffscreen, NoteBlizzardSizeIfUnknown = ns.AskAboutOffscreen, ns.NoteBlizzardSizeIfUnknown
local OnActionRefused, OnNamePlateAdded = ns.OnActionRefused, ns.OnNamePlateAdded
local OnNamePlateSizeSet, ResetClickAreas = ns.OnNamePlateSizeSet, ns.ResetClickAreas
local UpdateClickArea, UpdateClicking = ns.UpdateClickArea, ns.UpdateClicking
local UpdateOnlyNames, UpdatePrompt = ns.UpdateOnlyNames, ns.UpdatePrompt
local RegisterSettings, OnAggroChanged, UpdateOffscreenRow = ns.RegisterSettings, ns.OnAggroChanged, ns.UpdateOffscreenRow

-- Every file must have loaded. After an update, a /reload before the game
-- is restarted loads only the files the old .toc listed: then nothing is
-- switched on.
if not (ns.UpdateScale and ns.UpdateLook and ns.UpdateSlot and ns.Refresh and ns.EndTest
    and ns.OnNamePlateAdded and ns.ShowWhatsNew and ns.RegisterSettings) then return end

---------------------------------------------------------------------------
-- Loading and events
---------------------------------------------------------------------------

-- Events that can mean an enemy joined or left. Health and target too: when
-- only your group fights a mob you aren't on its threat list, and the combat
-- flag's event doesn't always come.
local JOIN_OR_LEAVE = { NAME_PLATE_UNIT_ADDED = true, UNIT_CLASSIFICATION_CHANGED = true,
    UNIT_FLAGS = true, UNIT_THREAT_LIST_UPDATE = true, UNIT_FACTION = true, UNIT_HEALTH = true, UNIT_TARGET = true }

-- Events that can change whether you're the tank.
local ROLE = { PLAYER_ROLES_ASSIGNED = true, UPDATE_SHAPESHIFT_FORM = true, PLAYER_SPECIALIZATION_CHANGED = true,
    ACTIVE_TALENT_GROUP_CHANGED = true, UNIT_AURA = true }

-- With Highlight set to By your role, the marks follow a change of role.
local function CheckRole()
    if db.aggroOn == "AUTO" and UpdateRole() then OnAggroChanged() end
end

hooksecurefunc(NamePlateDriverFrame, "OnNamePlateAdded", OnNamePlateAdded)
hooksecurefunc(NamePlateDriverFrame, "UpdateNamePlateOptions", ResetClickAreas)
hooksecurefunc(NamePlateDriverFrame, "UpdateNamePlateSize", OnNamePlateSizeSet)

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "UNIT_FLAGS", "UNIT_FACTION",
    "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE",
    "CVAR_UPDATE", "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED",
    "GROUP_ROSTER_UPDATE", "RAID_TARGET_UPDATE", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "PLAYER_FOCUS_CHANGED", "UNIT_TARGET", "UNIT_CLASSIFICATION_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED",
    "UNIT_LEVEL", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE", "PLAYER_ROLES_ASSIGNED", "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    events:RegisterEvent(event)
end
events:RegisterUnitEvent("UNIT_AURA", "player") -- (a tank stance's buff)
events:SetScript("OnEvent", function(_, event, unit)
    if event == "ADDON_LOADED" then
        if unit ~= ADDON_NAME then return end
        EnemyFramesDB = EnemyFramesDB or {}
        -- Older settings that start over, once: the boxes' layout before the
        -- bars, and the highlight's old default thickness (2).
        if EnemyFramesDB.layout ~= "bars2" then
            for _, key in ipairs({ "rows", "spacing", "debuffSize", "ccSize", "castPosition", "barHeight" }) do
                EnemyFramesDB[key] = nil
            end
            EnemyFramesDB.layout = "bars2"
        end
        if not EnemyFramesDB.aggroSizeMoved then
            if EnemyFramesDB.aggroSize == 2 then EnemyFramesDB.aggroSize = nil end
            EnemyFramesDB.aggroSizeMoved = true
        end
        -- Renamed settings: Show health percent, Keep On, Show minor enemies.
        if EnemyFramesDB.showHealthText then EnemyFramesDB.healthText = "PERCENT" end
        if EnemyFramesDB.keepOffscreen then EnemyFramesDB.warnOffscreen = false end
        if EnemyFramesDB.showMinor == false then EnemyFramesDB.hideMinor = true end
        EnemyFramesDB.showHealthText, EnemyFramesDB.keepOffscreen, EnemyFramesDB.showMinor = nil, nil, nil
        -- Colors picked from lists before the color swatches.
        local LISTED = { RED = "ffff0000", ORANGE = "ffff8000", YELLOW = "ffffff00", GREEN = "ff1aff1a", BLUE = "ff0070de",
            PURPLE = "ffa336ed", GRAY = "ff808080", WHITE = "ffffffff" }
        if LISTED[EnemyFramesDB.barColor] then
            EnemyFramesDB.barCustomColor, EnemyFramesDB.barColor = LISTED[EnemyFramesDB.barColor], "CUSTOM"
        end
        EnemyFramesDB.highlightColor = EnemyFramesDB.highlightColor or LISTED[EnemyFramesDB.aggroColor]
        EnemyFramesDB.aggroColor = nil
        -- The scale the saved position was saved in (`scale` is an older name).
        local savedScale = EnemyFramesDB.frameScale or EnemyFramesDB.scale
        for key, value in pairs(defaults) do
            if EnemyFramesDB[key] == nil then EnemyFramesDB[key] = value end
        end
        -- Blizzard's color swatch only reads AARRGGBB.
        for key in pairs(ns.COLORS) do
            local color = EnemyFramesDB[key]
            if type(color) ~= "string" or not color:find("^%x%x%x%x%x%x%x%x$") then EnemyFramesDB[key] = defaults[key] end
        end
        db = EnemyFramesDB
        ns.db = db
        if EnemyFramesDB.position then PlaceGrid(EnemyFramesDB.position) end
        holder:SetScale(savedScale or db.frameScale)
        if EnemyFramesDB.castersPosition then PlaceGrid(EnemyFramesDB.castersPosition, casterList.spot) end
        casterList.spot:SetScale(db.frameScale)
        UpdateScale() -- the saved position into the setting's scale, staying where it was
        UpdateSize()
        UpdateClicking()
        RegisterSettings()
    elseif ROLE[event] then
        CheckRole()
    elseif event == "PLAYER_LEVEL_UP" then
        ForEachListed(UpdateLevel) -- (the colors are for your level)
    elseif event == "QUEST_LOG_UPDATE" then
        if db.questColor then ForEachListed(UpdateLook) end
    elseif event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
        OnActionRefused(event, unit) -- (unit: the addon the game blocked)
    elseif event == "CVAR_UPDATE" then
        if unit == "nameplateShowFriendlyNpcs" then ResetClickAreas() end -- Blizzard set them again
        if unit == OFFSCREEN then
            UpdatePrompt()
            UpdateOffscreenRow() -- changed in Blizzard's Options
        end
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
        if not fighting then
            NoteBlizzardSizeIfUnknown()
            UpdateClicking() -- sizes and click areas can change out of combat
            UpdateOnlyNames() -- in or out of an instance
            RetryDebuffLook()
        end
        if event == "PLAYER_ENTERING_WORLD" then AskAboutOffscreen() end
        UpdatePrompt(fighting)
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
        -- Turned friendly or minor, or back.
        if event == "UNIT_FACTION" or event == "UNIT_CLASSIFICATION_CHANGED" then UpdateClickArea(unit) end
        local slot = ListedSlot(unit)
        if not slot or event == "NAME_PLATE_UNIT_ADDED" then return end -- (Refresh updated a new one)
        -- The combat flag's event doesn't always come, so health and threat
        -- changes update the fade too.
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
            UpdateHealth(slot)
            if db.showIdle then UpdateFade(slot) end
        elseif event == "UNIT_THREAT_LIST_UPDATE" then
            UpdateThreat(slot)
            UpdateFade(slot)
        elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_FACTION" or event == "UNIT_PORTRAIT_UPDATE"
            or event == "UNIT_MODEL_CHANGED" then
            UpdateLook(slot) -- (a sheep or a new form changes the portrait)
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            UpdatePower(slot)
        elseif event == "UNIT_FLAGS" then
            UpdateFade(slot)
        elseif event == "UNIT_TARGET" then
            UpdateEnemyTarget(slot)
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
end)
