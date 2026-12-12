-- The settings window: /efk (or the button under Interface > AddOns).
-- The addon's own dark, soft look (no Blizzard templates in the window):
-- a dark panel with a thin dark edge and a soft shadow, tabs on the left,
-- two columns of settings on the right, and a help line at the bottom that
-- explains the setting under the mouse. Every change shows at once, also on
-- the /efkc config mode samples. (1.14.2 has no Settings.* API: this replaces the
-- 12.x version's Blizzard pages.)
--
-- Sections: What a change updates, Look, Widgets, The pages, The window.

local _, ns = ...

local defaults, byIndex, FLAT = ns.defaults, ns.byIndex, ns.FLAT
local AGGRO_STYLES, BAR_COLORS, BAR_TEXTURES = ns.AGGRO_STYLES, ns.BAR_COLORS, ns.BAR_TEXTURES
local CAST_PLACES, FONTS, HEALTH_TEXTS = ns.CAST_PLACES, ns.FONTS, ns.HEALTH_TEXTS
local MARKER_PLACES, OUTLINES, SOUNDS = ns.MARKER_PLACES, ns.OUTLINES, ns.SOUNDS
local MAX_DEBUFFS, COLORS, ColorRGB = ns.MAX_DEBUFFS, ns.COLORS, ns.ColorRGB
local UpdateScale, UpdateRole, StyleAggro = ns.UpdateScale, ns.UpdateRole, ns.StyleAggro
local ForEachListed, Layout, Refresh = ns.ForEachListed, ns.Layout, ns.Refresh
local UpdateHover, UpdateSlot, SoundKit = ns.UpdateHover, ns.UpdateSlot, ns.SoundKit
local UpdateLook, UpdateThreat, NewGlow = ns.UpdateLook, ns.UpdateThreat, ns.NewGlow
if not (ns.UpdateSize and UpdateSlot and NewGlow) then return end -- (a file before this one didn't load)

---------------------------------------------------------------------------
-- What a change updates
---------------------------------------------------------------------------

-- Everything: sizes, fonts, places, then each listed enemy's frame again.
-- (Settings change rarely, so one full pass is simpler than one per setting.)
local function ApplyAll()
    UpdateRole()
    for _, slot in ipairs(byIndex) do StyleAggro(slot) end
    ns.UpdateSize() -- (also the Test samples and the layout)
    ForEachListed(UpdateSlot)
    UpdateHover()
end

-- Who's listed can change.
local function ApplyListed()
    Refresh()
    ApplyAll()
end

-- A color: a picker sends every step of a drag, so only colors are redone.
local function ApplyColor()
    for _, slot in ipairs(byIndex) do StyleAggro(slot) end
    ForEachListed(UpdateLook)
    ForEachListed(UpdateThreat)
    if ns.testing and ns.ShowSamples then ns.ShowSamples() end
end

local function ApplyScale()
    UpdateScale()
    Layout() -- (each battleground's own size is kept when you switch: UseBGScale)
end

---------------------------------------------------------------------------
-- Look
---------------------------------------------------------------------------

local MEDIA = "Interface\\AddOns\\EnemyFramesKronos\\media\\"
local WIDTH, HEIGHT, SIDEBAR, HEADER, FOOTER = 620, 452, 138, 44, 40
local PAD, COLUMN_GAP = 18, 26
local COLUMN = math.floor((WIDTH - SIDEBAR - 2 * PAD - COLUMN_GAP) / 2)
local LOOK = {
    panel = { 0.055, 0.055, 0.065, 0.97 },
    sidebar = { 0.035, 0.035, 0.042, 1 },
    edge = { 0, 0, 0, 1 },
    field = { 0.11, 0.11, 0.13, 1 },
    fieldHover = { 0.16, 0.16, 0.19, 1 },
    text = { 0.88, 0.88, 0.9 },
    bright = { 1, 1, 1 },
    muted = { 0.52, 0.52, 0.57 },
    accent = { 1, 0.74, 0.28 },
    knob = { 0.93, 0.93, 0.95 },
}
local PX = 1 -- one screen pixel in the window's units (Build)

local function Fill(frame, color, layer, sublevel)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    texture:SetTexture(FLAT)
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    return texture
end

-- A flat fill inside a thin dark edge (one pixel, like Kui's).
local function Framed(frame, color, sublevel)
    local edge = Fill(frame, LOOK.edge, "BACKGROUND", (sublevel or 0))
    edge:SetAllPoints()
    local fill = Fill(frame, color, "BACKGROUND", (sublevel or 0) + 1)
    fill:SetPoint("TOPLEFT", PX, -PX)
    fill:SetPoint("BOTTOMRIGHT", -PX, PX)
    return fill, edge
end

local function Text(parent, fontObject, color, size)
    local text = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    if size then
        local file, _, flags = text:GetFont()
        text:SetFont(file, size, flags)
    end
    color = color or LOOK.text
    text:SetTextColor(color[1], color[2], color[3])
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function Color(region, color, a)
    if region.SetTextColor then
        region:SetTextColor(color[1], color[2], color[3], a or 1)
    else
        region:SetVertexColor(color[1], color[2], color[3], a or color[4] or 1)
    end
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------

local widgets = {} -- every setting's widget: refreshed after any change
local window -- (The window, BuildWindow)
local Help -- (The window) shows a setting's help line, or the default one

-- After a change: every widget shows its value and whether it can be used.
local function RefreshAll()
    for _, widget in ipairs(widgets) do widget:Refresh() end
    if ns.RefreshPresetButton then ns.RefreshPresetButton() end -- (the config mode bar's)
end

-- A click's sound, if this client has it.
local function Click(name)
    local kit = SOUNDKIT and SOUNDKIT[name]
    if kit then PlaySound(kit) end
end

local function Changed(widget)
    if widget.apply then widget.apply() end
    RefreshAll()
end

-- A row's shared part: mouse-over help, and a predicate graying it out
-- (or hiding it, with hide) while it can't be used.
local function Row(parent, spec, height)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(COLUMN, height)
    row.key, row.tip, row.when, row.hide = spec.key, spec.tip, spec.when, spec.hide
    row.apply = spec.apply or ApplyAll
    -- Click and hold anywhere to drag the window (a click still clicks).
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function() if window then window:StartMoving() end end)
    row:SetScript("OnDragStop", function() if window then window:StopMovingOrSizing() end end)
    row:SetScript("OnEnter", function(self)
        if self.OnHover then self:OnHover(true) end
        Help(self.tip)
    end)
    row:SetScript("OnLeave", function(self)
        if self.OnHover then self:OnHover(false) end
        Help(nil)
    end)
    widgets[#widgets + 1] = row
    return row
end

local function Usable(row)
    return not row.when or row.when()
end

local function ShowUsable(row, usable)
    if row.hide then
        row:SetShown(usable)
    else
        row:SetAlpha(usable and 1 or 0.35)
    end
    row:EnableMouse(usable)
    if row.control then row.control:EnableMouse(usable) end
end

-- A section title in the accent color, with a line under it that fades out.
local function NewHeader(parent, text)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(COLUMN, 24)
    local label = Text(frame, "GameFontNormal", LOOK.accent, 12)
    label:SetPoint("BOTTOMLEFT", 0, 7)
    label:SetText(text)
    local line = Fill(frame, LOOK.accent, "ARTWORK")
    line:SetHeight(PX)
    line:SetPoint("BOTTOMLEFT", 0, 2)
    line:SetPoint("BOTTOMRIGHT", 0, 2)
    if line.SetGradientAlpha then
        local a = LOOK.accent
        line:SetGradientAlpha("HORIZONTAL", a[1], a[2], a[3], 0.55, a[1], a[2], a[3], 0)
    else
        line:SetAlpha(0.3)
    end
    return frame
end

local function NewCheckbox(parent, spec)
    local row = Row(parent, spec, 22)
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(14, 14)
    box:SetPoint("LEFT", 1, 0)
    local fill = Framed(box, LOOK.field)
    local glow = NewGlow(box, box, LOOK.accent[1], LOOK.accent[2], LOOK.accent[3], 0.4, 5, true)
    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetTexture(MEDIA .. "ui_check")
    check:SetSize(16, 16)
    check:SetPoint("CENTER", 1, 0)
    Color(check, LOOK.accent)
    local label = Text(row, "GameFontHighlight", LOOK.text, 12)
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetPoint("RIGHT", row, "RIGHT")
    label:SetText(spec.label)
    function row:OnHover(on)
        Color(label, on and LOOK.bright or LOOK.text)
        Color(fill, on and LOOK.fieldHover or LOOK.field)
    end
    function row:Refresh()
        local on = ns.db[self.key] and true or false
        check:SetShown(on)
        glow:SetShown(on)
        ShowUsable(self, Usable(self))
    end
    row:SetScript("OnClick", function(self)
        ns.db[self.key] = not ns.db[self.key]
        Click(ns.db[self.key] and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
        Changed(self)
    end)
    return row
end

local function Percent(value) return ("%d%%"):format(math.floor(value * 100 + 0.5)) end
local function Whole(value) return ("%d"):format(math.floor(value + 0.5)) end

-- A thin track with the part up to the knob in the accent color; the knob
-- gets a soft glow under the mouse. The mouse wheel moves it a step.
local function NewSlider(parent, spec)
    local row = Row(parent, spec, 40)
    local format = spec.format or Whole
    local label = Text(row, "GameFontHighlight", LOOK.text, 12)
    label:SetPoint("TOPLEFT", 1, -2)
    label:SetText(spec.label)
    local value = Text(row, "GameFontHighlight", LOOK.accent, 12)
    value:SetPoint("TOPRIGHT", -1, -2)
    value:SetJustifyH("RIGHT")
    local slider = CreateFrame("Slider", nil, row)
    row.control = slider
    slider:SetOrientation("HORIZONTAL")
    slider:SetPoint("BOTTOMLEFT", 0, 2)
    slider:SetPoint("BOTTOMRIGHT", 0, 2)
    slider:SetHeight(16)
    slider:SetMinMaxValues(spec.min, spec.max)
    slider:SetValueStep(spec.step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:SetHitRectInsets(0, 0, -4, -4)
    local track = CreateFrame("Frame", nil, slider)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetHeight(5)
    track:SetFrameLevel(slider:GetFrameLevel())
    Framed(track, LOOK.field)
    slider:SetThumbTexture(MEDIA .. "ui_knob")
    local knob = slider:GetThumbTexture()
    knob:SetSize(12, 12)
    knob:SetDrawLayer("OVERLAY", 2)
    Color(knob, LOOK.knob)
    local halo = slider:CreateTexture(nil, "OVERLAY", nil, 1)
    halo:SetTexture(MEDIA .. "ui_knob")
    halo:SetSize(22, 22)
    halo:SetPoint("CENTER", knob, "CENTER")
    Color(halo, LOOK.accent, 0.22)
    halo:Hide()
    local filled = track:CreateTexture(nil, "ARTWORK")
    filled:SetTexture(FLAT)
    Color(filled, LOOK.accent, 0.85)
    filled:SetPoint("TOPLEFT", PX, -PX)
    filled:SetPoint("BOTTOM", 0, PX)
    filled:SetPoint("RIGHT", knob, "CENTER")
    local refreshing = false
    local function Snap(v)
        v = spec.min + math.floor((v - spec.min) / spec.step + 0.5) * spec.step
        v = tonumber(("%.4f"):format(v)) -- (no 0.15000000000000002)
        return math.max(spec.min, math.min(spec.max, v))
    end
    slider:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        value:SetText(format(v))
        if refreshing or ns.db[row.key] == v then return end
        ns.db[row.key] = v
        Changed(row)
    end)
    local function Hover(on)
        halo:SetShown(on)
        Color(label, on and LOOK.bright or LOOK.text)
    end
    row.OnHover = function(_, on) Hover(on) end
    slider:SetScript("OnEnter", function() Hover(true) Help(row.tip) end)
    slider:SetScript("OnLeave", function() Hover(false) Help(nil) end)
    slider:EnableMouseWheel(true)
    slider:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(Snap(self:GetValue() + delta * spec.step))
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        slider:SetValue(Snap(slider:GetValue() + delta * spec.step))
    end)
    function row:Refresh()
        refreshing = true
        local v = ns.db[self.key]
        slider:SetValue(v)
        value:SetText(format(v))
        refreshing = false
        ShowUsable(self, Usable(self))
    end
    return row
end

-- The list a dropdown opens: one for all, over everything, closed by a click
-- anywhere else.
local menu
local function CloseMenu()
    if menu then
        menu:Hide()
        menu.catcher:Hide()
    end
end

local function OpenMenu(field, choices, current, onPick)
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Framed(menu, LOOK.panel)
        local shadow = NewGlow(menu, menu, 0, 0, 0, 0.55, 10, true)
        shadow:SetFrameLevel(menu:GetFrameLevel())
        menu.rows = {}
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetFrameStrata("FULLSCREEN") -- (under the menu)
        catcher:SetAllPoints(UIParent)
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", CloseMenu)
        catcher:Hide()
        menu.catcher = catcher
        menu:Hide()
    end
    local ROW = 20
    for i, choice in ipairs(choices) do
        local item = menu.rows[i]
        if not item then
            item = CreateFrame("Button", nil, menu)
            item:SetHeight(ROW)
            local hover = Fill(item, { 1, 1, 1, 0.06 }, "ARTWORK")
            hover:SetAllPoints()
            hover:Hide()
            item.hover = hover
            item.label = Text(item, "GameFontHighlight", LOOK.text, 12)
            item.label:SetPoint("LEFT", 22, 0)
            item.label:SetPoint("RIGHT", -8, 0)
            item.check = item:CreateTexture(nil, "OVERLAY")
            item.check:SetTexture(MEDIA .. "ui_check")
            item.check:SetSize(14, 14)
            item.check:SetPoint("LEFT", 5, 0)
            Color(item.check, LOOK.accent)
            item:SetScript("OnEnter", function(self) self.hover:Show() end)
            item:SetScript("OnLeave", function(self) self.hover:Hide() end)
            menu.rows[i] = item
        end
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", PX, -PX - (i - 1) * ROW - 3)
        item:SetPoint("RIGHT", -PX, 0)
        item.label:SetText(choice[2])
        local picked = choice[1] == current
        item.check:SetShown(picked)
        Color(item.label, picked and LOOK.accent or LOOK.text)
        item:SetScript("OnClick", function()
            CloseMenu()
            Click("IG_MAINMENU_OPTION_CHECKBOX_ON")
            onPick(choice[1])
        end)
        item:Show()
    end
    for i = #choices + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetScale(field:GetEffectiveScale() / UIParent:GetEffectiveScale())
    menu:SetSize(field:GetWidth(), #choices * ROW + 2 * PX + 6)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", field, "BOTTOMLEFT", 0, -2)
    menu.catcher:Show()
    menu:Show()
    menu:Raise()
end

local function ChoiceLabel(choices, key)
    for _, choice in ipairs(choices) do
        if choice[1] == key then return choice[2] end
    end
    return choices[1][2]
end

local function NewDropdown(parent, spec)
    local row = Row(parent, spec, 42)
    local label = Text(row, "GameFontHighlight", LOOK.text, 12)
    label:SetPoint("TOPLEFT", 1, -2)
    label:SetText(spec.label)
    local field = CreateFrame("Button", nil, row)
    row.control = field
    field:SetPoint("BOTTOMLEFT", 0, 1)
    field:SetPoint("BOTTOMRIGHT", 0, 1)
    field:SetHeight(21)
    local fill = Framed(field, LOOK.field)
    local shown = Text(field, "GameFontHighlight", LOOK.text, 12)
    shown:SetPoint("LEFT", 8, 0)
    shown:SetPoint("RIGHT", -22, 0)
    local arrow = field:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture(MEDIA .. "ui_arrow")
    arrow:SetSize(14, 14)
    arrow:SetPoint("RIGHT", -5, 0)
    Color(arrow, LOOK.muted)
    local function Hover(on)
        Color(fill, on and LOOK.fieldHover or LOOK.field)
        Color(arrow, on and LOOK.accent or LOOK.muted)
        Color(label, on and LOOK.bright or LOOK.text)
    end
    row.OnHover = function(_, on) Hover(on) end
    field:SetScript("OnEnter", function() Hover(true) Help(row.tip) end)
    field:SetScript("OnLeave", function() Hover(false) Help(nil) end)
    -- spec.get and spec.set: a value that isn't one setting (Preset); get
    -- returns nil for none of the choices.
    local function Get() if spec.get then return spec.get() end return ns.db[row.key] end
    local function Pick(key)
        if Get() == key then return end
        if spec.set then spec.set(key) else ns.db[row.key] = key end
        Changed(row)
    end
    field:SetScript("OnClick", function()
        if menu and menu:IsShown() then
            CloseMenu()
        else
            OpenMenu(field, spec.choices, Get(), Pick)
        end
    end)
    row:SetScript("OnClick", function() field:Click() end)
    function row:Refresh()
        local value = Get()
        shown:SetText(value == nil and (spec.none or "") or ChoiceLabel(spec.choices, value))
        ShowUsable(self, Usable(self))
    end
    return row
end

-- A color square and its name; a click opens Blizzard's color picker
-- (Cancel puts the old color back). Saved as AARRGGBB, as before.
local function NewSwatch(parent, spec)
    local row = Row(parent, spec, 22)
    row.apply = spec.apply or ApplyColor
    local square = CreateFrame("Frame", nil, row)
    square:SetSize(14, 14)
    square:SetPoint("LEFT", 1, 0)
    local color = Framed(square, { 1, 1, 1, 1 })
    local label = Text(row, "GameFontHighlight", LOOK.text, 12)
    label:SetPoint("LEFT", square, "RIGHT", 8, 0)
    label:SetPoint("RIGHT", row, "RIGHT")
    label:SetText(spec.label)
    function row:OnHover(on) Color(label, on and LOOK.bright or LOOK.text) end
    local function Set(r, g, b)
        ns.db[row.key] = ("ff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5),
            math.floor(b * 255 + 0.5))
        Changed(row)
    end
    row:SetScript("OnClick", function()
        local r, g, b = ColorRGB(row.key)
        OpenColorPicker({ r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = function() Set(ColorPickerFrame:GetColorRGB()) end,
            cancelFunc = function(old) Set(old.r, old.g, old.b) end })
    end)
    function row:Refresh()
        color:SetVertexColor(ColorRGB(self.key))
        ShowUsable(self, Usable(self))
    end
    return row
end

---------------------------------------------------------------------------
-- The pages
---------------------------------------------------------------------------

local function On(key) return function() return ns.db[key] end end
local function Is(key, ...)
    local values = { ... }
    return function()
        for _, v in ipairs(values) do
            if ns.db[key] == v then return true end
        end
        return false
    end
end
local function Both(a, b) return function() return a() and b() end end

-- The Battleground page: only while the battleground frames are the ones
-- being set up (in a battleground, or config mode's Battleground state).
local function BG() return ns.bgProfile end
local BG_TIP = " Pick Battleground on the config bar (/efkc) to set it up."

-- Class color on: Bar and Name and bar color the bars by class (Bar color:
-- Class colors); Name leaves the bars hostile red.
-- Layout presets (Core.lua PRESETS): the one the settings match, or nil
-- (Custom). The cast bar's height only counts when it's under the bar.
local PRESET_CHOICES = {}
for i, preset in ipairs(ns.PRESETS) do PRESET_CHOICES[i] = { preset[1], preset[2] } end
local function Matches(values)
    for _, key in ipairs(ns.PRESET_KEYS) do
        local mine, wanted = ns.db[key], values[key]
        if not (key == "castHeight" and values.castPosition ~= "BELOW") then
            if type(wanted) == "number" then
                if type(mine) ~= "number" or math.abs(mine - wanted) > 0.001 then return false end
            elseif mine ~= wanted then
                return false
            end
        end
    end
    return true
end
local function CurrentPreset()
    for _, preset in ipairs(ns.PRESETS) do
        if Matches(preset[3]) then return preset[1] end
    end
end
local function UsePreset(key)
    for _, preset in ipairs(ns.PRESETS) do
        if preset[1] == key then
            for setting, value in pairs(preset[3]) do ns.db[setting] = value end
        end
    end
end
ns.CurrentPreset, ns.PRESET_CHOICES = CurrentPreset, PRESET_CHOICES

local function ApplyClassColor()
    local onBar = ns.db.bgClassColor ~= "NAME"
    if onBar then
        ns.db.barColor = "CLASS"
    elseif ns.db.barColor == "CLASS" then
        ns.db.barColor = "REACTION"
    end
    ApplyListed()
end

-- Preview size: the made-up team in config mode.
local function ApplyPreview()
    if ns.testing and ns.SetConfigState then ns.SetConfigState("BG", ns.db.bgPreview) end
    ApplyAll()
end

-- Each page: a name and two columns of { kind, spec }. A swatch with "at"
-- shares its place with the swatches other choices show (only one set shows).
local PAGES = {
    { "General", {
        { "header", "When it shows" },
        { "check", { key = "showIdle", label = "Enemies not in combat", apply = ApplyListed,
            tip = "Also lists enemies around you that aren't fighting yet, faded. Your target is listed either way." } },
        { "check", { key = "groupCombatOnly", label = "Only while my group fights", apply = ApplyListed,
            tip = "Shows the frames only while you or someone in your group is in combat." } },
        { "check", { key = "instancesOnly", label = "Only in dungeons and raids", apply = ApplyListed,
            tip = "No frames outside dungeons and raids. The test samples still work." } },
    }, {
        { "header", "Sound" },
        { "check", { key = "joinSound", label = "Sound when an enemy joins", apply = RefreshAll,
            tip = "Plays a sound when a new enemy joins your fight (once for a pull of several)." } },
        { "dropdown", { key = "joinSoundKit", label = "Sound", choices = SOUNDS, when = On("joinSound"),
            apply = function() PlaySound(SoundKit()) end, tip = "The sound that plays. You hear it when you pick it." } },
    } },
    { "Layout", {
        { "header", "Preset" },
        { "dropdown", { label = "Preset", choices = PRESET_CHOICES, get = CurrentPreset, set = UsePreset, none = "Custom",
            tip = "A ready layout: bar height, text size, second line, spacing, cast bar and debuff icon size. Colors, auras and the rest stay as they are." } },
        { "header", "Size" },
        { "slider", { key = "frameScale", label = "Scale", min = 0.5, max = 2, step = 0.05, format = Percent,
            apply = ApplyScale, tip = "The size of the whole list and everything on it. Bar width stays 150." } },
        { "slider", { key = "barHeight", label = "Bar height", min = 14, max = 40, step = 1,
            tip = "The height of each bar. The debuff icons grow with it." } },
        { "header", "Title" },
        { "check", { key = "showTitle", label = "Show title", tip = "The \"Enemy\" title over the list. It still shows during the test, so you can drag the list." } },
        { "check", { key = "showCount", label = "Show enemy count", tip = "The number of listed enemies in the title, like \"Enemy (5)\"." } },
        { "check", { key = "lockPosition", label = "Lock position", apply = RefreshAll,
            tip = "Dragging the title doesn't move the list." } },
    }, {
        { "header", "Arrangement" },
        { "slider", { key = "maxBars", label = "Max bars", min = 1, max = 40, step = 1, apply = ApplyListed,
            tip = "At most this many enemies, the closest ones. Battlegrounds always show every enemy player." } },
        { "slider", { key = "rows", label = "Bars per column", min = 1, max = 10, step = 1,
            tip = "How many bars go down a column before a new column starts." } },
        { "slider", { key = "spacing", label = "Spacing", min = 0, max = 10, step = 1, tip = "The gap between bars." } },
        { "dropdown", { key = "rowGrowth", label = "Bars grow", choices = { { "DOWN", "Down" }, { "UP", "Up" } },
            tip = "Which way new bars go. With Up the title is at the bottom." } },
        { "dropdown", { key = "columnGrowth", label = "Columns grow", choices = { { "RIGHT", "Right" }, { "LEFT", "Left" } },
            tip = "Which way new columns go." } },
    } },
    { "Look", {
        { "header", "Bars" },
        { "dropdown", { key = "barTexture", label = "Bar texture", choices = BAR_TEXTURES,
            tip = "The health bar's texture: Blizzard's raid frame fill, flat, the classic unit frame bar, or the skill bar." } },
        { "dropdown", { key = "barColor", label = "Bar color", choices = BAR_COLORS,
            tip = "Color by hostile or neutral, class colors for enemy players, by health, or one color of your own." } },
        { "swatch", { key = "barCustomColor", label = "Bar color", at = 1, hide = true, when = Is("barColor", "CUSTOM"),
            tip = "The color of every bar." } },
        { "swatch", { key = "hostileColor", label = "Hostile", at = 1, hide = true, when = Is("barColor", "REACTION", "CLASS"),
            tip = "Hostile enemies (and monsters, with class colors)." } },
        { "swatch", { key = "neutralColor", label = "Neutral", at = 2, hide = true, when = Is("barColor", "REACTION", "CLASS"),
            tip = "Neutral enemies: the ones that don't attack first." } },
        { "swatch", { key = "healthFullColor", label = "Full health", at = 1, hide = true, when = Is("barColor", "HEALTH"),
            tip = "The color at full health. It turns into the half health color as health goes down." } },
        { "swatch", { key = "healthHalfColor", label = "Half health", at = 2, hide = true, when = Is("barColor", "HEALTH"),
            tip = "The color at half health." } },
        { "swatch", { key = "healthLowColor", label = "Low health", at = 3, hide = true, when = Is("barColor", "HEALTH"),
            tip = "The color with almost no health left." } },
        { "slider", { key = "backgroundAlpha", label = "Background opacity", min = 0, max = 1, step = 0.05, format = Percent,
            tip = "How solid the dark background behind each bar is." } },
    }, {
        { "header", "Text" },
        { "dropdown", { key = "font", label = "Font", choices = FONTS,
            tip = "The font on the bars. Korean and Chinese clients keep Blizzard's font." } },
        { "slider", { key = "textSize", label = "Text size", min = 8, max = 18, step = 1,
            tip = "The size of the names, who they attack and the level." } },
        { "dropdown", { key = "textOutline", label = "Text outline", choices = OUTLINES,
            tip = "An outline around the text: easier to read over bright colors." } },
    } },
    { "Cast bars", {
        { "header", "Cast bars" },
        { "check", { key = "showCasts", label = "Show cast bars",
            tip = "What each enemy casts: yellow for a cast, green for a channel, gray when it can't be interrupted, red when it's interrupted." } },
        { "dropdown", { key = "castPosition", label = "Position", choices = CAST_PLACES, when = On("showCasts"),
            tip = "Over the bar (covers the name while it casts), behind the bar (shows through the health bar while it casts), or under the bar (the bars move apart to make room)." } },
        { "slider", { key = "castSeeThrough", label = "Health see-through", min = 0, max = 0.9, step = 0.05,
            format = Percent, when = Both(On("showCasts"), Is("castPosition", "BEHIND")),
            tip = "How much of the cast shows through the health bar while it casts behind the bar." } },
        { "slider", { key = "castHeight", label = "Height under the bar", min = 8, max = 30, step = 1,
            when = Both(On("showCasts"), Is("castPosition", "BELOW")),
            tip = "The cast bar's height when it's under the bar. Over the bar it's as tall as the bar." } },
    }, {
        { "header", "On the cast bar" },
        { "check", { key = "castText", label = "Spell name", when = On("showCasts"), tip = "The spell's name on the cast bar." } },
        { "check", { key = "castIcon", label = "Spell icon", when = On("showCasts"),
            tip = "The spell's icon at the left of the cast bar (a shield when it can't be interrupted)." } },
        { "check", { key = "castFlash", label = "Glow when interruptible", when = On("showCasts"),
            tip = "The cast bar glows while the cast can be interrupted." } },
        { "check", { key = "castOnlyInterruptible", label = "Only interruptible casts", when = On("showCasts"),
            tip = "Shows only the casts you can interrupt." } },
    } },
    { "Auras", {
        { "header", "Debuffs" },
        { "check", { key = "showDebuffs", label = "Show debuffs", tip = "Debuffs right of each bar, with the time left." } },
        { "dropdown", { key = "debuffsFrom", label = "Debuffs from", choices = { { "MINE", "Only me" }, { "ANY", "Anyone" } },
            when = On("showDebuffs"), tip = "Only your debuffs, or everyone's." } },
        { "slider", { key = "maxDebuffs", label = "Debuffs shown", min = 1, max = MAX_DEBUFFS, step = 1, when = On("showDebuffs"),
            tip = "How many debuffs each enemy shows at most." } },
        { "check", { key = "showDispellable", label = "Buffs I can dispel",
            tip = "The enemy's buffs you or your group can dispel (enrages too), after the debuffs, with a soft glow in the dispel type's color." } },
        { "header", "Crowd control" },
        { "check", { key = "showCC", label = "Show crowd control",
            tip = "Sheep, sap, fear, stuns...: a blue bar over the enemy's bar, like a cast bar, with the spell and time left." } },
        { "check", { key = "ccBreakableOnly", label = "Only breakable covers the bar", when = On("showCC"),
            tip = "Only crowd control that breaks on damage covers the bar, so you know not to hit it. Stuns and the like show as an icon left of the bar." } },
    }, {
        { "header", "Icons" },
        { "slider", { key = "iconSize", label = "Icon size", min = 0.5, max = 1.5, step = 0.05, format = Percent,
            tip = "The icons against the bar's height (100% is as tall as the bar)." } },
        { "check", { key = "showSwipe", label = "Clock", tip = "A thin light ring runs out round each icon's edge in its last 10 seconds." } },
        { "dropdown", { key = "timerText", label = "Timer numbers",
            choices = { { "OFF", "Off" }, { "ON", "On icon" }, { "BESIDE", "Beside icon" } },
            tip = "The time left in numbers: off (the clock, plus a small red number in the last 3 seconds), on each icon, or beside it." } },
        { "slider", { key = "timerSize", label = "Timer size", min = 0.5, max = 1.5, step = 0.1, format = Percent,
            when = Is("timerText", "ON", "BESIDE"), tip = "The size of the timer numbers." } },
    } },
    { "Aggro & glows", {
        { "header", "Aggro" },
        { "dropdown", { key = "aggroStyle", label = "Aggro highlight", choices = AGGRO_STYLES,
            tip = "How a bar shows its enemy is attacking you. Soft glow is the default." } },
        { "dropdown", { key = "aggroOn", label = "Highlight", choices = { { "YOU", "Enemies attacking me" },
            { "LOOSE", "Enemies not attacking me" }, { "AUTO", "By my role" } },
            tip = "Mark the enemies on you, or the loose ones for a tank to pick up. By my role: loose ones while you're in a tank stance or form." } },
        { "swatch", { key = "highlightColor", label = "Highlight color", tip = "The aggro highlight's color." } },
        { "slider", { key = "aggroSize", label = "Thickness", min = 1, max = 3, step = 1,
            when = Is("aggroStyle", "BORDER", "CORNERS", "STRIPE"),
            tip = "How thick the border, corner marks and side stripe are." } },
    }, {
        { "header", "Glows" },
        { "check", { key = "showHover", label = "Mouseover glow",
            tip = "The bar of the enemy under your mouse in the world gets the white glow." } },
        { "check", { key = "showFocus", label = "Focus glow", tip = "Your focus's bar gets the gold glow." } },
        { "check", { key = "lowHealthGlow", label = "Low health pulse",
            tip = "An enemy's bar pulses red while its health is under the Low health value." } },
        { "slider", { key = "lowHealth", label = "Low health", min = 0.05, max = 0.5, step = 0.05, format = Percent,
            when = On("lowHealthGlow"), tip = "Under how much health a bar pulses. Blizzard counts 20% as low." } },
    } },
    { "Battleground", {
        { "header", "Battleground frames" },
        { "dropdown", { key = "bgArrange", label = "Arrangement", when = BG, apply = ApplyListed,
            choices = { { "AUTO", "One list, two in Alterac Valley" }, { "ONE", "Always one list" }, { "TWO", "Always two lists" } },
            tip = "One list of enemy players, or two lists side by side with their debuffs on the outer sides. The first choice uses two lists only for more than 20 players." .. BG_TIP } },
        { "dropdown", { key = "bgSort", label = "Sort by", when = BG, apply = ApplyListed,
            choices = { { "CLASS", "Class" }, { "NAME", "Name" }, { "HEALTH", "Lowest health first" }, { "JOIN", "Order they joined" } },
            tip = "The order of the enemy players. With Lowest health first, players out of sight go last." .. BG_TIP } },
        { "dropdown", { key = "bgOutOfSight", label = "Out-of-sight players", when = BG, apply = ApplyListed,
            choices = { { "DIM", "Dimmed" }, { "HIDE", "Hidden" } },
            tip = "Enemy players without a nameplate near you: a dimmed bar that keeps their place, or no bar." .. BG_TIP } },
        { "dropdown", { key = "bgClassColor", label = "Class color on", when = BG, apply = ApplyClassColor,
            choices = { { "NAME", "Name" }, { "BAR", "Bar" }, { "BOTH", "Name and bar" } },
            tip = "Where the enemy player's class color shows." .. BG_TIP } },
    }, {
        { "header", "Bars" },
        { "slider", { key = "barHeight", label = "Bar height", min = 14, max = 40, step = 1, when = BG,
            tip = "The height of each battleground bar." .. BG_TIP } },
        { "check", { key = "showCasts", label = "Cast bars", when = BG, tip = "Enemy players' casts on their bars." .. BG_TIP } },
        { "check", { key = "showDebuffs", label = "Debuffs", when = BG, tip = "Debuff icons beside the bars." .. BG_TIP } },
        { "header", "Preview" },
        { "dropdown", { key = "bgPreview", label = "Preview team", when = BG, apply = ApplyPreview,
            choices = { { 10, "Warsong Gulch (10)" }, { 15, "Arathi Basin (15)" }, { 40, "Alterac Valley (40)" } },
            tip = "How many made-up enemy players config mode shows." .. BG_TIP } },
        { "header", "Players in queue" },
        { "queue", { tip = "How many Alliance and Horde players wait in each battleground's queue, from the server (.qi). Refreshed every 30 seconds while shown, never in a battleground or a fight." } },
    } },
    { "Enemy info", {
        { "header", "On the bar" },
        { "check", { key = "showInfo", label = "Second line",
            tip = "A line under the name: level, creature type, class and health." } },
        { "check", { key = "showTargetOf", label = "Enemy's target",
            tip = "Who each enemy is attacking, at the right end of its bar (crossed swords when it's you)." } },
        { "check", { key = "showClassification", label = "Elite and rare icons", tip = "The dragon icon before the name of elites and rares." } },
        { "check", { key = "showLevel", label = "Level before the name",
            tip = "The level before the name, in its difficulty color. The second line shows it too." } },
        { "dropdown", { key = "healthText", label = "Health text", choices = HEALTH_TEXTS,
            tip = "Health on the name line: numbers, percent or both. The second line shows health too." } },
    }, {
        { "header", "Raid marker" },
        { "dropdown", { key = "markerPosition", label = "Raid marker", choices = MARKER_PLACES,
            tip = "Where each bar shows its enemy's raid marker (skull, cross, ...)." } },
        { "slider", { key = "markerSize", label = "Marker size", min = 10, max = 40, step = 1,
            when = function() return ns.db.markerPosition ~= "NONE" end, tip = "The size of the raid marker." } },
    } },
}

-- The PvP queue (Queue.lua): one line per battleground, its name and how
-- many of each faction wait. Asks the server only while shown.
local QUEUE_LINE = 18
local function NewQueue(parent, spec)
    local row = Row(parent, spec, #ns.QUEUE_BGS * QUEUE_LINE)
    local counts = {}
    for i, key in ipairs(ns.QUEUE_BGS) do
        local name = Text(row, "GameFontHighlight", LOOK.text, 12)
        name:SetPoint("TOPLEFT", 0, -(i - 1) * QUEUE_LINE - 3)
        name:SetText(ns.QUEUE_NAMES[key])
        local count = Text(row, "GameFontHighlight", LOOK.text, 12)
        count:SetPoint("TOPRIGHT", 0, -(i - 1) * QUEUE_LINE - 3)
        count:SetJustifyH("RIGHT")
        counts[key] = count
    end
    function row:Refresh()
        for key, count in pairs(counts) do count:SetText(ns.QueueCounts(key)) end
    end
    row:SetScript("OnShow", function() ns.QueueWatch(row, function() row:Refresh() end) end)
    row:SetScript("OnHide", function() ns.QueueWatch(row, nil) end)
    return row
end

local MAKERS = { check = NewCheckbox, slider = NewSlider, dropdown = NewDropdown, swatch = NewSwatch, queue = NewQueue }
local HEIGHTS = { header = 24, check = 22, slider = 40, dropdown = 42, swatch = 22, queue = 3 * QUEUE_LINE }
local ROW_GAP = 4

-- A page's two columns; returns the page and the keys on it (for Defaults).
local function BuildPage(parent, columns)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page:Hide()
    local keys = {}
    for c, column in ipairs(columns) do
        local x, y, swatchTop = (c - 1) * (COLUMN + COLUMN_GAP), 0, nil
        for i, item in ipairs(column) do
            local kind, spec = item[1], item[2]
            local widget
            if kind == "header" then
                widget = NewHeader(page, spec)
                if i > 1 then y = y - 8 end
            else
                widget = MAKERS[kind](page, spec)
                keys[#keys + 1] = spec.key
            end
            if kind == "swatch" and spec.at then
                swatchTop = spec.at == 1 and y or swatchTop
                local top = swatchTop - (spec.at - 1) * (HEIGHTS.swatch + ROW_GAP)
                widget:SetPoint("TOPLEFT", x, top)
                local nextItem = column[i + 1]
                if not (nextItem and nextItem[1] == "swatch" and nextItem[2].at) then
                    -- after the last swatch of the set: room for the largest set (3)
                    y = swatchTop - 3 * (HEIGHTS.swatch + ROW_GAP)
                end
            else
                widget:SetPoint("TOPLEFT", x, y)
                y = y - HEIGHTS[kind] - ROW_GAP
            end
        end
    end
    return page, keys
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function BuildWindow()
    local _, screenHeight = GetPhysicalScreenSize()
    PX = 768 / screenHeight / UIParent:GetEffectiveScale()

    window = CreateFrame("Frame", "EnemyFramesKronosSettings", UIParent)
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER", 0, 40)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton") -- (click and hold anywhere to drag it)
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    tinsert(UISpecialFrames, "EnemyFramesKronosSettings") -- Escape closes it
    Framed(window, LOOK.panel)
    local shadow = NewGlow(window, window, 0, 0, 0, 0.6, 22, true)
    shadow:SetFrameLevel(math.max(0, window:GetFrameLevel() - 1))

    -- Sidebar: tabs, and Test and Defaults at its foot.
    local sidebar = CreateFrame("Frame", nil, window)
    sidebar:SetPoint("TOPLEFT", PX, -PX)
    sidebar:SetPoint("BOTTOMLEFT", PX, PX)
    sidebar:SetWidth(SIDEBAR)
    Fill(sidebar, LOOK.sidebar):SetAllPoints()
    local divider = Fill(sidebar, LOOK.edge, "BORDER")
    divider:SetWidth(PX)
    divider:SetPoint("TOPRIGHT")
    divider:SetPoint("BOTTOMRIGHT")

    -- Title: dragging it moves the window.
    local drag = CreateFrame("Frame", nil, window)
    drag:SetPoint("TOPLEFT", PX, -PX)
    drag:SetPoint("TOPRIGHT", -PX, -PX)
    drag:SetHeight(HEADER)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() window:StartMoving() end)
    drag:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
    local name = Text(drag, "GameFontNormal", LOOK.accent, 15)
    name:SetPoint("TOPLEFT", 16, -14)
    name:SetText("Enemy Frames")
    local sub = Text(drag, "GameFontHighlight", LOOK.muted, 10)
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    sub:SetText("Kronos")
    window.sub = sub

    -- A child of the title's drag area, so it's above it and gets the click
    -- (as siblings at the same frame level the drag area could take it).
    local close = CreateFrame("Button", nil, drag)
    close:SetFrameLevel(drag:GetFrameLevel() + 2)
    close:RegisterForClicks("LeftButtonUp")
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -8, -8)
    local x = close:CreateTexture(nil, "OVERLAY")
    x:SetTexture(MEDIA .. "ui_close")
    x:SetAllPoints()
    Color(x, LOOK.muted)
    close:SetScript("OnEnter", function() Color(x, LOOK.bright) end)
    close:SetScript("OnLeave", function() Color(x, LOOK.muted) end)
    close:SetScript("OnClick", function() window:Hide() end)

    -- Pages, and the help line under them.
    local content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", SIDEBAR + PAD, -HEADER - 8)
    content:SetPoint("BOTTOMRIGHT", -PAD, FOOTER)
    local helpLine = Fill(window, LOOK.edge, "BORDER")
    helpLine:SetHeight(PX)
    helpLine:SetPoint("BOTTOMLEFT", SIDEBAR + PX, FOOTER - 6)
    helpLine:SetPoint("BOTTOMRIGHT", -PX, FOOTER - 6)
    local help = Text(window, "GameFontHighlight", LOOK.muted, 11)
    help:SetPoint("BOTTOMLEFT", SIDEBAR + PAD, 8)
    help:SetPoint("BOTTOMRIGHT", -PAD, 8)
    help:SetHeight(FOOTER - 16)
    help:SetJustifyV("MIDDLE")
    help:SetWordWrap(true)
    local IDLE_HELP = "Point at a setting to see what it does. Changes show at once; Config mode shows sample frames."
    help:SetText(IDLE_HELP)
    Help = function(tip)
        help:SetText(tip or IDLE_HELP)
        Color(help, tip and LOOK.text or LOOK.muted)
    end

    local tabs, pages, pageKeys, current = {}, {}, {}, nil
    local function Select(i)
        current = i
        CloseMenu()
        for j, tab in ipairs(tabs) do
            local on = j == i
            pages[j]:SetShown(on)
            tab.bar:SetShown(on)
            tab.glow:SetShown(on)
            tab.selected:SetShown(on)
            Color(tab.label, on and LOOK.bright or LOOK.text)
        end
    end
    for i, def in ipairs(PAGES) do
        pages[i], pageKeys[i] = BuildPage(content, { def[2], def[3] })
        local tab = CreateFrame("Button", nil, sidebar)
        tab:SetSize(SIDEBAR - PX, 26)
        tab:SetPoint("TOPLEFT", 0, -HEADER - 10 - (i - 1) * 27)
        tab.selected = Fill(tab, { 1, 1, 1, 0.05 }, "ARTWORK")
        tab.selected:SetAllPoints()
        tab.hover = Fill(tab, { 1, 1, 1, 0.03 }, "ARTWORK", 1)
        tab.hover:SetAllPoints()
        tab.hover:Hide()
        tab.bar = Fill(tab, LOOK.accent, "OVERLAY")
        tab.bar:SetWidth(2)
        tab.bar:SetPoint("TOPLEFT", 0, -4)
        tab.bar:SetPoint("BOTTOMLEFT", 0, 4)
        local barFrame = CreateFrame("Frame", nil, tab)
        barFrame:SetAllPoints(tab.bar)
        tab.glow = NewGlow(tab, barFrame, LOOK.accent[1], LOOK.accent[2], LOOK.accent[3], 0.35, 6, true)
        tab.label = Text(tab, "GameFontHighlight", LOOK.text, 12)
        tab.label:SetPoint("LEFT", 16, 0)
        tab.label:SetText(def[1])
        tab:SetScript("OnEnter", function(self) self.hover:Show() end)
        tab:SetScript("OnLeave", function(self) self.hover:Hide() end)
        tab:SetScript("OnClick", function()
            Click("IG_CHARACTER_INFO_TAB")
            Select(i)
        end)
        tabs[i] = tab
    end

    -- A button in the addon's look: dark field, accent text under the mouse.
    local function Button(text, onClick)
        local button = CreateFrame("Button", nil, sidebar)
        button:SetSize(SIDEBAR - 2 * 14, 22)
        local fill = Framed(button, LOOK.field)
        local label = Text(button, "GameFontHighlight", LOOK.text, 12)
        label:SetPoint("CENTER")
        label:SetJustifyH("CENTER")
        button.label = label
        button:SetScript("OnEnter", function()
            Color(fill, LOOK.fieldHover)
            Color(label, LOOK.accent)
        end)
        button:SetScript("OnLeave", function()
            Color(fill, LOOK.field)
            Color(label, LOOK.text)
        end)
        button:SetScript("OnClick", onClick)
        function button:SetLabel(t) label:SetText(t) end
        label:SetText(text)
        return button
    end

    -- Defaults: the current page's settings back to their defaults, after a
    -- second click within a few seconds (no popup box).
    local armed
    local reset
    reset = Button("Defaults", function()
        if not armed then
            armed = GetTime()
            reset:SetLabel("Click again")
            C_Timer.After(3, function()
                if armed and GetTime() - armed >= 2.9 then
                    armed = nil
                    reset:SetLabel("Defaults")
                end
            end)
            return
        end
        armed = nil
        reset:SetLabel("Defaults")
        local scaled = false
        for _, key in ipairs(pageKeys[current]) do
            ns.db[key] = defaults[key]
            if key == "frameScale" then scaled = true end
        end
        if scaled then UpdateScale() end
        ApplyListed()
        RefreshAll()
    end)
    reset:SetPoint("BOTTOMLEFT", 14, 12)

    local test = Button("Config mode", function()
        if ns.ToggleTest then ns.ToggleTest() end
    end)
    test:SetPoint("BOTTOM", reset, "TOP", 0, 6)
    window.test = test

    window:SetScript("OnShow", function()
        RefreshAll()
        ns.RefreshSettings()
    end)
    window:SetScript("OnHide", function()
        CloseMenu()
        Help(nil)
        ns.RefreshSettings() -- (the config bar's Settings button)
    end)
    Select(1)
end

---------------------------------------------------------------------------
-- The config bar: config mode's World / Battleground states
---------------------------------------------------------------------------

local bar

-- A flat button in the bar: dark field in a thin dark edge; the chosen one
-- lit in the accent color with a soft accent line under it.
local function BarButton(text, onClick)
    local button = CreateFrame("Button", nil, bar)
    button:SetHeight(22)
    local fill = Framed(button, LOOK.field)
    local label = Text(button, "GameFontHighlight", LOOK.text, 12)
    label:SetPoint("CENTER")
    label:SetJustifyH("CENTER")
    label:SetText(text)
    button:SetWidth(math.floor(label:GetStringWidth() + 24))
    local line = Fill(button, LOOK.accent, "ARTWORK")
    line:SetHeight(2)
    line:SetPoint("BOTTOMLEFT", PX, PX)
    line:SetPoint("BOTTOMRIGHT", -PX, PX)
    local lineFrame = CreateFrame("Frame", nil, button)
    lineFrame:SetAllPoints(line)
    local glow = NewGlow(button, lineFrame, LOOK.accent[1], LOOK.accent[2], LOOK.accent[3], 0.35, 5, true)
    local function Show(hover)
        local on = button.on
        line:SetShown(on)
        glow:SetShown(on)
        Color(fill, (on or hover) and LOOK.fieldHover or LOOK.field)
        Color(label, on and LOOK.accent or hover and LOOK.bright or LOOK.text)
    end
    function button:SetOn(on)
        self.on = on
        Show(false)
    end
    button:SetScript("OnEnter", function() Show(true) end)
    button:SetScript("OnLeave", function() Show(false) end)
    button:SetScript("OnClick", function()
        Click("IG_MAINMENU_OPTION_CHECKBOX_ON")
        onClick()
    end)
    button:SetOn(false)
    function button:SetLabel(text)
        label:SetText(text)
        self:SetWidth(math.floor(label:GetStringWidth() + 24))
    end
    return button
end

local function BuildBar()
    bar = CreateFrame("Frame", "EnemyFramesKronosConfigBar", UIParent)
    bar:SetFrameStrata("DIALOG")
    bar:SetHeight(38)
    bar:SetPoint("TOP", 0, -48)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    bar:Hide()
    Framed(bar, LOOK.panel)
    local shadow = NewGlow(bar, bar, 0, 0, 0, 0.6, 16, true)
    shadow:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))

    local title = Text(bar, "GameFontNormal", LOOK.accent, 13)
    title:SetPoint("LEFT", 14, 0)
    title:SetText("Config mode")
    local function State(state) return function() if ns.SetConfigState then ns.SetConfigState(state) end end end
    bar.world = BarButton("World", State("WORLD"))
    bar.bg = BarButton("Battleground", State("BG"))
    bar.sizes = {}
    for i, size in ipairs(ns.BG_SIZES or { 10, 15, 40 }) do
        local names = { [10] = "WSG 10", [15] = "AB 15", [40] = "AV 40" }
        local button = BarButton(names[size] or tostring(size), function()
            ns.db.bgPreview = size
            if ns.SetConfigState then ns.SetConfigState("BG", size) end
        end)
        button.size = size
        bar.sizes[i] = button
    end
    -- Preset: the shared menu under the button (the Layout tab's dropdown).
    bar.preset = BarButton("Preset", function()
        if menu and menu:IsShown() then return CloseMenu() end
        OpenMenu(bar.preset, PRESET_CHOICES, CurrentPreset(), function(key)
            UsePreset(key)
            ApplyAll()
            RefreshAll()
        end)
    end)
    bar.settings = BarButton("Settings", function()
        if not window then BuildWindow() end
        window:SetShown(not window:IsShown())
    end)
    bar.done = BarButton("Done", function() if ns.EndTest then ns.EndTest() end end)
    local hint = Text(bar, "GameFontHighlight", LOOK.muted, 11)
    hint:SetText("Drag the bars to move them, scroll to size them")
    bar.hint = hint
    bar.title = title

    -- Battleground state: the PvP queue (Queue.lua) in a slim strip under
    -- the bar, in the bar's look. Asks the server only while shown.
    local queue = CreateFrame("Frame", nil, bar)
    queue:SetHeight(24)
    queue:SetPoint("TOP", bar, "BOTTOM", 0, -6)
    queue:Hide()
    Framed(queue, LOOK.panel)
    local queueShadow = NewGlow(queue, queue, 0, 0, 0, 0.6, 12, true)
    queueShadow:SetFrameLevel(math.max(0, queue:GetFrameLevel() - 1))
    local queueTitle = Text(queue, "GameFontNormal", LOOK.accent, 11)
    queueTitle:SetPoint("LEFT", 12, 0)
    queueTitle:SetText("Players in queue")
    local queueText = Text(queue, "GameFontHighlight", LOOK.text, 11)
    queueText:SetPoint("LEFT", queueTitle, "RIGHT", 14, 0)
    local function ShowQueue()
        queueText:SetText(ns.QueueLine())
        queue:SetWidth(math.floor(queueTitle:GetStringWidth() + queueText:GetStringWidth()) + 38)
    end
    queue:SetScript("OnShow", function()
        ShowQueue()
        ns.QueueWatch(queue, ShowQueue)
    end)
    queue:SetScript("OnHide", function() ns.QueueWatch(queue, nil) end)
    bar.queue = queue

    -- What the icon shapes mean (Auras.lua), a strip of its own in the same
    -- look: under the queue strip when that shows, else under the bar.
    local legend = ns.NewShapeLegend and ns.NewShapeLegend(bar)
    if legend then
        Framed(legend, LOOK.panel)
        local legendShadow = NewGlow(legend, legend, 0, 0, 0, 0.6, 12, true)
        legendShadow:SetFrameLevel(math.max(0, legend:GetFrameLevel() - 1))
        local function PlaceLegend()
            legend:ClearAllPoints()
            legend:SetPoint("TOP", queue:IsShown() and queue or bar, "BOTTOM", 0, -6)
        end
        PlaceLegend()
        legend:SetScript("OnShow", PlaceLegend)
        queue:HookScript("OnShow", PlaceLegend)
        queue:HookScript("OnHide", PlaceLegend)
        bar.legend = legend
    end
end

-- The Preset button names the preset the settings match.
local function PresetLabel()
    local key, name = CurrentPreset(), "Custom"
    for _, choice in ipairs(PRESET_CHOICES) do
        if choice[1] == key then name = choice[2] end
    end
    bar.preset:SetLabel("Preset: " .. name)
end

-- Places the bar's buttons for the state (the team sizes only for Battleground).
local function LayoutBar()
    local state, size = "WORLD", 10
    if ns.ConfigState then state, size = ns.ConfigState() end
    local x = 14 + math.floor(bar.title:GetStringWidth()) + 16
    local function Put(button, gap)
        button:ClearAllPoints()
        button:SetPoint("LEFT", x, 0)
        button:Show()
        x = x + button:GetWidth() + (gap or 4)
    end
    bar.world:SetOn(state == "WORLD")
    bar.bg:SetOn(state == "BG")
    Put(bar.world)
    Put(bar.bg, 14)
    for _, button in ipairs(bar.sizes) do
        if state == "BG" then
            button:SetOn(button.size == size)
            Put(button)
        else
            button:Hide()
        end
    end
    if state == "BG" then x = x + 10 end
    bar.queue:SetShown(state == "BG")
    PresetLabel()
    Put(bar.preset, 14)
    bar.hint:ClearAllPoints()
    bar.hint:SetPoint("LEFT", x, 0)
    x = x + math.floor(bar.hint:GetStringWidth()) + 16
    bar.settings:SetOn(window and window:IsShown() or false)
    Put(bar.settings)
    Put(bar.done, 0)
    bar:SetWidth(x + 14)
end

-- A setting changed: the Preset button's name, and the bar again if it
-- got wider or narrower.
function ns.RefreshPresetButton()
    if not (bar and bar:IsShown()) then return end
    local width = bar.preset:GetWidth()
    PresetLabel()
    if bar.preset:GetWidth() ~= width then LayoutBar() end
end

-- After a profile switch or config mode's start, state change or end: the
-- window shows the frames it sets up; the bar follows config mode.
function ns.RefreshSettings()
    if window then
        RefreshAll()
        window.sub:SetText(ns.bgProfile and "Battleground frames" or "World frames")
        window.test:SetLabel(ns.testing and "Done" or "Config mode")
    end
    if ns.testing then
        if not bar then BuildBar() end
        LayoutBar()
        bar:Show()
    elseif bar then
        bar:Hide()
    end
end
ns.OnTestToggled = ns.RefreshSettings -- (Test.lua calls it)

-- Config mode: the mouse wheel over the sample bars sizes the frames (the
-- Scale setting), 5% a notch, 1% with Shift. The config bar shows the size
-- for a moment where its hint is.
local hintBack
function ns.WheelScale(delta)
    local step = IsShiftKeyDown() and 0.01 or 0.05
    local value = math.max(0.5, math.min(2, math.floor((ns.db.frameScale + delta * step) * 100 + 0.5) / 100))
    if value == ns.db.frameScale then return end
    ns.db.frameScale = value
    ApplyScale()
    if window and window:IsShown() then RefreshAll() end
    if bar and bar:IsShown() then
        bar.hint:SetText(("Size %d%%"):format(math.floor(value * 100 + 0.5)))
        Color(bar.hint, LOOK.accent)
        hintBack = GetTime() + 1.5
        C_Timer.After(1.6, function()
            if hintBack and GetTime() >= hintBack then
                hintBack = nil
                bar.hint:SetText("Drag the bars to move them, scroll to size them")
                Color(bar.hint, LOOK.muted)
            end
        end)
    end
end

local function ToggleSettings()
    if not window then BuildWindow() end
    window:SetShown(not window:IsShown())
    if bar and bar:IsShown() then LayoutBar() end
end

-- The entry under Interface > AddOns: a button that opens the window.
local function RegisterSettings()
    if not InterfaceOptions_AddCategory then return end
    local entry = CreateFrame("Frame")
    entry.name = "Enemy Frames (Kronos)"
    local title = entry:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Enemy Frames (Kronos)")
    local note = entry:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    note:SetText("The settings have their own window. You can also open it with /efk.")
    local open = CreateFrame("Button", nil, entry, "UIPanelButtonTemplate")
    open:SetSize(160, 24)
    open:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
    open:SetText("Open settings")
    open:SetScript("OnClick", function()
        if InterfaceOptionsFrame then HideUIPanel(InterfaceOptionsFrame) end
        if GameMenuFrame then HideUIPanel(GameMenuFrame) end
        if not window then BuildWindow() end
        window:Show()
    end)
    InterfaceOptions_AddCategory(entry)
end

ns.RegisterSettings, ns.ToggleSettings, ns.ApplyAllSettings = RegisterSettings, ToggleSettings, ApplyAll
