-- The patch notes dialog, opened by the What's New button on the settings
-- pages (nothing opens by itself).
--
-- WHATS_NEW lists versions, newest first: this version's notes (titled with
-- the .toc's version), then older ones, each with its `version`. A version's
-- notes are sections of items: { name, text } (the name in gold), { name },
-- or a plain line. With each release the new notes go on top and the ones
-- that were there get their `version`.

local ADDON_NAME, ns = ...

local NewFrame = ns.NewFrame
local DialogButton = ns.DialogButton

local ShowWhatsNew
do
    local WHATS_NEW = {
        {
            { "New", {
                { "Show Offscreen Nameplates (off by default).", "Blizzard's own setting, now on Enemy Frames' page too: enemies fighting you or your group keep their nameplate when they're behind you or off screen, so they stay in the list. Recommended. Turn it on under When it shows." },
            } },
            { "Changes", {
                "Click to target is gone, and Warn when Show Offscreen Nameplates is on with it. Since Forever's launch, nameplates no longer take clicks once they're made that big, so it's off for everyone and nameplates are back to their normal size. Click and target enemies like normal.",
                "If Click to target turned on Blizzard's Only Show Names for friendly players in a dungeon, it goes back off at your next loading screen.",
                "The settings pages have headings now, and options that belong to another one sit under it and only show while it's on: Sound under Sound when an enemy joins, the cast bar options under Show cast bars, and so on.",
                "Bar color (Look) only shows the colors its mode uses.",
                "Tooltips no longer mention Click to target.",
            } },
        },
        { version = "1.3.0",
            { "New", {
                { "Look page (as before by default).", "Bar texture, Bar color (class colors for enemy players, by health, or one color) in colors you pick, Background opacity, and the font, size and outline of the bars' texts." },
                { "Show title (on by default) and Lock position (off by default).", "Hide the \"Enemy\" title, or keep the list from moving. Under Layout." },
                { "Debuffs shown (6 by default) and Icon size (100% by default).", "How many debuffs each enemy shows, and how big its icons are. Under Debuffs and Buffs." },
                { "Show level (off by default).", "Each enemy's level before its name, in Blizzard's color for how hard it is for you. Under Enemy Info." },
                { "By your role highlight (off by default).", "Marks the loose enemies while you're a tank, and the ones on you otherwise. Pick it under Aggro: Highlight." },
                { "Threat warning (Beta) (off by default).", "A yellow mark one step before an enemy changes target: when you tank, on the ones someone is about to take from you; otherwise on the ones you're about to pull. Turn it on, on the Beta page." },
                { "Color quest enemies (Beta) (off by default).", "Enemies on your quests get an orange bar, or a color you pick. Turn it on, on the Beta page." },
            } },
            { "Changes", {
                "The Test button is at the top of every page and stays on until you press Stop. Its samples now fight, and one isn't doing anything.",
                "Only in dungeons and raids counts Delves too (Retail).",
                "The samples show your class's debuffs for Death Knights, Monks, Demon Hunters and Evokers too (Retail).",
                "The settings pages are there with the gamepad UI on too.",
                "Highlight color (Aggro) is a color picker now: pick any color.",
            } },
            { "Fixes", {
                "Target of target style: the health and power bars line up with the frame again in Forever, after Blizzard moved the bars on its own target of target frame.",
            } },
        },
        { version = "1.2.0",
            { "New", {
                { "Target of target style (off by default).", "Each enemy can look like Blizzard's target of target frame instead of a bar, with its portrait, health and power, and Blizzard's own glow while it's attacking you. Pick it under Layout: Style." },
                { "Health text (off by default).", "Each enemy's health as numbers, a percentage or both, like Blizzard's Status Text option. It replaces Show health percent. Turn it on under Enemy Info." },
                { "Hide minor enemies (Beta) (off by default).", "Minor enemies are the weak ones the game calls Minor in Options > Nameplates. Turn it on, on the Beta page, to leave them out of the list; they keep their own nameplates, which you can click like normal, also with Click to target on." },
                { "Warn when Show Offscreen Nameplates is on (on by default)." },
            } },
            { "Changes", {
                "The settings are sorted into pages. The basics are on Enemy Frames' own page, and Layout, Debuffs and Buffs, Cast Bars, Aggro, Enemy Info and Beta have pages of their own under it.",
                "What's New has arrows now: the right one shows the notes of the version before.",
                "Shackle Undead counts as crowd control that breaks on damage, so with Only breakable crowd control on it covers the bar like a sheep.",
            } },
            { "Fixes", {
                "Opening Options > Nameplates no longer causes a Lua error.",
            } },
        },
        { version = "1.1.1",
            { "New", {
                { "Show minor enemies (off by default).", "Minor enemies, the weak ones the game calls Minor in Options > Nameplates, are left out of the list now and keep their own nameplates, which you can click like normal, also with Click to target on. Turn it on, on Enemy Frames' own page, to list them like before." },
            } },
            { "Changes", {
                "The settings are sorted into pages. The basics are on Enemy Frames' own page, and Layout, Debuffs and Buffs, Cast Bars, Aggro, Enemy Info and Beta have pages of their own under it.",
                "What's New has arrows now: the right one shows the notes of the version before.",
            } },
        },
        { version = "1.1.0",
            { "New", {
                { "Low health glow (on by default).", "An enemy's bar pulses red, like Blizzard's low health warning, while its health is under 20%, so you see which ones are about to die. Change it under Enemy Info: Low health glow, Low health (5% to 50%)." },
                { "Mouseover border (on by default).", "The enemy under your mouse gets the white border, like Blizzard's nameplates give it, so you see which one your mouseover keys will hit. It works when you hover its bar (with Click to target on) or the monster itself. Turn it off with Show mouseover border under Enemy Info." },
                { "Casters in their own list (Beta) (off by default).", "An enemy that casts moves to a list of its own, titled Casters, and stays there until the fight ends. The Casters list sits next to the main list, or anywhere you drag it. A bar never moves under your click: while your mouse is over the lists, it waits until you move off. Turn it on under Cast Bars: Casters in their own list (Beta), Casters list (Beta)." },
                { "Casters move to the top (Beta) (off by default).", "An enemy that starts casting jumps to the top of its list, so the newest caster is always first. It waits for your mouse the same way. Turn it on under Cast Bars." },
                { "What's New", "button at the top of the settings page, next to Defaults. It shows these notes in game. Nothing opens by itself." },
            } },
            { "Changes", {
                "The Test button shows the new things: the Defias Thug sample is at 15% health and glows, and the two casting samples go to the Casters list when you have that on.",
            } },
        },
    }
    local dialog = { page = 1 } -- its frame, text, arrows (older, newer), and which notes show
    -- Notes too tall for the screen get a wider dialog, so Okay can always be
    -- reached.
    function dialog.ShowPage()
        local notes = WHATS_NEW[dialog.page]
        local lines = { NORMAL_FONT_COLOR:WrapTextInColorCode(("Enemy Frames %s"):format(
            notes.version or C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version"))) }
        for _, section in ipairs(notes) do
            lines[#lines + 1] = "\n" .. NORMAL_FONT_COLOR:WrapTextInColorCode(section[1])
            for _, item in ipairs(section[2]) do
                if type(item) == "table" then item = NORMAL_FONT_COLOR:WrapTextInColorCode(item[1]) .. (item[2] and " " .. item[2] or "") end
                lines[#lines + 1] = "- " .. item
            end
        end
        local frame, text = dialog.frame, dialog.text
        frame:SetWidth(480)
        text:SetWidth(440)
        text:SetText(table.concat(lines, "\n"))
        if text:GetStringHeight() + 73 > UIParent:GetHeight() - 145 then -- (it hangs 135 below the top)
            frame:SetWidth(720)
            text:SetWidth(680)
        end
        frame:SetHeight(text:GetStringHeight() + 73)
        dialog.older:SetEnabled(dialog.page < #WHATS_NEW)
        dialog.newer:SetEnabled(dialog.page > 1)
    end
    -- by: 1 for the version before, -1 for the one after. The sound is
    -- Blizzard's page arrows'.
    function dialog.Turn(by)
        if not WHATS_NEW[dialog.page + by] then return end
        dialog.page = dialog.page + by
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        dialog.ShowPage()
    end
    function ShowWhatsNew()
        if not dialog.frame then
            local frame = NewFrame("Frame", UIParent)
            frame:SetFrameStrata("DIALOG")
            frame:SetToplevel(true)
            frame:EnableMouse(true)
            frame:SetPoint("TOP", UIParent, "TOP", 0, -135)
            local background = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
            background:SetAtlas("UI-DialogBox-Background-Dark", true)
            background:SetPoint("TOPLEFT", 7, -7)
            background:SetPoint("BOTTOMRIGHT", -7, 7)
            local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
            edge:SetAtlas("UI-DiamondDialogBox-Border", true)
            edge:SetAllPoints()
            local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetPoint("TOP", 0, -20)
            text:SetJustifyH("LEFT")
            text:SetSpacing(3)
            text:SetIndentedWordWrap(true) -- a long item's next lines start further in
            -- Blizzard's page arrows (the merchant window's), top right, where
            -- they stay put as the height changes.
            local function ArrowButton(way, by)
                local button = NewFrame("Button", frame)
                button:SetSize(32, 32)
                button:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-Up")
                button:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-Down")
                button:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-Disabled")
                button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
                button:SetScript("OnClick", function() dialog.Turn(by) end)
                return button
            end
            dialog.frame, dialog.text = frame, text
            dialog.older = ArrowButton("Next", 1)
            dialog.older:SetPoint("TOPRIGHT", -14, -10)
            dialog.newer = ArrowButton("Prev", -1)
            dialog.newer:SetPoint("RIGHT", dialog.older, "LEFT", 0, 0)
            DialogButton(frame, OKAY, function() frame:Hide() end):SetPoint("BOTTOM", 0, 16)
        end
        dialog.page = 1 -- this version's
        dialog.ShowPage()
        dialog.frame:Show()
    end
end

ns.ShowWhatsNew = ShowWhatsNew
