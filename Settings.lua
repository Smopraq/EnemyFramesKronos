-- The settings pages: Options > AddOns > Enemy Frames and the pages under it,
-- built with Blizzard's Settings API, and what each setting updates.
--
-- Sections: What a change updates, The pages.

local _, ns = ...

local AGGRO_STYLES, AnchorGrid, RecolorSamples = ns.AGGRO_STYLES, ns.AnchorGrid, ns.RecolorSamples
local CAST_PLACES, HEALTH_TEXTS, MARKER_PLACES = ns.CAST_PLACES, ns.HEALTH_TEXTS, ns.MARKER_PLACES
local MAX_DEBUFFS, SOUNDS = ns.MAX_DEBUFFS, ns.SOUNDS
local UpdateScale, defaults = ns.UpdateScale, ns.defaults
local BAR_TEXTURES, BAR_COLORS, FONTS, OUTLINES = ns.BAR_TEXTURES, ns.BAR_COLORS, ns.FONTS, ns.OUTLINES
local UpdateLevel, UpdateRole, CountDebuffs = ns.UpdateLevel, ns.UpdateRole, ns.CountDebuffs
local StyleAllPlateBars = ns.StyleAllPlateBars
local OFFSCREEN = ns.OFFSCREEN
local PlaceCastBar, PlaceName, StyleAggro = ns.PlaceCastBar, ns.PlaceName, ns.StyleAggro
local UpdateCast, UpdateClassification = ns.UpdateCast, ns.UpdateClassification
local UpdateEnemyTarget, UpdateFocus, UpdateHealth = ns.UpdateEnemyTarget, ns.UpdateFocus, ns.UpdateHealth
local UpdateLook, UpdateMarker, UpdateThreat = ns.UpdateLook, ns.UpdateMarker, ns.UpdateThreat
local byIndex = ns.byIndex
local CrowdControlFilters, DebuffFilter, UpdateAuras = ns.CrowdControlFilters, ns.DebuffFilter, ns.UpdateAuras
local UpdateSlot = ns.UpdateSlot
local ForEachListed, Layout, ListedSlot, Refresh = ns.ForEachListed, ns.Layout, ns.ListedSlot, ns.Refresh
local SoundKit, UpdateHover = ns.SoundKit, ns.UpdateHover
local SAMPLE_ENEMIES, ShowSamples, ToggleTest = ns.SAMPLE_ENEMIES, ns.ShowSamples, ns.ToggleTest
local UpdateDebuffLook, UpdateSize = ns.UpdateDebuffLook, ns.UpdateSize
local SetPinned, UpdateAllClickAreas, UpdateClicking = ns.SetPinned, ns.UpdateAllClickAreas, ns.UpdateClicking
local UpdateOnlyNames, UpdatePrompt, plateParts = ns.UpdateOnlyNames, ns.UpdatePrompt, ns.plateParts
local ShowWhatsNew = ns.ShowWhatsNew

---------------------------------------------------------------------------
-- What a change updates
---------------------------------------------------------------------------

local function OnClickToTargetChanged()
    UpdateClicking()
    ForEachListed(UpdateLook) -- the frames' own bars: darker or not
    UpdatePrompt()
    UpdateOnlyNames()
end

local function OnAurasChanged()
    for _, slot in ipairs(byIndex) do
        if slot.debuffs then slot.debuffs:SetAuraGroupFilterString("mine", DebuffFilter()) end
        if slot.crowdControl then slot.crowdControl:SetAuraGroupCandidateFilters("cc", CrowdControlFilters()) end
        if slot.debuffs or slot.dispellable or slot.crowdControl or ListedSlot(slot.unit) then UpdateAuras(slot) end
    end
    if ns.testing then ShowSamples() end
    Layout()
end

local function OnAggroChanged()
    UpdateRole()
    for _, slot in ipairs(byIndex) do StyleAggro(slot) end
    ForEachListed(UpdateThreat)
    if ns.testing then ShowSamples() end
end

-- Bar texture and color, background and fonts.
local function OnLookChanged()
    StyleAllPlateBars()
    UpdateSize()
    ForEachListed(UpdateLook)
end

-- A color swatch: Blizzard's color picker sends every step of a drag, so only
-- the colors are done again.
local function OnBarColorChanged()
    ForEachListed(UpdateLook)
    RecolorSamples()
end

local function OnHighlightColorChanged()
    for _, slot in ipairs(byIndex) do StyleAggro(slot) end
    ForEachListed(UpdateThreat)
    RecolorSamples()
end

local function OnDebuffCountChanged()
    for _, slot in ipairs(byIndex) do CountDebuffs(slot) end
    if ns.testing then ShowSamples() end
    Layout() -- the icons' room in a column
end

local function OnMarkerChanged()
    for _, slot in ipairs(byIndex) do PlaceName(slot) end
    ForEachListed(UpdateMarker)
    if ns.testing then ShowSamples() end
end

local function OnInfoChanged()
    ForEachListed(function(slot)
        UpdateHealth(slot)
        UpdateFocus(slot)
        UpdateClassification(slot)
        UpdateLevel(slot)
        UpdateEnemyTarget(slot)
    end)
    if ns.testing then ShowSamples() end
end

-- The icons are as big as the bars are tall.
local function OnBarHeightChanged()
    UpdateSize()
    UpdateDebuffLook()
end

local function OnGrowthChanged()
    AnchorGrid()
    Layout()
end

-- So you hear the one you picked.
local function OnSoundChanged()
    PlaySound(SoundKit())
end

local function OnCastChanged()
    for _, slot in ipairs(byIndex) do PlaceCastBar(slot) end
    ForEachListed(UpdateCast)
    if ns.testing then ShowSamples() end
    Layout()
end

-- Blizzard's Show Offscreen Nameplates. The row shows the game's own value,
-- kept in a table of its own (not saved), and sets it.
local offscreen, offscreenSetting = {}, nil

local function UpdateOffscreenRow()
    local on = C_CVar.GetCVarBool(OFFSCREEN) or false
    if not offscreenSetting or offscreen.showOffscreen == on then return end
    offscreen.showOffscreen = on
    offscreenSetting:NotifyUpdate()
end

---------------------------------------------------------------------------
-- The pages
---------------------------------------------------------------------------

local function RegisterSettings()
    local MIN_BAR_WIDTH, MAX_BAR_WIDTH, MIN_BAR_HEIGHT, MAX_BAR_HEIGHT = 100, 300, 14, 40
    local MAX_ROWS, MAX_SPACING = 10, 10
    local MIN_AGGRO_SIZE, MAX_AGGRO_SIZE = 1, 10
    local MIN_MARKER_SIZE, MAX_MARKER_SIZE = 10, 40
    local MIN_CAST_HEIGHT, MAX_CAST_HEIGHT = 8, 30
    -- Rows go to the current page; Page() starts a sub-page.
    local main, layout = Settings.RegisterVerticalLayoutCategory("Enemy Frames")
    local category, pages = main, { [main] = true }
    local function Page(name)
        category, layout = Settings.RegisterVerticalLayoutSubcategory(main, name)
        pages[category] = true
    end

    -- The game calls a nil change callback too (an error), so only real ones
    -- are set.
    local function Register(key, name, onChange)
        local setting = Settings.RegisterAddOnSetting(category, "EnemyFrames_" .. key, key, ns.db,
            type(defaults[key]), name, defaults[key])
        if onChange then setting:SetValueChangedCallback(onChange) end
        return setting
    end
    local function Checkbox(key, name, onChange, tooltip)
        return Settings.CreateCheckbox(category, Register(key, name, onChange), tooltip)
    end
    local function Header(text)
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
        end
    end
    -- Which rows show is worked out again only when the page is drawn again.
    local function Redraw()
        if SettingsInbound and SettingsInbound.RepairDisplay then pcall(SettingsInbound.RepairDisplay) end
    end
    -- For a setting other rows are indented under.
    local function AndRedraw(onChange)
        return function()
            if onChange then onChange() end
            Redraw()
        end
    end
    -- A row indented under another, shown only while shown() says so.
    local function Indent(row, parent, shown)
        if type(row.SetParentInitializer) == "function" then row:SetParentInitializer(parent, shown) end
        if type(row.AddShownPredicate) == "function" then row:AddShownPredicate(shown) end
        return row
    end
    local function On(key) return function() return ns.db[key] end end
    -- Rows the target of target style doesn't use are grayed out in it:
    -- Blizzard's modify predicate, checked again when Style changes. Only the
    -- row reads it (the settings search doesn't), so it can't taint the search.
    local BARS_ONLY = { barWidth = true, barHeight = true, aggroSize = true, barTexture = true, barColor = true,
        backgroundAlpha = true, barCustomColor = true, hostileColor = true, neutralColor = true, healthFullColor = true,
        healthHalfColor = true, healthLowColor = true, questHostileColor = true, questNeutralColor = true }
    local function Bars() return ns.db.style ~= "TOT" end
    -- Its tooltip then says why.
    local function Tooltip(key, text)
        if not BARS_ONLY[key] then return text end
        return function()
            if Bars() then return text end
            return text .. "\n\n" .. RED_FONT_COLOR:WrapTextInColorCode("Does not work in the Target of target style.")
        end
    end
    local function GrayOut(key, initializer)
        if BARS_ONLY[key] then
            initializer:AddModifyPredicate(Bars)
            initializer:AddEvaluateStateCVar("EnemyFrames_style")
        end
    end
    -- onChange: UpdateSize unless given.
    local function Slider(key, name, minValue, maxValue, step, tooltip, onChange, formatter)
        local options = Settings.CreateSliderOptions(minValue, maxValue, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
        local row = Settings.CreateSlider(category, Register(key, name, onChange or UpdateSize), options,
            Tooltip(key, tooltip))
        GrayOut(key, row)
        return row
    end
    local function Dropdown(key, name, choices, onChange, tooltip)
        local function GetOptions()
            local container = Settings.CreateControlTextContainer()
            for _, choice in ipairs(choices) do container:Add(choice[1], choice[2]) end
            return container:GetData()
        end
        local row = Settings.CreateDropdown(category, Register(key, name, onChange), GetOptions, Tooltip(key, tooltip))
        GrayOut(key, row)
        return row
    end
    -- Blizzard's color swatch row and its color picker. used: whether its color
    -- can be used now (grayed out otherwise), asked again when the settings
    -- named after it change.
    local function Swatch(key, name, onChange, tooltip, used, ...)
        local initializer = Settings.CreateColorSwatch(category, Register(key, name, onChange), Tooltip(key, tooltip))
        GrayOut(key, initializer)
        if used then
            initializer:AddModifyPredicate(used)
            for i = 1, select("#", ...) do initializer:AddEvaluateStateCVar("EnemyFrames_" .. select(i, ...)) end
        end
        return initializer
    end
    local function BarColorIs(...)
        local modes = { ... }
        return function()
            for _, mode in ipairs(modes) do
                if ns.db.barColor == mode then return true end
            end
            return false
        end
    end

    -- What's New and Test, left of Blizzard's Defaults button on these pages,
    -- in its template and size. As the Defaults button's children they hide
    -- with it while search results show. Left out if the header isn't as
    -- expected (Test is then a row on the main page).
    local list = SettingsPanel and SettingsPanel.Container and SettingsPanel.Container.SettingsList
    local defaultsButton = list and list.Header and list.Header.DefaultsButton
    if defaultsButton then
        local function HeaderButton(text, onClick, rightOf)
            local button = CreateFrame("Button", nil, nil, "UIPanelButtonTemplate")
            button:SetParent(defaultsButton)
            button:SetSize(96, 22)
            button:SetPoint("RIGHT", rightOf, "LEFT", -2, 0)
            button:SetText(text)
            button:SetScript("OnClick", onClick)
            button:Hide()
            return button
        end
        local whatsNew = HeaderButton(GAMEMENU_NEW_BUTTON, ShowWhatsNew, defaultsButton)
        local test = HeaderButton("Test", ToggleTest, whatsNew)
        ns.OnTestToggled = function() test:SetText(ns.testing and "Stop" or "Test") end -- (Test.lua calls it)
        EventRegistry:RegisterCallback("Settings.CategoryChanged", function(_, shown)
            whatsNew:SetShown(pages[shown] == true)
            test:SetShown(pages[shown] == true)
        end, whatsNew)
    end

    -- Click to target and its warning are kept without rows (see ClickToTarget
    -- in Core.lua). The warning has no callback: it only comes at a loading screen.
    Register("giantPlates", "Click to target", OnClickToTargetChanged)
    Register("warnOffscreen", "Warn when Show Offscreen Nameplates is on")

    Header("When it shows")
    Checkbox("showIdle", "Show enemies not in combat", Refresh,
        "Also lists the enemies around you that aren't fighting yet, faded. Your target is listed either way.")
    Checkbox("groupCombatOnly", "Only while your group is in combat", Layout,
        "Shows the frames only while you or someone in your group is in combat.")
    Checkbox("instancesOnly", "Only in dungeons and raids", function()
        Refresh()
        OnClickToTargetChanged()
    end, "Enemy Frames only works in dungeons and raids (and on Retail in Delves). Anywhere else no frames show. The Test button still works.")
    offscreen.showOffscreen = C_CVar.GetCVarBool(OFFSCREEN) or false
    offscreenSetting = Settings.RegisterAddOnSetting(category, "EnemyFrames_showOffscreen", "showOffscreen", offscreen,
        "boolean", UNIT_NAMEPLATES_SHOW_OFFSCREEN, false)
    offscreenSetting:SetValueChangedCallback(function(_, on) C_CVar.SetCVar(OFFSCREEN, on and "1" or "0") end)
    Settings.CreateCheckbox(category, offscreenSetting, "Blizzard's own setting, also in Options > Nameplates. "
        .. "While it's on, enemies fighting you or your group keep their nameplate when they're behind you or off screen, "
        .. "so they stay in the list. Recommended.")
    Header("Sound")
    local joinSound = Checkbox("joinSound", "Sound when an enemy joins", AndRedraw(),
        "Plays a sound when a new enemy joins the fight you're in (once for a pull of several).")
    Indent(Dropdown("joinSoundKit", "Sound", SOUNDS, OnSoundChanged, "The sound to play when an enemy joins the fight."),
        joinSound, On("joinSound"))
    -- Without the header's Test button, a row. No search tags (false): added
    -- from addon code they'd be tainted, and the settings search reads every
    -- row's, so Blizzard's actions in the results would be blocked.
    if not defaultsButton then
        layout:AddInitializer(CreateSettingsButtonInitializer("Preview frames", "Test", ToggleTest,
            ("Shows %d sample frames in your current look, so you can see it and drag the grid by its title, until you press it again (a fight or a loading screen ends it too). Not in a fight."):format(#SAMPLE_ENEMIES),
            false))
    end

    Page("Layout")
    local function OnStyleChanged()
        for _, parts in pairs(plateParts) do
            if parts then SetPinned(parts, parts.pinned == true) end
        end
        UpdateSize()
        UpdateDebuffLook()
        ForEachListed(UpdateSlot)
    end
    Header("Size")
    Dropdown("style", "Style", { { "BARS", "Bars" }, { "TOT", "Target of target" } }, OnStyleChanged,
        "How each enemy looks: a bar like Blizzard's raid frames, or Blizzard's target of target frame with its portrait, health and power, the icons and cast bar to its right. Those frames are taller, so the list is too. Their health bar is always Blizzard's green.")
    Slider("frameScale", "Scale", 0.5, 2, 0.05, "The size of the bars and everything on them.", UpdateScale,
        FormatPercentageRounded)
    Slider("barWidth", "Bar width", MIN_BAR_WIDTH, MAX_BAR_WIDTH, 2, "The width of each enemy's bar.")
    Slider("barHeight", "Bar height", MIN_BAR_HEIGHT, MAX_BAR_HEIGHT, 1,
        "The height of each enemy's bar. The icons next to it grow with it (see Icon size).", OnBarHeightChanged)
    Header("Arrangement")
    Slider("rows", "Rows", 1, MAX_ROWS, 1, "How many bars go down in each column before a new column starts.")
    Dropdown("rowGrowth", "Bars grow", { { "DOWN", "Down" }, { "UP", "Up" } }, OnGrowthChanged,
        "Which way new bars go in each column. With Up, the title is at the bottom.")
    Dropdown("columnGrowth", "Columns grow", { { "RIGHT", "Right" }, { "LEFT", "Left" } }, OnGrowthChanged,
        "Which way new columns go.")
    Slider("spacing", "Spacing", 0, MAX_SPACING, 1, "The gap between bars.", Layout)
    Header("Title")
    Checkbox("showTitle", "Show title", Layout,
        "Shows the \"Enemy\" title over the list. Hidden, it still shows while the Test preview runs, so you can drag the list.")
    Checkbox("showCount", "Show enemy count", Layout, "Shows how many enemies are listed in the title, like \"Enemy (5)\".")
    Checkbox("lockPosition", "Lock position", nil, "Keeps the list where it is: dragging its title doesn't move it.")

    Page("Look")
    Header("Bars")
    Dropdown("barTexture", "Bar texture", BAR_TEXTURES, OnLookChanged,
        "The texture of each enemy's bar: Blizzard's raid frame fill, flat, Blizzard's classic unit frame bar, or its skill bar.")
    local barColor = Dropdown("barColor", "Bar color", BAR_COLORS, AndRedraw(OnLookChanged),
        "The color of each enemy's bar: by whether it's hostile or neutral, class colors for enemy players (monsters keep the reaction colors), by health, or one color of your own. You pick the colors in the rows under this one.")
    Indent(Swatch("barCustomColor", "Custom color", OnBarColorChanged, "The color of every bar, with Bar color on Custom color."),
        barColor, BarColorIs("CUSTOM"))
    Indent(Swatch("hostileColor", "Hostile color", OnBarColorChanged,
        "The bar color of hostile enemies, with Bar color on Reaction (or Class color, for monsters)."), barColor,
        BarColorIs("REACTION", "CLASS"))
    Indent(Swatch("neutralColor", "Neutral color", OnBarColorChanged,
        "The bar color of neutral enemies (the ones that don't attack first), with Bar color on Reaction (or Class color, for monsters)."),
        barColor, BarColorIs("REACTION", "CLASS"))
    Indent(Swatch("healthFullColor", "Full health color", OnBarColorChanged,
        "The bar color at full health, with Bar color on By health. It turns into the half health color as the health goes down."),
        barColor, BarColorIs("HEALTH"))
    Indent(Swatch("healthHalfColor", "Half health color", OnBarColorChanged,
        "The bar color at half health, with Bar color on By health. Under half it turns into the low health color."),
        barColor, BarColorIs("HEALTH"))
    Indent(Swatch("healthLowColor", "Low health color", OnBarColorChanged,
        "The bar color with almost no health left, with Bar color on By health."), barColor, BarColorIs("HEALTH"))
    Slider("backgroundAlpha", "Background opacity", 0, 1, 0.05,
        "How solid the dark background behind each bar is. Under 100% the world shows through.", OnLookChanged,
        FormatPercentageRounded)
    Header("Text")
    Dropdown("font", "Font", FONTS, OnLookChanged,
        "The font of the names, who they're attacking, the level and the health text. Blizzard's other fonts have no Korean or Chinese letters: with those languages the names keep Blizzard's font.")
    Slider("textSize", "Text size", 8, 18, 1, "The size of the names, who they're attacking and the level.",
        OnLookChanged)
    Dropdown("textOutline", "Text outline", OUTLINES, OnLookChanged,
        "An outline around the bars' texts, easier to read over bright colors.")

    Page("Debuffs and Buffs")
    Header("Debuffs and buffs")
    local debuffs = Checkbox("showDebuffs", "Show debuffs", AndRedraw(OnAurasChanged),
        "Shows debuffs on each enemy (as many as Debuffs shown) to the right of its bar, with the time left: yours, or everyone's (see Debuffs from).")
    Indent(Slider("maxDebuffs", "Debuffs shown", 1, MAX_DEBUFFS, 1, "How many debuffs each enemy shows at most.",
        OnDebuffCountChanged), debuffs, On("showDebuffs"))
    Indent(Dropdown("debuffsFrom", "Debuffs from", { { "MINE", "Only you" }, { "ANY", "Anyone" } }, OnAurasChanged,
        "Whose debuffs each frame shows: only yours, or everyone's (other players' debuffs too). Crowd control shows on its own while Show crowd control is on."),
        debuffs, On("showDebuffs"))
    Checkbox("showDispellable", "Show buffs you can dispel", OnAurasChanged,
        "Shows the enemy's buffs you or your group can dispel (enrages too), after your debuffs.")
    Header("Icons")
    Slider("iconSize", "Icon size", 0.5, 1.5, 0.05,
        "The size of the debuff and buff icons, against the bar's height (100% is as tall as the bar). Rows move apart for icons taller than the bar.",
        OnBarHeightChanged, FormatPercentageRounded)
    local timers = Checkbox("showTimer", "Show timers", AndRedraw(UpdateDebuffLook), "Shows the time left on each debuff and buff icon.")
    Indent(Slider("timerSize", "Timer size", 0.5, 1.5, 0.1, "The size of the time left on the icons.", UpdateDebuffLook,
        FormatPercentageRounded), timers, On("showTimer"))
    Checkbox("showSwipe", "Show cooldown swipe", UpdateDebuffLook,
        "Shows the dark sweep over each debuff and buff icon as its time runs out.")
    Header("Crowd control")
    local cc = Checkbox("showCC", "Show crowd control", AndRedraw(OnAurasChanged),
        "Shows crowd control from players and their pets on each enemy (sheep, saps, fears, stuns, ...) as a blue bar over its bar, like a cast bar, with the spell, its icon and the time left. With the next setting on, only crowd control that breaks on damage covers the bar; the rest shows as an icon left of it.")
    Indent(Checkbox("ccBreakableOnly", "Only breakable crowd control covers the bar", OnAurasChanged,
        "Only crowd control that breaks when the enemy takes damage (sheep, sap, fear, ...) covers its bar, so you know not to hit it. Other crowd control, like stuns, shows as an icon left of the bar, so you still see its health."),
        cc, On("showCC"))

    Page("Cast Bars")
    local casts = Checkbox("showCasts", "Show cast bars", AndRedraw(OnCastChanged),
        "Shows what each enemy is casting, like its nameplate's cast bar: yellow for a cast, green for a channel, gray with a shield when it can't be interrupted, red when it's interrupted.")
    local function UnderCasts(row) Indent(row, casts, On("showCasts")) end
    UnderCasts(Dropdown("castPosition", "Cast bar position", CAST_PLACES, OnCastChanged,
        "Where the cast bar goes: over the bar (it covers the name while the enemy casts), or under the bar (the bars move apart to make room). In the Target of target style, over the bar is right of the frame, under its icons."))
    UnderCasts(Slider("castHeight", "Cast bar height", MIN_CAST_HEIGHT, MAX_CAST_HEIGHT, 1,
        "The height of the cast bar under the bar (over the bar it's as tall as the bar).", OnCastChanged))
    UnderCasts(Checkbox("castText", "Show spell name", OnCastChanged, "Shows the spell's name on the cast bar."))
    UnderCasts(Checkbox("castIcon", "Show spell icon", OnCastChanged,
        "Shows the spell's icon at the left of the cast bar (Blizzard's shield instead when it can't be interrupted)."))
    UnderCasts(Checkbox("castFlash", "Flash interruptible casts", OnCastChanged,
        "Makes the cast bar glow while the enemy's cast can be interrupted."))
    UnderCasts(Checkbox("castOnlyInterruptible", "Only interruptible casts", OnCastChanged,
        "Shows only the casts that can be interrupted."))

    Page("Aggro")
    Dropdown("aggroStyle", "Aggro highlight", AGGRO_STYLES, OnAggroChanged,
        "How a bar shows that its enemy is attacking you (or isn't, with Highlight set to loose enemies). In the Target of target style the border, raid frame border, corner marks and side stripe are that frame's own glow, like Blizzard's.")
    Dropdown("aggroOn", "Highlight", { { "YOU", "Enemies attacking you" }, { "LOOSE", "Enemies not attacking you" },
        { "AUTO", "By your role" } }, OnAggroChanged,
        "Mark the enemies on you, or the loose ones (attacking someone else or no one) for a tank to pick up. By your role marks the loose ones while you're a tank (the tank role, or a tank stance or form) and the ones on you otherwise.")
    Swatch("highlightColor", "Highlight color", OnHighlightColorChanged, "The aggro highlight's color.")
    Slider("aggroSize", "Highlight thickness", MIN_AGGRO_SIZE, MAX_AGGRO_SIZE, 1,
        "How thick the border, corner marks and side stripe are.", OnAggroChanged)

    Page("Enemy Info")
    Checkbox("showTargetOf", "Show enemy's target", OnInfoChanged,
        "Shows who each enemy is attacking (its target), at the right end of its bar, in class colors.")
    Dropdown("healthText", "Health text", HEALTH_TEXTS, function()
        for _, slot in ipairs(byIndex) do PlaceName(slot) end -- the room it takes
        OnInfoChanged()
    end, "Shows each enemy's health like Blizzard's Status Text option: as numbers (health / max health), as a percentage, or both. On a bar it's before who it's attacking, and the name gets shorter for it; in the Target of target style it's on the health bar.")
    local lowGlow = Checkbox("lowHealthGlow", "Low health glow", AndRedraw(OnInfoChanged),
        "Makes an enemy's bar pulse red, like Blizzard's low health warning, while its health is under the Low health percent, so you see which ones are about to die.")
    Indent(Slider("lowHealth", "Low health", 0.05, 0.5, 0.05,
        "Under how much health an enemy's bar glows. Blizzard counts 20% as low health.", OnInfoChanged,
        FormatPercentageRounded), lowGlow, On("lowHealthGlow"))
    Checkbox("showFocus", "Show focus border", OnInfoChanged, "Gives your focus's bar a gold border.")
    Checkbox("showHover", "Show mouseover border", UpdateHover,
        "Gives the bar of the enemy under your mouse in the world the white target border, like Blizzard's nameplates do, so you see which enemy your mouseover keys will hit.")
    Checkbox("showClassification", "Show elite and rare icons", OnInfoChanged,
        "Shows Blizzard's icons before the name of elites (gold dragon), rare elites (silver dragon) and rares (star).")
    Checkbox("showLevel", "Show level", OnInfoChanged,
        "Shows each enemy's level before its name, in Blizzard's color for how hard it is for you. Bosses are ??.")
    local marker = Dropdown("markerPosition", "Raid marker", MARKER_PLACES, AndRedraw(OnMarkerChanged),
        "Where each bar shows its enemy's raid marker (skull, cross, ...).")
    Indent(Slider("markerSize", "Raid marker size", MIN_MARKER_SIZE, MAX_MARKER_SIZE, 1, "The size of the raid marker.",
        OnMarkerChanged), marker, function() return ns.db.markerPosition ~= "NONE" end)

    Page("Beta")
    Checkbox("castersFirst", "Casters move to the top (Beta)", nil,
        "An enemy that starts casting moves to the top of the list, so the casters are in one place. While your mouse is over the list it waits until the mouse leaves, so a bar doesn't move under your click. Every cast counts, also ones that can't be interrupted.")
    local ownList = Checkbox("castersOwnList", "Casters in their own list (Beta)", AndRedraw(Layout),
        "An enemy that casts goes to a list of its own, titled Casters, and stays there until it leaves the fight. While your mouse is over the lists it waits until the mouse leaves, so a bar doesn't move under your click.")
    Indent(Dropdown("castersPlace", "Casters list (Beta)", { { "NEXT", "Next to the list" }, { "MOVABLE", "Movable" } }, Layout,
        "Where the Casters list goes: next to the main list (it moves with it), or on a spot of its own you drag by its title."),
        ownList, On("castersOwnList"))
    Checkbox("hideMinor", "Hide minor enemies (Beta)", function()
        Refresh()
        UpdateAllClickAreas() -- (in a fight they wait for it to end)
    end, "Leaves minor enemies out of the list: the weak ones the game calls Minor in Options > Nameplates (totems aren't minor). They get no bar and keep their own nameplates.")
    Checkbox("threatWarning", "Threat warning (Beta)", OnAggroChanged,
        "A yellow mark (orange with a yellow highlight) one step before an enemy changes target: with Highlight on loose enemies, on enemies attacking you that someone is about to take; with Highlight on enemies attacking you, on enemies you're about to pull. It's drawn in the Aggro highlight's style.")
    local quest = Checkbox("questColor", "Color quest enemies (Beta)", AndRedraw(function()
        ForEachListed(UpdateLook)
        if ns.testing then ShowSamples() end
    end), "Colors the bars of enemies that are part of a quest you have in the quest colors (orange, neutral ones a lighter orange), with Bar color on Reaction or Class color.")
    -- Shown while Color quest enemies is on, grayed out with a Bar color that doesn't use them.
    Indent(Swatch("questHostileColor", "Quest enemy color (Beta)", OnBarColorChanged,
        "The bar color of hostile enemies that are part of a quest of yours, with Color quest enemies on.",
        BarColorIs("REACTION", "CLASS"), "barColor"), quest, On("questColor"))
    Indent(Swatch("questNeutralColor", "Neutral quest enemy color (Beta)", OnBarColorChanged,
        "The bar color of neutral enemies that are part of a quest of yours, with Color quest enemies on.",
        BarColorIs("REACTION", "CLASS"), "barColor"), quest, On("questColor"))
    -- No copy of Blizzard's Show Offscreen Nameplates checkbox: a CVar setting
    -- can be registered only once, and Blizzard's Nameplates page does it.

    -- The sub-pages come with it.
    Settings.RegisterAddOnCategory(main)
end

ns.RegisterSettings, ns.OnAggroChanged, ns.UpdateOffscreenRow = RegisterSettings, OnAggroChanged, UpdateOffscreenRow
