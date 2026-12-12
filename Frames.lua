-- One frame per enemy: a bar in Blizzard's raid frame look, and what keeps
-- each part up to date. (The 12.x version also had Blizzard's target of
-- target frame as a style; its atlases don't exist in 1.14.2, so its parts
-- are kept only as hidden stand-ins the other code can touch.)
--
-- Sections: A frame's parts, The frames, Updates, Casts.

local _, ns = ...

local BACKGROUND_COLOR, ColorRGB = ns.BACKGROUND_COLOR, ns.ColorRGB
local CAST_GAP, CLASSIFICATION_ATLASES, CORNER_LENGTH = ns.CAST_GAP, ns.CLASSIFICATION_ATLASES, ns.CORNER_LENGTH
local ClickToTarget, FADED, FOCUS_COLOR, FrameSize = ns.ClickToTarget, ns.FADED, ns.FOCUS_COLOR, ns.FrameSize
local GIANT, HEALTH_TEXTS, ICON_GAP = ns.GIANT, ns.HEALTH_TEXTS, ns.ICON_GAP
local INTERRUPTED_SECONDS, MARKER_TEXTURE, MAX = ns.INTERRUPTED_SECONDS, ns.MARKER_TEXTURE, ns.MAX
local MUTED, NewFrame, TARGET_SHARE, TOT, grid = ns.MUTED, ns.NewFrame, ns.TARGET_SHARE, ns.TOT, ns.grid
local BAR_TEXTURES, FLAT, FONTS, Choice, IconSize = ns.BAR_TEXTURES, ns.FLAT, ns.FONTS, ns.Choice, ns.IconSize
local RAID_HIGHLIGHTS, AGGRO_COORDS, TARGET_COORDS = ns.RAID_HIGHLIGHTS, ns.AGGRO_COORDS, ns.TARGET_COORDS
if not NewFrame then return end -- (a file before this one didn't load)

-- 1.14.2 has no secret values: every value can be read. The 12.x code's
-- checks stay, answered "no", so the logic around them is unchanged.
local function issecretvalue() return false end

-- 1.14.2 has no cast bar atlases (probe run 1): the classic cast bar's
-- texture and spark, in Blizzard's classic cast bar colors.
local CAST_TEXTURE = "Interface\\AddOns\\EnemyFramesKronos\\media\\cast_fill" -- (the addon's own, shaded like retail's)
local CAST_SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"
local CAST_COLOR, CHANNEL_COLOR, FAILED_COLOR = { 1, 0.7, 0 }, { 0.2, 0.9, 0.2 }, { 0.9, 0.1, 0.1 }
local GRAY_COLOR = { 0.62, 0.62, 0.66 }
-- The cast background: opaque, so nothing on the bar under it shows through.
local CAST_BACK = { 0.06, 0.06, 0.07, 1 }
local function SetShaded(texture, color, a)
    texture:SetTexture(CAST_TEXTURE)
    texture:SetVertexColor(color[1], color[2], color[3], a or 1)
end

-- A texture showing the classic raid frame's highlight art.
local function SetHighlightArt(texture, coords)
    texture:SetTexture(RAID_HIGHLIGHTS)
    texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
end

-- A soft dark shade behind a bar's text, over its fill: black at the left
-- edge fading out a bit past the middle, so white text always sits on dark,
-- even on a bright cast fill. No edges, the bar keeps its color.
local function AddTextShade(bar)
    local shade = bar:CreateTexture(nil, "ARTWORK", nil, 7)
    shade:SetColorTexture(1, 1, 1, 1)
    if shade.SetGradientAlpha then
        shade:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0.55, 0, 0, 0, 0)
    else
        shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
    end
    shade:SetPoint("TOPLEFT")
    shade:SetPoint("BOTTOMRIGHT", bar, "BOTTOM", 20, 0)
    return shade
end

-- A soft glow outside region, like a nameplate addon's target glow: no hard
-- lines. Eight pieces of the addon's own white fade textures (media\),
-- tinted: an edge piece along each side and a rounded corner piece at each
-- corner, each fading out away from the bar. (The bar's own 1 pixel black
-- edge is the thin border inside it.) Its own frame, shown by its alpha like
-- the textures it replaces, and not faded with its parent, unless
-- followParent (then it's shown, and its parent's alpha shows it).
-- glow:SetGlowColor(r, g, b, a) recolors it.
local MEDIA = "Interface\\AddOns\\EnemyFramesKronos\\media\\"
local function SetGlowColor(frame, r, g, b, a)
    for _, texture in ipairs(frame.textures) do texture:SetVertexColor(r, g, b, a or 1) end
end
local function NewGlow(parent, region, r, g, b, a, size, followParent, inward)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(region)
    frame:SetFrameLevel(parent:GetFrameLevel() + 1)
    if not followParent then
        frame:SetIgnoreParentAlpha(true)
        frame:SetAlpha(0)
    end
    frame.textures, frame.SetGlowColor = {}, SetGlowColor
    -- file, its two points on region's edge or corner, the coordinates that
    -- turn its fade toward the bar (the files fade toward their bottom or
    -- right side, and toward their bottom-right corner).
    -- inward: inside region's edges, fading toward its middle (no corners:
    -- the edges meet there), so it never spills onto the next bar.
    local pieces = inward and {
        { "glow_edge", "TOPLEFT", "TOPLEFT", "TOPRIGHT", "TOPRIGHT", { 0, 1, 1, 0 } }, -- top
        { "glow_edge", "BOTTOMLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", { 0, 1, 0, 1 } }, -- bottom
        { "glow_side", "TOPLEFT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", { 1, 0, 0, 1 } }, -- left
        { "glow_side", "TOPRIGHT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", { 0, 1, 0, 1 } }, -- right
    } or {
        { "glow_edge", "BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT", { 0, 1, 0, 1 } }, -- top
        { "glow_edge", "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT", { 0, 1, 1, 0 } }, -- bottom
        { "glow_side", "TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT", { 0, 1, 0, 1 } }, -- left
        { "glow_side", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", { 1, 0, 0, 1 } }, -- right
        { "glow_corner", "BOTTOMRIGHT", "TOPLEFT", nil, nil, { 0, 1, 0, 1 } },
        { "glow_corner", "BOTTOMLEFT", "TOPRIGHT", nil, nil, { 1, 0, 0, 1 } },
        { "glow_corner", "TOPRIGHT", "BOTTOMLEFT", nil, nil, { 0, 1, 1, 0 } },
        { "glow_corner", "TOPLEFT", "BOTTOMRIGHT", nil, nil, { 1, 0, 1, 0 } },
    }
    for _, piece in ipairs(pieces) do
        local texture = frame:CreateTexture(nil, "OVERLAY")
        frame.textures[#frame.textures + 1] = texture
        texture:SetTexture(MEDIA .. piece[1])
        texture:SetTexCoord(unpack(piece[6]))
        texture:SetVertexColor(r, g, b, a)
        texture:SetPoint(piece[2], frame, piece[3])
        if piece[4] then
            texture:SetPoint(piece[4], frame, piece[5])
            if piece[1] == "glow_edge" then texture:SetHeight(size) else texture:SetWidth(size) end
        else
            texture:SetSize(size, size)
        end
    end
    return frame
end

-- The warning's color: Enemy Grid's yellow, orange next to a yellow highlight.
local WARN_COLOR, WARN_COLOR_ALT = CreateColor(1, 1, 0), CreateColor(1, 0.5, 0)

---------------------------------------------------------------------------
-- A frame's parts
---------------------------------------------------------------------------

local function ShowTooltip(cell)
    GameTooltip_SetDefaultAnchor(GameTooltip, cell)
    if GameTooltip:SetUnit(cell.unit) then GameTooltip:Show() end
end

local function HideTooltip()
    GameTooltip:FadeOut()
end

-- Bars fade in and out with the client's own animations (no per-frame Lua).
local FADE_IN, FADE_OUT = 0.2, 0.25
local fading = {} -- cells fading out

-- A hidden frame goes far off screen too, so a click area pinned to it can't
-- catch clicks where it was. The grid waits for the last fade before it hides.
local function Gone(cell)
    fading[cell] = nil
    cell:Hide()
    cell:ClearAllPoints()
    cell:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -10 * GIANT, -10 * GIANT)
end

local function Faded(cell)
    Gone(cell)
    if not next(fading) and not ns.gridKeep then grid:Hide() end
end

function ns.Fading() return next(fading) ~= nil end

local function Fade(region, duration)
    local group = region:CreateAnimationGroup()
    group.alpha = group:CreateAnimation("Alpha")
    group.alpha:SetDuration(duration)
    group.alpha:SetSmoothing("IN_OUT")
    return group
end

local function Ignores(region)
    return region.IsIgnoringParentAlpha and region:IsIgnoringParentAlpha()
end

-- The bar and its parts that ignore its alpha (the readable text, the black
-- backing, the glows), which fade along on their own. Found once per style.
local function Roots(cell)
    if cell.roots then return cell.roots end
    local roots = { cell }
    local function Scan(frame)
        for _, region in ipairs({ frame:GetRegions() }) do
            if Ignores(region) then roots[#roots + 1] = region end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            if Ignores(child) then roots[#roots + 1] = child end
            Scan(child)
        end
    end
    Scan(cell)
    for _, root in ipairs(roots) do
        if not root.fadeIn then root.fadeIn, root.fadeOut = Fade(root, FADE_IN), Fade(root, FADE_OUT) end
    end
    cell.fadeOut:SetScript("OnFinished", function() Faded(cell) end)
    cell.roots = roots
    return roots
end

-- A shown bar fades out where it is, then goes; now: at once (no fade).
local function Park(cell, now)
    if now or not cell:IsShown() then
        for _, root in ipairs(cell.roots or {}) do root.fadeIn:Stop() root.fadeOut:Stop() end
        return Gone(cell)
    end
    local roots = Roots(cell)
    if cell.fadeOut:IsPlaying() then return end
    fading[cell] = true
    for _, root in ipairs(roots) do
        root.fadeIn:Stop()
        root.fadeOut.alpha:SetFromAlpha(root:GetAlpha())
        root.fadeOut.alpha:SetToAlpha(0)
        root.fadeOut:Play()
    end
end

-- Shows a placed bar: a new one fades in; one fading out fades back from
-- about where it got to.
local function Reveal(cell)
    local roots, from = Roots(cell), 0
    if cell.fadeOut:IsPlaying() then
        from = 1 - cell.fadeOut.alpha:GetSmoothProgress()
        fading[cell] = nil
    elseif cell:IsShown() then
        return
    end
    cell:Show()
    for _, root in ipairs(roots) do
        root.fadeOut:Stop()
        local alpha = root:GetAlpha() -- (its own alpha: roster rows are dimmer)
        root.fadeIn.alpha:SetFromAlpha(from * alpha)
        root.fadeIn.alpha:SetToAlpha(alpha)
        root.fadeIn:Play()
    end
end

-- One set of parts per aggro style, on one frame whose alpha shows the mark.
-- They're on ARTWORK, so the target and focus borders (OVERLAY) go over them.
local function NewAggro(cell, top, name)
    local aggro = NewFrame("Frame", top)
    aggro:SetAllPoints(cell)
    aggro:SetAlpha(0)
    local parts = { edges = {}, corners = {} }
    -- across: along the top or bottom.
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
        { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local line = aggro:CreateTexture(nil, "ARTWORK")
        line:SetPoint(edge[1])
        line:SetPoint(edge[2])
        parts.edges[#parts.edges + 1] = { texture = line, across = edge[1]:sub(1, 3) == edge[2]:sub(1, 3) }
    end
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        for _, across in ipairs({ true, false }) do
            local arm = aggro:CreateTexture(nil, "ARTWORK")
            arm:SetPoint(corner)
            parts.corners[#parts.corners + 1] = { texture = arm, across = across }
        end
    end
    parts.glow = aggro:CreateTexture(nil, "ARTWORK")
    SetHighlightArt(parts.glow, AGGRO_COORDS)
    -- The Soft glow style (this port's default): the target glow's look in
    -- the highlight color, close around the bar.
    parts.soft = NewGlow(aggro, cell, 1, 0, 0, 0.9, 6, true, true) -- (inside the bar: no halo on the next one)
    parts.glow:SetAllPoints(cell)
    parts.stripe = aggro:CreateTexture(nil, "ARTWORK")
    parts.stripe:SetPoint("TOPLEFT")
    parts.stripe:SetPoint("BOTTOMLEFT")
    -- The Name color style: a colored copy over the white name.
    parts.name = aggro:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    parts.name:SetAllPoints(name)
    parts.name:SetJustifyH("LEFT")
    parts.name:SetWordWrap(false)
    return aggro, parts
end

-- The target of target frame's own InCombat glow, which Blizzard's unit frames
-- use to show threat. Its art sits 2 left and 1 up of the frame's. Drawn
-- twice, so the name's part is left out: the ring (cut round) and the bars.
-- (Only for the target of target style, whose atlases 1.14.2 lacks: none.)
local function NewGlows()
    return {}
end

-- The Font, Text size and Text outline settings over a text's font object,
-- which has the right font file for the game's language. sized: it takes the
-- Text size. Blizzard's other fonts have no Korean or Chinese letters. A font
-- set on a text stays over its font object, so all three are set every time,
-- from the font object's own (the text's would be the last ones set).
local function FontFile()
    local locale = GetLocale()
    if locale == "koKR" or locale == "zhCN" or locale == "zhTW" then return nil end
    local choice = Choice(FONTS, ns.db.font)
    return locale == "ruRU" and choice[4] or choice[3]
end
local function ApplyFont(text, fontObject, sized)
    local objectFile, objectSize, objectFlags = fontObject:GetFont()
    local outline = ns.db.textOutline
    text:SetFontObject(fontObject)
    text:SetFont(FontFile() or objectFile, sized and ns.db.textSize or objectSize, outline == "NONE" and objectFlags or outline)
    text:SetShadowColor(0, 0, 0, 0.9) -- (a soft drop shadow under the thin outline)
    text:SetShadowOffset(1, -1)
end

-- Room for "60" or "??" at the Text size.
local function LevelWidth()
    return math.ceil(ns.db.textSize * 1.4)
end

-- On a bar, from the left: raid marker, elite icon, level, name; at the right
-- end, who it's attacking and the health text. In the target of target style
-- the name is right of the portrait, the marker on the portrait, and who it's
-- attacking above the icons.
local function PlaceName(slot)
    local tot = ns.db.style == "TOT"
    local left, right = 4, -4
    if tot then left = 44 end -- the portrait's right edge, + 2
    -- Two lines (this port): the name and who it's attacking on top, the
    -- level, type and class, and the health under them, like a nameplate.
    local twoLines = not tot and ns.db.showInfo
    local nameY = twoLines and math.floor(ns.db.barHeight / 2) - 7 or 0
    local iconSize = twoLines and math.min(ns.db.markerSize, 12) or ns.db.markerSize
    if not tot and ns.db.markerPosition == "NAME" and slot.marker:IsShown() then left = left + iconSize + 1 end
    local classification = slot.classification
    if classification:IsShown() then left = left + iconSize + 1 end
    local level = slot.level
    if level:IsShown() then left = left + LevelWidth() + 2 end
    local targetName = slot.targetName
    targetName:ClearAllPoints()
    if tot then
        targetName:SetPoint("BOTTOMLEFT", slot.cell, "TOPRIGHT", ICON_GAP, TOT.auraY)
        targetName:SetWidth(TOT.castWidth)
        targetName:SetJustifyH("LEFT")
    else
        -- Only the room its text needs, up to its share of the bar: the
        -- enemy's own name gets the rest. (12.x always kept the whole share,
        -- which cut names short next to a short target's.)
        local targetWidth = math.floor((ns.db.barWidth - 8) * TARGET_SHARE)
        targetName:SetWidth(0) -- (unconstrained, so it measures the whole name, not a cut one)
        local measure = targetName.GetUnboundedStringWidth or targetName.GetStringWidth
        local needed = math.ceil(measure(targetName) or 0) + 2
        if needed > 2 then targetWidth = math.min(targetWidth, needed) end
        targetName:SetPoint("RIGHT", slot.cell, "RIGHT", right, nameY)
        targetName:SetWidth(targetWidth)
        targetName:SetJustifyH("RIGHT")
        if targetName:IsShown() then right = right - targetWidth - 4 end
        local you = slot.targetYou
        local size = twoLines and 12 or math.min(16, math.max(10, ns.db.barHeight - 8))
        you:SetSize(size, size)
        you:ClearAllPoints()
        you:SetPoint("RIGHT", slot.cell, "RIGHT", right + 2, nameY)
        if you:IsShown() then right = right - size end
    end
    local healthWidth = 0
    for _, choice in ipairs(HEALTH_TEXTS) do
        if choice[1] == ns.db.healthText then healthWidth = choice[3] end
    end
    slot.healthText:ClearAllPoints()
    slot.healthText:SetPoint("RIGHT", slot.cell, "RIGHT", right, 0)
    slot.healthText:SetWidth(healthWidth)
    if slot.healthText:IsShown() then right = right - healthWidth - 2 end
    local mode = ns.db.healthText
    slot.totText.center:SetShown(tot and (mode == "NUMERIC" or mode == "PERCENT"))
    slot.totText.left:SetShown(tot and mode == "BOTH")
    slot.totText.right:SetShown(tot and mode == "BOTH")
    slot.name:ClearAllPoints()
    if tot then
        slot.name:SetPoint("TOPLEFT", slot.cell, "TOPLEFT", left, -5)
        slot.name:SetSize(TOT.width - 8 - left, 10) -- Blizzard's 68 x 10
    else
        slot.name:SetPoint("LEFT", slot.cell, "LEFT", left, nameY)
        slot.name:SetPoint("RIGHT", slot.cell, "RIGHT", right, nameY)
    end
    -- The second line: health at the right, the rest left of it.
    local infoY = nameY - 11
    slot.hp:ClearAllPoints()
    slot.hp:SetPoint("RIGHT", slot.cell, "RIGHT", -4, infoY)
    slot.info:ClearAllPoints()
    slot.info:SetPoint("LEFT", slot.cell, "LEFT", 4, infoY)
    slot.info:SetPoint("RIGHT", slot.hp, "LEFT", -4, 0)
    slot.info:SetShown(twoLines)
    slot.hp:SetShown(twoLines)
    -- Battleground frames (L): the name big at the top left, the level small
    -- right after it (only below 60, InfoText), the health big at the bottom
    -- right, who they're attacking at the bottom left (the debuffs are in
    -- the strip beside the bar, Auras.lua).
    if twoLines and ns.bgProfile then
        slot.name:ClearAllPoints()
        slot.name:SetWidth(0) -- (as wide as the name)
        slot.name:SetPoint("TOPLEFT", slot.cell, "TOPLEFT", left, -2)
        slot.info:ClearAllPoints()
        slot.info:SetPoint("BOTTOMLEFT", slot.name, "BOTTOMRIGHT", 3, 1)
        slot.hp:ClearAllPoints()
        slot.hp:SetPoint("BOTTOMRIGHT", slot.cell, "BOTTOMRIGHT", -4, 2)
        local you = slot.targetYou
        you:ClearAllPoints()
        you:SetPoint("BOTTOMLEFT", slot.cell, "BOTTOMLEFT", 4, 2)
        targetName:ClearAllPoints()
        if you:IsShown() then
            targetName:SetPoint("BOTTOMLEFT", you, "BOTTOMRIGHT", 2, 0)
        else
            targetName:SetPoint("BOTTOMLEFT", slot.cell, "BOTTOMLEFT", 4, 3)
        end
        targetName:SetJustifyH("LEFT")
    end
    level:ClearAllPoints()
    level:SetPoint("RIGHT", slot.name, "LEFT", -2, 0)
    level:SetWidth(LevelWidth())
    local beforeName = level:IsShown() and level or slot.name
    classification:SetSize(iconSize, iconSize)
    classification:ClearAllPoints()
    classification:SetPoint("RIGHT", beforeName, "LEFT", -1, 0)
    local marker = slot.marker
    marker:SetSize(iconSize, iconSize)
    marker:ClearAllPoints()
    if tot then
        marker:SetPoint("CENTER", slot.tot.portrait, "TOP")
    elseif ns.db.markerPosition == "NAME" then
        marker:SetPoint("RIGHT", classification:IsShown() and classification or beforeName, "LEFT", -1, 0)
    elseif ns.db.markerPosition == "CENTER" then
        marker:SetPoint("CENTER", slot.cell)
    else
        marker:SetPoint("TOPRIGHT", slot.cell, "TOPRIGHT", -3, -3)
    end
end

-- Blizzard's nameplate cast bar, from its own textures: icon (or the shield
-- when it can't be interrupted), bar, spark, spell name, and the glow that
-- flashes while it can be interrupted.
local function NewCastBar(slot)
    local frame = NewFrame("Frame", slot.cell)
    frame:Hide() -- (its frame levels: PlaceCastBar)
    -- Dark under all of it, the icon's square too: behind the bar, the health
    -- bar's own background makes way for it (SeeThrough).
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(unpack(CAST_BACK))
    -- flash's alpha shows the glow; the glow's own alpha flashes.
    local flash = NewFrame("Frame", frame)
    flash:SetAllPoints()
    -- (No important-cast atlas in 1.14.2: the soft glow, in gold, around the
    -- cast bar; a flat box around it looked crude.)
    local glow = NewGlow(flash, frame, 1, 0.85, 0.35, 1, 5, true, true) -- (inside the cast bar, over its fill)
    -- (L: incoming pain) a soft red outer glow, pulsing, while that enemy
    -- player casts with you as their target (UpdatePain).
    local pain = NewGlow(frame, frame, 1, 0.15, 0.1, 0.9, 6, true)
    pain:Hide()
    pain.pulse = pain:CreateAnimationGroup()
    pain.pulse:SetLooping("BOUNCE")
    local fade = pain.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.6)
    fade:SetSmoothing("IN_OUT")
    local bar = NewFrame("StatusBar", frame)
    bar:SetStatusBarTexture(CAST_TEXTURE)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    -- The gray of an uninterruptible channel goes under the fill, of a cast over it.
    local grayBackground = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    SetShaded(grayBackground, GRAY_COLOR)
    grayBackground:SetAllPoints()
    local grayFill = bar:CreateTexture(nil, "ARTWORK")
    SetShaded(grayFill, GRAY_COLOR)
    AddTextShade(bar)
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(CAST_SPARK)
    spark:SetBlendMode("ADD")
    -- The icon and the words on their own frame, over the fill and its glow:
    -- behind the bar (PlaceCastBar) they stay over the health bar.
    local front = NewFrame("Frame", frame)
    front:SetAllPoints(bar)
    local icon = front:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", frame)
    icon:SetPoint("BOTTOMLEFT", frame)
    local shield = front:CreateTexture(nil, "ARTWORK", nil, 1)
    shield:SetAtlas("nameplates-InterruptShield")
    shield:SetAllPoints(icon)
    local text = front:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- (sized in ApplyStyle)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    -- Who is casting: the bar covers the enemy's name, so it's under the
    -- spell's, small and gray (PlaceTwoLines).
    local who = front:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    who:SetJustifyH("LEFT")
    who:SetWordWrap(false)
    who:SetTextColor(0.93, 0.93, 0.95)
    -- Seconds left, in yellow at the right end (the ticker counts it down).
    local timer = front:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    timer:SetPoint("RIGHT", -3, 0)
    timer:SetTextColor(1, 0.82, 0)
    return { frame = frame, flash = flash, front = front, glow = glow, pain = pain, icon = icon, shield = shield, bar = bar, background = background,
        grayBackground = grayBackground, grayFill = grayFill, spark = spark, text = text, who = who, timer = timer }
end

-- A bar over the enemy's bar (a cast's, crowd control's). (L) The enemy's
-- name, small, top left, so you still know who it is; the spell's name
-- bottom right, beside the seconds left. Too low for two lines (a cast bar
-- under the bar): the spell's name left, the seconds right.
local function PlaceTwoLines(text, who, timer, height)
    local bar = text:GetParent()
    local two = height >= 14 -- (L: both lines also on a short bar, Compact's 18 px: the fonts fit, ApplyStyle)
    -- The cast bar's timer has a fixed left edge (ApplyStyle sets its
    -- slot); crowd control's still sits at the right end, the name beside it.
    local spot = timer.slot and -3 - timer.slot
    timer.height = height
    text:ClearAllPoints()
    who:ClearAllPoints()
    timer:ClearAllPoints()
    -- (L, 2026-12-12) Cast behind: one line, centered on the bar like the
    -- enemy's name: "[icon] Frostbolt 1.2". The spell's name ends at the
    -- fixed spot and is only as wide as its words (FitCastText), so the
    -- icon (PlaceCastBar) sits right in front of it.
    if timer.behind and spot then
        timer:SetPoint("LEFT", bar, "RIGHT", spot, 0)
        text:SetPoint("RIGHT", bar, "RIGHT", spot - 3, 0)
        text:SetJustifyH("RIGHT")
        who:Hide()
        return
    end
    if two then
        who:SetPoint("TOPLEFT", bar, "TOPLEFT", 3, -2)
        who:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
        if spot then
            timer:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", spot, 2)
            text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", spot - 4, 2)
        else
            timer:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -3, 2)
            text:SetPoint("BOTTOMRIGHT", timer, "BOTTOMLEFT", -4, 0)
        end
        text:SetPoint("LEFT", bar, "LEFT", 3, 0)
        text:SetJustifyH("RIGHT")
    else
        text:SetPoint("LEFT", bar, "LEFT", 3, 0)
        if spot then
            timer:SetPoint("LEFT", bar, "RIGHT", spot, 0)
            text:SetPoint("RIGHT", bar, "RIGHT", spot - 2, 0)
        else
            timer:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
            text:SetPoint("RIGHT", timer, "LEFT", -2, 0)
        end
        text:SetJustifyH("LEFT")
    end
    who:SetShown(two)
end

-- The cast bar behind the health bar (Cast bar position "Behind the bar").
local function Behind()
    return ns.db.castPosition == "BEHIND" and ns.db.style ~= "TOT"
end

-- While a cast runs behind the bar: the bar's dark background goes, its fill
-- lets the cast show through (Health see-through while casting), and its text
-- makes way for the spell's, as the cast bar over the bar covers it.
local function SeeThrough(slot)
    local frame = slot.cast.frame
    local on = Behind() and frame:IsShown() and frame:GetAlpha() > 0
    local alpha = on and 1 - ns.db.castSeeThrough or 1
    local r, g, b = slot.health:GetStatusBarColor()
    slot.health:SetStatusBarColor(r, g, b, alpha) -- (a color sets the alpha too, so every time)
    local old = slot.seeAlpha or 1
    if old ~= alpha then -- (the By health color's layers: their alpha shows the health, UpdateGradient)
        slot.seeAlpha = alpha
        for _, layer in pairs(slot.health.gradient) do layer:SetAlpha(layer:GetAlpha() / old * alpha) end
    end
    local tot = ns.db.style == "TOT"
    slot.backing:SetShown(not tot and not on)
    slot.background:SetShown(not tot and not on)
end

-- The room a cast bar under the bar takes, so the next row starts below it.
local function CastRoom()
    if ns.db.showCasts and ns.db.castPosition == "BELOW" then return ns.db.castHeight + CAST_GAP end
    return 0
end

-- Over the bar (as tall as it) or under it. In the target of target style,
-- "over" is right of the frame, under its icons.
local function PlaceCastBar(slot)
    local cast, height = slot.cast, ns.db.castHeight
    local frame = cast.frame
    frame:ClearAllPoints()
    if ns.db.castPosition == "BELOW" then
        frame:SetPoint("TOPLEFT", slot.cell, "BOTTOMLEFT", 0, -CAST_GAP)
        frame:SetPoint("TOPRIGHT", slot.cell, "BOTTOMRIGHT", 0, -CAST_GAP)
    elseif ns.db.style == "TOT" then
        frame:SetPoint("TOPLEFT", slot.cell, "TOPRIGHT", ICON_GAP, TOT.auraY - IconSize() - ICON_GAP)
        frame:SetWidth(TOT.castWidth)
    else -- (over or behind: where the health bar is)
        height = ns.db.barHeight - 2
        frame:SetPoint("TOPLEFT", slot.cell, "TOPLEFT", 1, -1)
        frame:SetPoint("TOPRIGHT", slot.cell, "TOPRIGHT", -1, -1)
    end
    frame:SetHeight(height)
    -- Behind the bar: the cast bar under the health bar (health + 4 over the
    -- cell, NewCell), its icon and words over the bar's text (+ 8).
    local level = slot.health:GetFrameLevel()
    if Behind() then
        frame:SetFrameLevel(level - 3)
        cast.bar:SetFrameLevel(level - 2)
        cast.flash:SetFrameLevel(level - 1)
        cast.front:SetFrameLevel(level + 9)
    else
        frame:SetFrameLevel(level + 9) -- over the text (+ 8) and the aggro mark, under the
        cast.bar:SetFrameLevel(level + 9) -- crowd control bar (+ 12, Auras.lua)
        cast.flash:SetFrameLevel(level + 10)
        cast.front:SetFrameLevel(level + 11)
    end
    SeeThrough(slot)
    local behind = Behind()
    cast.timer.behind = behind
    cast.icon:ClearAllPoints()
    if behind then -- (L) in front of the spell's name (its seconds without one)
        -- (L, 2026-12-12) half the bar's height, the icon file's own dark rim
        -- cut off, so no black square sits behind the art.
        local size = math.floor(height / 2 + 0.5)
        cast.icon:SetSize(size, size)
        cast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if ns.db.castText then
            cast.icon:SetPoint("RIGHT", cast.text, "LEFT", -2, 0)
        else
            cast.icon:SetPoint("RIGHT", cast.timer, "LEFT", -3, 0)
        end
    else
        cast.icon:SetTexCoord(0, 1, 0, 1)
        cast.icon:SetPoint("TOPLEFT", frame)
        cast.icon:SetPoint("BOTTOMLEFT", frame)
        cast.icon:SetWidth(height)
    end
    cast.icon:SetShown(ns.db.castIcon)
    cast.shield:SetShown(ns.db.castIcon)
    cast.bar:ClearAllPoints()
    cast.bar:SetPoint("TOPLEFT", ns.db.castIcon and not behind and height or 0, 0)
    cast.bar:SetPoint("BOTTOMRIGHT")
    cast.spark:SetSize(height, height * 2) -- (the classic spark sits in the middle of its square file)
    PlaceTwoLines(cast.text, cast.who, cast.timer, height)
    cast.text:SetShown(ns.db.castText)
    -- Cast behind: the bar's own big name stays, no small name on the cast bar (L).
    -- Over or under the bar: the cast bar covers the big name, so its small
    -- name line shows who casts (L, 2026-12-12).
    if behind then cast.who:Hide() end
end

-- Cast behind: the spell's name as wide as its words, so the icon sits right
-- in front of it; a long one is cut where it would leave the bar. Once per
-- cast (ShowCast, an interrupt).
local function FitCastText(cast)
    local text = cast.text
    if not cast.timer.behind or not cast.timer.slot then return end
    text:SetWidth(0) -- (as wide as its words again)
    local room = cast.front:GetWidth() - 3 - cast.timer.slot - 3 - 3 - cast.icon:GetWidth() - 2 - 3
    if room > 0 and text:GetStringWidth() > room then text:SetWidth(room) end
end

-- An atlas, or a file (its path has a backslash). A file after an atlas would
-- keep the atlas's part of its sheet, so that's reset first, as Blizzard does.
local function SetArt(texture, asset)
    texture:SetTexCoord(0, 1, 0, 1) -- (1.14.2 has no ResetTexCoord)
    if asset:find("\\", 1, true) then texture:SetTexture(asset) else texture:SetAtlas(asset) end
end

-- The By health color's layers over a bar's fill: yellow over the green, red
-- over that, each as opaque as the health is low (UpdateHealth).
local function NewGradient(bar, layer)
    local fill = bar:GetStatusBarTexture()
    local gradient = {}
    for i, key in ipairs({ "mid", "low" }) do
        local texture = bar:CreateTexture(nil, layer, nil, i)
        texture:SetAllPoints(fill)
        texture:Hide()
        gradient[key] = texture
    end
    bar.gradient = gradient
end

-- The Bar texture setting, or the target of target frame's health bar cut by
-- the mask Blizzard uses on it (its party frames').
local function StyleBar(bar)
    local tot = ns.db.style == "TOT"
    local art = Choice(BAR_TEXTURES, ns.db.barTexture)[3]
    bar:SetStatusBarTexture(tot and TOT.bar .. "Health" or art)
    for _, layer in pairs(bar.gradient) do SetArt(layer, art) end
    if tot and not bar.mask then
        bar.mask = bar:CreateMaskTexture()
        bar.mask:SetAtlas("UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", true)
        bar.mask:SetPoint("TOPLEFT", TOT.maskAt[1], TOT.maskAt[2])
    end
    if tot ~= (bar.masked == true) then
        local fill = bar:GetStatusBarTexture()
        if tot then fill:AddMaskTexture(bar.mask) else fill:RemoveMaskTexture(bar.mask) end
        bar.masked = tot
    end
end

-- A new frame, parked.
local function NewCell()
    local cell = NewFrame("Frame", grid)
    cell:SetSize(FrameSize())
    Park(cell, true)

    -- Everything shown is on the health bar: Blizzard's raid frames draw the
    -- bar at the frame's own level, which needs the protected SetUsingParentLevel.
    local health = NewFrame("StatusBar", cell)
    health:SetFrameLevel(cell:GetFrameLevel() + 4) -- (room under it for a cast bar behind it, PlaceCastBar)
    health:SetPoint("TOPLEFT", 1, -1)
    health:SetPoint("BOTTOMRIGHT", -1, 1)
    health:SetStatusBarTexture("Interface\\RaidFrame\\Raid-Bar-Hp-Fill")
    AddTextShade(health)
    health:GetStatusBarTexture():SetDrawLayer("BORDER")
    NewGradient(health, "BORDER")

    -- Solid black, so the world doesn't show through, even on a faded frame.
    local backing = health:CreateTexture(nil, "BACKGROUND", nil, -8)
    backing:SetAllPoints(cell)
    backing:SetColorTexture(0, 0, 0, 1)
    backing:SetIgnoreParentAlpha(true)

    -- The classic raid frame's background (1.14.2 has no white one to tint).
    local background = health:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\RaidFrame\\Raid-Bar-Hp-Bg")
    background:SetTexCoord(0, 1, 0, 0.53125)
    background:SetAllPoints(cell)

    -- Name and borders sit a frame higher, so the colored bar in the enemy's
    -- nameplate (Clicking.lua) goes between them and this bar.
    local top = NewFrame("Frame", health)
    top:SetAllPoints(cell)
    top:SetFrameLevel(health:GetFrameLevel() + 2)
    top:SetIgnoreParentAlpha(true) -- (a faded, idle enemy's bar fades, its text stays readable)

    -- The text and icons: over every highlight (aggro mark, glows), so no
    -- style can cover the name, level line or health (L: Border at 8 px
    -- flooded the bar). Under the cast bar, which covers the bar.
    local text = NewFrame("Frame", top)
    text:SetAllPoints(cell)
    text:SetFrameLevel(health:GetFrameLevel() + 8)

    local name = text:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)

    local aggro, aggroParts = NewAggro(cell, top, name)
    aggro:SetFrameLevel(top:GetFrameLevel() + 2) -- over the threat warning's mark (NewWarning)

    local marker = text:CreateTexture(nil, "OVERLAY")
    marker:SetTexture(MARKER_TEXTURE)
    marker:Hide()

    -- Target, focus and mouseover borders: over the aggro mark (and the
    -- threat warning), but never faded with it. 12.x drew the retail raid
    -- frame's thin white border (an atlas 1.14.2 lacks); here they're soft
    -- glows outside the bar: light blue for your target, gold for your focus,
    -- a faint white for the mouseover.
    -- Tight (4 px, L: the wide one flooded the icons beside the bar), and
    -- under the icons (Auras.lua's holder), so they're never covered.
    local selection = NewGlow(aggro, cell, 0.3, 0.7, 1, 0.85, 4)
    local focus = NewGlow(aggro, cell, FOCUS_COLOR.r, FOCUS_COLOR.g, FOCUS_COLOR.b, 0.8, 4)
    local hover = NewGlow(aggro, cell, 1, 1, 1, 0.4, 3)
    local level = aggro:GetFrameLevel()
    hover:SetFrameLevel(level + 1)
    focus:SetFrameLevel(level + 1)
    selection:SetFrameLevel(level + 2) -- (your target's glow over your focus's)
    aggroParts.soft:SetFrameLevel(level + 3)

    -- Blizzard's low health warning, added on so the name stays white. The
    -- frame's alpha shows it, the texture's pulses (List.lua).
    local lowHealth = NewFrame("Frame", top)
    lowHealth:SetAllPoints(cell)
    lowHealth:SetAlpha(0)
    local lowHealthGlow = lowHealth:CreateTexture(nil, "BACKGROUND")
    lowHealthGlow:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    lowHealthGlow:SetBlendMode("ADD")
    lowHealthGlow:SetAllPoints()
    -- (The target of target style cut it round with the CircleMask atlas,
    -- which 1.14.2 lacks; the mask stays empty and is never applied.)
    local lowHealthMask = lowHealth:CreateMaskTexture()
    lowHealthMask:SetAllPoints()

    local classification = text:CreateTexture(nil, "OVERLAY")
    classification:Hide()

    local targetName = text:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    targetName:SetJustifyH("RIGHT")
    targetName:SetWordWrap(false)
    targetName:Hide()

    -- When the enemy is attacking you: Blizzard's own combat swords (the
    -- player frame's attack icon) where its target's name would be.
    local targetYou = text:CreateTexture(nil, "OVERLAY")
    targetYou:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    targetYou:SetTexCoord(0.5, 1, 0, 0.484375)
    targetYou:Hide()

    -- The second line (PlaceName): level, type and class; health.
    local info = text:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    info:SetJustifyH("LEFT")
    info:SetWordWrap(false)
    local hp = text:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hp:SetJustifyH("RIGHT")

    local healthText = text:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    healthText:SetJustifyH("RIGHT")
    healthText:Hide()

    -- The target of target style: Blizzard's frame rebuilt from its textures
    -- (TargetofTargetFrameTemplate), at the frame's own level, under the
    -- health bar, which moves onto it (ApplyStyle).
    -- In this port the style is always the bars (EnemyFrames.lua forces it):
    -- only hidden stand-ins for its parts, so the code that touches them works.
    local tot = NewFrame("Frame", cell)
    tot:SetAllPoints(cell)
    tot:Hide()
    local portrait = tot:CreateTexture(nil, "BACKGROUND")
    local glows = NewGlows()
    local targetGlow = tot:CreateTexture(nil, "ARTWORK")
    targetGlow:SetAlpha(0)
    local power = NewFrame("StatusBar", tot)
    -- Health text on the health bar, like Blizzard's party frames': in the
    -- middle, or for Both one at each end.
    local totTexts = NewFrame("Frame", text)
    totTexts:SetAllPoints(cell)
    local totText = {}
    for _, point in ipairs({ "CENTER", "LEFT", "RIGHT" }) do
        local text = totTexts:CreateFontString(nil, "ARTWORK", "TextStatusBarText")
        text:SetPoint(point, health, point)
        text:Hide()
        totText[point:lower()] = text
    end

    -- The level, before the name, in Blizzard's difficulty color.
    local levelFrame = NewFrame("Frame", text)
    levelFrame:SetAllPoints(cell)
    local level = levelFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    level:SetJustifyH("RIGHT")
    level:SetWordWrap(false)
    level:Hide()

    local slot = { cell = cell, health = health, top = top, name = name, aggro = aggro, aggroParts = aggroParts,
        selection = selection, marker = marker, focus = focus, hover = hover, classification = classification,
        targetName = targetName, targetYou = targetYou, info = info, hp = hp, healthText = healthText, lowHealth = lowHealth, lowHealthGlow = lowHealthGlow,
        lowHealthMask = lowHealthMask, backing = backing, background = background, totText = totText, level = level,
        textLayer = text,
        tot = { frame = tot, portrait = portrait, glows = glows, target = targetGlow, power = power } }
    slot.cast = NewCastBar(slot)
    PlaceName(slot)
    PlaceCastBar(slot)
    return slot
end

-- The Style setting on a frame. In the target of target style the frame
-- replaces the backing and background, the bar moves onto it, the target
-- border becomes its glow and the low health glow goes inside the portrait.
-- Then the look settings: background opacity and fonts.
local function ApplyStyle(slot)
    local tot = ns.db.style == "TOT"
    slot.cell.roots = nil -- (Frames.lua Roots: the parts may change)
    slot.cell:SetSize(FrameSize())
    slot.tot.frame:SetShown(tot)
    SeeThrough(slot) -- (the backing and background, unless a cast runs behind the bar)
    slot.backing:SetAlpha(ns.db.backgroundAlpha)
    slot.background:SetAlpha(ns.db.backgroundAlpha)
    slot.selection:SetShown(not tot)
    slot.lowHealth:ClearAllPoints()
    slot.lowHealth:SetAllPoints(tot and slot.tot.portrait or slot.cell)
    if tot ~= (slot.lowHealthMasked == true) then
        if tot then
            slot.lowHealthGlow:AddMaskTexture(slot.lowHealthMask)
        else
            slot.lowHealthGlow:RemoveMaskTexture(slot.lowHealthMask)
        end
        slot.lowHealthMasked = tot
    end
    local health = slot.health
    health:ClearAllPoints()
    if tot then
        health:SetSize(70, 10)
        health:SetPoint("BOTTOMRIGHT", slot.cell, "RIGHT", TOT.healthAt[1], TOT.healthAt[2])
    else
        health:SetPoint("TOPLEFT", 1, -1)
        health:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    StyleBar(health)
    ApplyFont(slot.name, tot and GameFontNormalSmall or GameFontHighlightSmall, true)
    ApplyFont(slot.aggroParts.name, GameFontHighlightSmall, true)
    if slot.warning then ApplyFont(slot.warning.parts.name, GameFontHighlightSmall, true) end
    ApplyFont(slot.targetName, GameFontHighlightSmall, true)
    ApplyFont(slot.level, GameFontHighlightSmall, true)
    ApplyFont(slot.healthText, GameFontDisable)
    -- Cast text bold and outlined, like the original's, over any fill.
    for _, text in ipairs({ slot.cast.text, slot.cast.timer }) do
        ApplyFont(text, GameFontHighlightSmall, true)
        local file, size = text:GetFont()
        text:SetFont(file, size, "OUTLINE")
    end
    -- (L) The seconds left start at a fixed spot, measured once from "0.0"
    -- in their font: the spell's name sits where it always did, just left of
    -- them, but no longer moves as they count (10 s and up reach a little
    -- further right).
    local timer = slot.cast.timer
    local shown = timer:GetText()
    timer:SetText("0.0")
    timer.slot = math.ceil(timer:GetStringWidth())
    timer:SetText(shown)
    if timer.height then PlaceTwoLines(slot.cast.text, slot.cast.who, timer, timer.height) end
    ApplyFont(slot.cast.who, GameFontHighlightSmall, true)
    local file, size = slot.cast.who:GetFont()
    slot.cast.who:SetFont(file, math.max(8, size - 1), "OUTLINE")
    -- A cast bar as tall as the bar holds two lines (PlaceTwoLines): the
    -- name and the spell's each fit in half of it.
    if ns.db.castPosition ~= "BELOW" and ns.db.style ~= "TOT" then
        local cap = math.max(7, math.floor((ns.db.barHeight - 2) / 2))
        for _, text in ipairs({ slot.cast.text, slot.cast.who }) do
            local file, size = text:GetFont()
            if size > cap then text:SetFont(file, cap, "OUTLINE") end
        end
    end
    for _, text in ipairs({ slot.info, slot.hp }) do
        ApplyFont(text, GameFontHighlightSmall, true)
        local file, size, flags = text:GetFont()
        text:SetFont(file, math.max(8, size - 1), flags)
    end
    -- Battleground frames (L): a big health, a small level. The name is at
    -- the Text size (L, 2026-12-12: the bigger name was too big).
    if ns.bgProfile and not tot then
        local file, size, flags = slot.hp:GetFont()
        slot.hp:SetFont(file, size + 4, flags)
        file, size, flags = slot.info:GetFont()
        slot.info:SetFont(file, math.max(8, size - 1), flags)
    end
end

---------------------------------------------------------------------------
-- The frames
---------------------------------------------------------------------------

local slots = {} -- slots[unit] = a frame's parts
local byIndex = {} -- the same, in nameplate order

for i = 1, MAX do
    local unit = "nameplate" .. i
    -- With Click to target on, a frame doesn't take the mouse: the enemy's
    -- nameplate click area pinned to it does (Clicking.lua). With it off, it
    -- takes the mouse for the tooltip, which also keeps a click from reaching
    -- the world and clearing your target.
    local slot = NewCell()
    slot.unit = unit
    slot.cell.unit = unit
    slot.cell:EnableMouse(true) -- (Clicking.lua did this; there's no click to target here)
    slot.cell:SetScript("OnEnter", ShowTooltip)
    slot.cell:SetScript("OnLeave", HideTooltip)
    slots[unit] = slot
    byIndex[i] = slot
end

---------------------------------------------------------------------------
-- Updates
---------------------------------------------------------------------------

-- value may be a secret boolean: SetAlphaFromBoolean can test it, addon code
-- can't. inverse: shown while value is false.
local function SetShownAlpha(region, value, inverse)
    local shown, hidden = 1, 0
    if inverse then shown, hidden = 0, 1 end
    if issecretvalue(value) then
        region:SetAlphaFromBoolean(value, shown, hidden)
    else
        region:SetAlpha(value and shown or hidden)
    end
end

-- Whether you're the tank. 12.x asked Blizzard's PlayerUtil, which 1.14.2
-- lacks; this is the same idea by hand: a warrior in Defensive Stance, a
-- druid in (Dire) Bear Form, a paladin with Righteous Fury, or the tank role
-- in your group. Returns whether that changed.
local BEAR_FORMS = { [5] = true, [8] = true } -- GetShapeshiftFormID: Bear Form, Dire Bear Form
local RIGHTEOUS_FURY = GetSpellInfo(25780) -- its name in the game's language
local function IsTank()
    local _, class = UnitClass("player")
    if class == "WARRIOR" then return GetShapeshiftForm() == 2 end -- Battle 1, Defensive 2, Berserker 3
    if class == "DRUID" then return BEAR_FORMS[GetShapeshiftFormID() or 0] or false end
    if class == "PALADIN" and RIGHTEOUS_FURY then
        for i = 1, 40 do
            local name = UnitBuff("player", i)
            if not name then break end
            if name == RIGHTEOUS_FURY then return true end
        end
    end
    return UnitGroupRolesAssigned and UnitGroupRolesAssigned("player") == "TANK" or false
end

local tank = false
local function UpdateRole()
    local ok, isTank = pcall(IsTank)
    if not ok then return false end
    isTank = isTank and true or false
    local changed = isTank ~= tank
    tank = isTank
    return changed
end

-- The Highlight setting: loose enemies (a tank's), or the ones on you; By
-- your role picks for you.
local function AggroLoose()
    if ns.db.aggroOn == "AUTO" then return tank end
    return ns.db.aggroOn == "LOOSE"
end

-- The threat warning: a second aggro mark, clipped to a hidden bar's fill or
-- the part past it. The status is secret, but a bar takes it: 0 to 1 is full
-- from 1 (about to pull), 1.999 to 3 leaves room past the fill at 2 only.
local function NewWarning(slot)
    local gate = NewFrame("StatusBar", slot.top)
    gate:SetAllPoints(slot.cell)
    gate:SetStatusBarTexture(FLAT)
    gate:SetAlpha(0)
    local clip = NewFrame("Frame", slot.top)
    clip:SetFrameLevel(slot.top:GetFrameLevel()) -- its mark one over the name, one under the borders
    clip:SetClipsChildren(true)
    local aggro, parts = NewAggro(slot.cell, clip, slot.name)
    parts.glows = NewGlows(aggro)
    slot.warning = { gate = gate, clip = clip, aggro = aggro, parts = parts }
    ApplyFont(parts.name, GameFontHighlightSmall, true)
end

local function PlaceWarning(slot)
    local warning = slot.warning
    local fill = warning.gate:GetStatusBarTexture()
    warning.clip:ClearAllPoints()
    if AggroLoose() then
        warning.gate:SetMinMaxValues(1.999, 3)
        warning.clip:SetPoint("TOPLEFT", fill, "TOPRIGHT")
        warning.clip:SetPoint("BOTTOMRIGHT", warning.gate, "BOTTOMRIGHT")
    else
        warning.gate:SetMinMaxValues(0, 1)
        warning.clip:SetAllPoints(fill)
    end
end

-- One set of aggro parts in the style, color and thickness. In the target of
-- target style every style but Name color and None is the frame's own glow.
local function StyleParts(parts, glows, r, g, b)
    local style, size, bars = ns.db.aggroStyle, ns.db.aggroSize, ns.db.style ~= "TOT"
    for _, edge in ipairs(parts.edges) do
        edge.texture:SetShown(bars and style == "BORDER")
        edge.texture:SetColorTexture(r, g, b)
        if edge.across then edge.texture:SetHeight(size) else edge.texture:SetWidth(size) end
    end
    for _, arm in ipairs(parts.corners) do
        arm.texture:SetShown(bars and style == "CORNERS")
        arm.texture:SetColorTexture(r, g, b)
        if arm.across then arm.texture:SetSize(CORNER_LENGTH, size) else arm.texture:SetSize(size, CORNER_LENGTH) end
    end
    parts.glow:SetShown(bars and style == "GLOW")
    parts.glow:SetVertexColor(r, g, b)
    if parts.soft then
        parts.soft:SetShown(bars and style == "SOFT")
        parts.soft:SetGlowColor(r, g, b, 0.9)
    end
    -- Soft glow: a 3 px stripe down the left edge too, so an enemy on you
    -- stands out at a glance in a long list.
    parts.stripe:SetShown(bars and (style == "STRIPE" or (style == "SOFT" and parts.soft ~= nil)))
    parts.stripe:SetColorTexture(r, g, b)
    parts.stripe:SetWidth(style == "SOFT" and 3 or size * 2)
    parts.name:SetShown(style == "NAME")
    parts.name:SetTextColor(r, g, b)
    for _, glow in ipairs(glows) do
        glow:SetShown(not bars and style ~= "NAME" and style ~= "NONE")
        glow:SetVertexColor(r, g, b)
    end
end

local function StyleWarning(slot)
    if ns.db.threatWarning and not slot.warning then NewWarning(slot) end
    local warning = slot.warning
    if not warning then return end
    warning.aggro:SetShown(ns.db.threatWarning)
    if not ns.db.threatWarning then return end
    local r, g, b = ColorRGB("highlightColor")
    local color = (r > 0.8 and g > 0.8 and b < 0.4) and WARN_COLOR_ALT or WARN_COLOR -- (a yellowish highlight)
    StyleParts(warning.parts, warning.parts.glows, color:GetRGB())
    for _, glow in ipairs(warning.parts.glows) do glow:SetAlpha(1) end -- (NewGlows makes them clear)
    PlaceWarning(slot)
end

local function StyleAggro(slot)
    StyleParts(slot.aggroParts, slot.tot.glows, ColorRGB("highlightColor"))
    StyleWarning(slot)
end

-- isTanking is secret in a fight. Highlight on loose enemies shows the mark
-- while it's false.
local function ShowAggro(slot, isTanking)
    local loose = AggroLoose()
    SetShownAlpha(slot.aggro, isTanking, loose)
    for _, glow in ipairs(slot.tot.glows) do SetShownAlpha(glow, isTanking, loose) end
    if ns.db.aggroStyle == "NAME" then
        SetShownAlpha(slot.name, isTanking, not loose)
    else
        slot.name:SetAlpha(1)
    end
end

-- status: the threat status, secret in a fight, nil off the threat list (0).
-- For a tank the warning shows while it's on you, otherwise while it isn't.
local function ShowWarning(slot, isTanking, status)
    local warning = slot.warning
    if not warning then return end
    SetShownAlpha(warning.aggro, isTanking, not AggroLoose())
    warning.gate:SetValue((issecretvalue(status) or status ~= nil) and status or 0)
end

-- Both may be secret: the bar takes them as they are.
local function SetHealth(bar, maxHealth, health)
    bar:SetMinMaxValues(0, maxHealth)
    bar:SetValue(health)
end

-- Like Blizzard's status text. health and maxHealth may be secret:
-- AbbreviateLargeNumbers and the text take them. percent: 0 to 100.
local function ShowHealthText(slot, health, maxHealth, percent)
    local mode, tot = ns.db.healthText, ns.db.style == "TOT"
    local text = tot and slot.totText.center or slot.healthText
    if mode == "NUMERIC" then
        text:SetFormattedText("%s / %s", AbbreviateLargeNumbers(health), AbbreviateLargeNumbers(maxHealth))
    elseif mode == "PERCENT" then
        text:SetFormattedText("%d%%", percent)
    elseif mode == "BOTH" and tot then
        slot.totText.left:SetFormattedText("%d%%", percent)
        slot.totText.right:SetText(AbbreviateLargeNumbers(health))
    elseif mode == "BOTH" then
        text:SetFormattedText("%d%% %s", percent, AbbreviateLargeNumbers(health))
    end
end

-- The second line (PlaceName). Left: the level in Blizzard's difficulty
-- color ("+" for elites, "??" for bosses), the creature type in gray, and the
-- class in its class color (not for monster warriors: most monsters are, so
-- it would say nothing). Right: the health, real if MobHealth3 (or
-- RealMobHealth) knows it, else the percentage this server sends.
local function Hex(color)
    return ("%02x%02x%02x"):format(math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5),
        math.floor(color.b * 255 + 0.5))
end
-- (Also for the Test samples, which have no unit.)
local function InfoText(level, classification, creatureType, className, class, isPlayer)
    local elite = classification == "elite" or classification == "rareelite" or classification == "worldboss"
    local parts = {}
    if ns.bgProfile and isPlayer and level and level >= (MAX_PLAYER_LEVEL or 60) then
        -- Battleground frames: no level at 60; it only says something below (L).
    elseif level and level > 0 then
        parts[1] = ("|cff%s%d%s|r"):format(Hex(GetCreatureDifficultyColor(level)), level, elite and "+" or "")
    else
        parts[1] = "|cffff3030??|r"
    end
    if creatureType and not isPlayer then parts[#parts + 1] = "|cffa8a8a8" .. creatureType .. "|r" end
    local color = class and RAID_CLASS_COLORS[class]
    -- Battleground frames: no class name; the class color says it (L).
    if ns.bgProfile and isPlayer then color = nil end
    if className and color and (isPlayer or class ~= "WARRIOR") then
        parts[#parts + 1] = ("|cff%s%s|r"):format(Hex(color), className)
    end
    return table.concat(parts, " ")
end
local function UpdateInfo(slot)
    if not ns.db.showInfo then return end
    local unit = slot.unit
    local className, class = UnitClass(unit)
    slot.info:SetText(InfoText(UnitLevel(unit), UnitClassification(unit), UnitCreatureType(unit), className, class,
        UnitIsPlayer(unit)))
end

local function ShortNumber(n)
    if n >= 1e6 then return ("%.1fm"):format(n / 1e6) end
    if n >= 1e4 then return ("%dk"):format(math.floor(n / 1e3 + 0.5)) end
    if n >= 1e3 then return ("%.1fk"):format(n / 1e3) end
    return tostring(math.floor(n + 0.5))
end
local function UpdateHpText(slot)
    if not ns.db.showInfo then return end
    local unit = slot.unit
    local cur, max
    local real = _G.RealMobHealth
    if real and real.GetUnitHealth then
        local ok, c, m = pcall(real.GetUnitHealth, unit)
        if ok and type(c) == "number" and type(m) == "number" then cur, max = c, m end
    end
    if not cur then cur, max = UnitHealth(unit), UnitHealthMax(unit) end
    if not (cur and max and max > 0) then
        slot.hp:SetText("")
    elseif max > 100 then
        slot.hp:SetText(ShortNumber(cur))
    else
        slot.hp:SetFormattedText("%d%%", math.floor(cur / max * 100 + 0.5))
    end
end

-- 12.x had the game work out these from the secret health percent with
-- curves; 1.14.2 reads it, so it's plain math. The glow shows under the Low
-- health setting. By health: the yellow layer goes from clear at full health
-- to opaque at half, the red one from clear at half to opaque at none.
local UpdateHealth, UpdateGradient
do
    -- 0 to 1 (0 for a unit with no maximum yet).
    local function HealthFraction(unit)
        local maxHealth = UnitHealthMax(unit)
        if not maxHealth or maxHealth <= 0 then return 0 end
        return math.max(0, math.min(1, (UnitHealth(unit) or 0) / maxHealth))
    end
    local function GradientAlpha(key, fraction)
        if key == "mid" then return fraction >= 0.5 and (1 - fraction) * 2 or 1 end
        return fraction < 0.5 and (0.5 - fraction) * 2 or 0 -- "low"
    end
    -- bars: the frame's own bar and, if it has one, the nameplate's.
    function UpdateGradient(slot)
        if ns.db.barColor ~= "HEALTH" or ns.db.style == "TOT" then return end
        local fraction = HealthFraction(slot.unit)
        for key in pairs(slot.health.gradient) do
            local alpha = GradientAlpha(key, fraction)
            slot.health.gradient[key]:SetAlpha(alpha * (slot.seeAlpha or 1))
            if slot.plateBar then slot.plateBar.gradient[key]:SetAlpha(alpha) end
        end
    end
    -- (On this client a monster's health is a percentage, 0 to 100, unless
    -- it's in your group: so Numeric shows "64 / 100" for monsters.)
    function UpdateHealth(slot)
        local maxHealth, health = UnitHealthMax(slot.unit), UnitHealth(slot.unit)
        SetHealth(slot.health, maxHealth, health)
        if slot.plateBar then SetHealth(slot.plateBar, maxHealth, health) end
        local fraction = HealthFraction(slot.unit)
        if ns.db.healthText ~= "NONE" then
            ShowHealthText(slot, health, maxHealth, math.floor(fraction * 100 + 0.5))
        end
        local onBar = ns.db.healthText ~= "NONE" and ns.db.style ~= "TOT"
        if slot.healthText:IsShown() ~= onBar then
            slot.healthText:SetShown(onBar)
            PlaceName(slot)
        end
        if ns.db.lowHealthGlow then
            slot.lowHealth:SetAlpha(fraction < ns.db.lowHealth and 1 or 0)
        else
            slot.lowHealth:SetAlpha(0)
        end
        UpdateGradient(slot)
        UpdateHpText(slot)
    end
end

-- A 1.12.1 server sends no threat (no such packets in vanilla), so the API
-- has no answer: then "it's attacking you" means its target is you. If the
-- proxy ever does send threat, that's used instead.
local function UpdateThreat(slot)
    local isTanking, status = UnitDetailedThreatSituation("player", slot.unit)
    if isTanking == nil then
        isTanking, status = UnitIsUnit(slot.unit .. "target", "player") and true or false, nil
    end
    ShowAggro(slot, isTanking)
    ShowWarning(slot, isTanking, status)
end

-- 1.14.2 has no SetSpriteSheetCell: the icon's cell of the 4 by 4 sheet by
-- texture coordinates (1-4 the top row, 5-8 the second).
local function ShowMarker(slot, index)
    local shown = ns.db.markerPosition ~= "NONE" and index and true or false
    if shown then
        local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
        slot.marker:SetTexCoord(column / 4, (column + 1) / 4, row / 4, (row + 1) / 4)
    end
    if slot.marker:IsShown() ~= shown then
        slot.marker:SetShown(shown)
        PlaceName(slot)
    end
end

local function UpdateMarker(slot)
    ShowMarker(slot, GetRaidTargetIndex(slot.unit))
end

local function UpdateTarget(slot)
    local isTarget = UnitIsUnit(slot.unit, "target")
    SetShownAlpha(slot.selection, isTarget)
    SetShownAlpha(slot.tot.target, isTarget)
end

local function UpdateFocus(slot)
    if ns.db.showFocus then SetShownAlpha(slot.focus, UnitIsUnit(slot.unit, "focus")) else slot.focus:SetAlpha(0) end
end

local function ShowClassification(slot, classification)
    local atlas = ns.db.showClassification and CLASSIFICATION_ATLASES[classification]
    if atlas then slot.classification:SetAtlas(atlas) end
    if slot.classification:IsShown() ~= (atlas and true or false) then
        slot.classification:SetShown(atlas and true or false)
        PlaceName(slot)
    end
end

local function UpdateClassification(slot)
    local classification = UnitClassification(slot.unit)
    if issecretvalue(classification) then classification = nil end
    ShowClassification(slot, classification)
    UpdateInfo(slot)
end

-- Blizzard's difficulty color for the level (UnitLevel isn't secret; a
-- secret one would show as it is, in white). Bosses are "??".
local function ShowLevel(slot, level)
    local text = slot.level
    local shown = ns.db.showLevel and (issecretvalue(level) or level ~= nil)
    if shown then
        local color = HIGHLIGHT_FONT_COLOR
        if issecretvalue(level) then
            text:SetText(level)
        elseif level > 0 then
            text:SetText(("%d"):format(level))
            color = GetCreatureDifficultyColor(level)
        else
            text:SetText("??")
            color = QuestDifficultyColors and QuestDifficultyColors.impossible or RED_FONT_COLOR
        end
        text:SetTextColor(color.r, color.g, color.b)
    end
    if text:IsShown() ~= shown then
        text:SetShown(shown)
        PlaceName(slot)
    end
end

local function UpdateLevel(slot)
    UpdateInfo(slot)
    ShowLevel(slot, ns.db.showLevel and UnitLevel(slot.unit) or nil)
end

-- name: who the enemy is attacking, or nil. A secret name can't be compared,
-- not even with nil.
-- isYou: the enemy is attacking you: the swords icon instead of your name.
local function ShowTargetOf(slot, name, class, isPlayer, isYou)
    local text = slot.targetName
    local youShown = ns.db.showTargetOf and isYou and true or false
    if youShown then name = nil end
    local youChanged = slot.targetYou:IsShown() ~= youShown
    slot.targetYou:SetShown(youShown)
    local shown = ns.db.showTargetOf and (issecretvalue(name) or name ~= nil)
    if shown then
        text:SetText(name)
        local color = isPlayer and not issecretvalue(class) and RAID_CLASS_COLORS[class] or HIGHLIGHT_FONT_COLOR
        text:SetTextColor(color.r, color.g, color.b)
    end
    -- A new name changes the room it takes (PlaceName), not only showing it.
    local changed = youChanged or text:IsShown() ~= shown or (shown and text:GetText() ~= slot.placedTargetName)
    text:SetShown(shown)
    if changed then
        slot.placedTargetName = shown and text:GetText() or nil
        PlaceName(slot)
    end
end

-- (L: incoming pain) the cast bar's red pulse: an enemy player who targets
-- you (slot.onMe) while the cast bar shows.
local function UpdatePain(slot)
    local pain = slot.cast and slot.cast.pain
    if not pain then return end
    local on = slot.onMe and not slot.rosterName and slot.cast.frame:IsShown() and true or false
    if on == pain:IsShown() then return end
    pain:SetShown(on)
    if on then pain.pulse:Play() else pain.pulse:Stop() end
end

-- slot.onMe: an enemy player with you as their target. Their active icons
-- glow red (Auras.lua Layout) and their cast bar pulses red (UpdatePain).
local function SetOnMe(slot, onMe)
    onMe = onMe and true or nil
    if slot.onMe == onMe then return end
    slot.onMe = onMe
    UpdatePain(slot)
    if ns.LayoutIcons then ns.LayoutIcons(slot) end
end

local function UpdateEnemyTarget(slot)
    local target = slot.unit .. "target"
    SetOnMe(slot, UnitIsPlayer(slot.unit) and UnitIsUnit(target, "player"))
    if ns.db.showTargetOf and UnitExists(target) then
        local _, class = UnitClass(target)
        local name = UnitName(target)
        if not issecretvalue(name) and name == nil then name = UNKNOWN end
        ShowTargetOf(slot, name, class, UnitIsPlayer(target), UnitIsUnit(target, "player"))
    else
        ShowTargetOf(slot, nil)
    end
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
-- The spell, its times and whether it can be interrupted may be secret. The
-- bar runs from the cast's start to its end with the time now as its value,
-- so it fills without math on them. A channel's color is drawn under the bar,
-- and the fill, in the background's look, covers it from the right.

local casting = {} -- casting[slot] while its cast bar runs

local function HideCast(slot)
    slot.cast.frame:Hide()
    SeeThrough(slot)
    slot.cast.interrupted = nil
    casting[slot] = nil
    UpdatePain(slot)
end

local castTicker = CreateFrame("Frame")
castTicker:Hide()

-- startTime, endTime: milliseconds, like UnitCastingInfo's.
local function StartCast(slot, isChannel, text, texture, startTime, endTime, notInterruptible)
    local cast = slot.cast
    local bar = cast.bar
    cast.interrupted = nil
    -- A channel: its green under the bar, and the fill dark like a cast's
    -- background, covering it from the right as time runs.
    if isChannel then
        SetShaded(cast.background, CHANNEL_COLOR)
        bar:SetStatusBarColor(CAST_BACK[1], CAST_BACK[2], CAST_BACK[3], 1)
    else
        cast.background:SetColorTexture(unpack(CAST_BACK))
        bar:SetStatusBarColor(CAST_COLOR[1], CAST_COLOR[2], CAST_COLOR[3], 1)
    end
    bar:SetReverseFill(isChannel)
    -- Seconds since the cast started, not the game's milliseconds since it
    -- started: those are so big that a bar (single precision) rounds them to
    -- steps of a tenth of a second or more, and the fill moved in jerks.
    cast.startMs, cast.endMs = startTime, endTime
    bar:SetMinMaxValues(0, math.max(0.001, (endTime - startTime) / 1000))
    bar:SetValue(GetTime() - startTime / 1000)
    local fill = bar:GetStatusBarTexture()
    cast.grayFill:SetAllPoints(fill)
    cast.spark:ClearAllPoints()
    cast.spark:SetPoint("CENTER", fill, isChannel and "LEFT" or "RIGHT")
    cast.spark:Show()
    SetShownAlpha(cast.grayFill, not isChannel and notInterruptible)
    SetShownAlpha(cast.grayBackground, isChannel and notInterruptible)
    cast.icon:SetTexture(texture)
    SetShownAlpha(cast.icon, notInterruptible, true)
    SetShownAlpha(cast.shield, notInterruptible)
    cast.text:SetText(text)
    FitCastText(cast)
    cast.who:SetText(slot.name:GetText())
    cast.who:SetTextColor(slot.name:GetTextColor()) -- (its class color, as on the bar)
    if ns.db.castFlash then SetShownAlpha(cast.flash, notInterruptible, true) else cast.flash:SetAlpha(0) end
    if ns.db.castOnlyInterruptible then SetShownAlpha(cast.frame, notInterruptible, true) else cast.frame:SetAlpha(1) end
    cast.frame:Show()
    SeeThrough(slot)
    casting[slot] = true
    castTicker:Show()
    UpdatePain(slot)
end

-- A secret value counts as there.
local function Present(value)
    return issecretvalue(value) or value ~= nil
end

-- An interrupted cast stays red for a moment.
-- Only a true boolean counts: a 1.12.1 server has no "can't be interrupted"
-- flag, and in case this client's returns are shifted, a spell ID where the
-- flag should be mustn't read as true.
local function UpdateCast(slot)
    local unit = slot.unit
    local isChannel = false
    local name, text, texture, startTime, endTime, _, _, notInterruptible = ns.UnitCastingInfo(unit)
    if not Present(name) then
        isChannel = true
        name, text, texture, startTime, endTime, _, notInterruptible = ns.UnitChannelInfo(unit)
    end
    text = text or name -- (the library gives only the spell's name)
    notInterruptible = notInterruptible == true
    if Present(name) and not (startTime and endTime) then name = nil end -- (no times: nothing to draw)
    if ns.db.showCasts and Present(name) then
        StartCast(slot, isChannel, text, texture, startTime, endTime, notInterruptible)
    elseif not slot.cast.interrupted then
        HideCast(slot)
    end
end

-- Blizzard's interrupted look: full, red, "Interrupted".
local function ShowInterrupted(slot)
    if not ns.db.showCasts then return end
    local cast = slot.cast
    local bar = cast.bar
    casting[slot] = nil
    cast.background:SetColorTexture(unpack(CAST_BACK))
    bar:SetStatusBarColor(FAILED_COLOR[1], FAILED_COLOR[2], FAILED_COLOR[3], 1)
    bar:SetReverseFill(false)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    cast.grayFill:SetAlpha(0)
    cast.grayBackground:SetAlpha(0)
    cast.flash:SetAlpha(0)
    cast.spark:Hide()
    cast.text:SetText(INTERRUPTED)
    FitCastText(cast)
    cast.frame:SetAlpha(1)
    cast.frame:Show()
    SeeThrough(slot)
    local run = {}
    cast.interrupted = run
    C_Timer.After(INTERRUPTED_SECONDS, function()
        if cast.interrupted == run then HideCast(slot) end
    end)
end

-- The glow flashes like Blizzard's, a second up and a second down. A test
-- sample's cast starts over at its end.
castTicker:SetScript("OnUpdate", function()
    local now = GetTime()
    local ms, glow = now * 1000, 0.5 + 0.5 * math.sin(now * math.pi)
    local any = false
    for slot in pairs(casting) do
        any = true
        local cast = slot.cast
        if cast.repeatMs and ms >= cast.endMs then
            cast.endMs = ms + cast.repeatMs
            cast.startMs = ms
            cast.bar:SetMinMaxValues(0, cast.repeatMs / 1000)
        end
        cast.bar:SetValue((ms - (cast.startMs or ms)) / 1000)
        if cast.endMs then cast.timer:SetFormattedText("%.1f", math.max(0, (cast.endMs - ms) / 1000)) end
        cast.glow:SetAlpha(glow)
    end
    if not any then castTicker:Hide() end
end)

local function ColorPlateBar(bar, r, g, b)
    bar:SetStatusBarColor(r, g, b)
    for _, layer in ipairs(bar.layers) do layer:SetVertexColor(r, g, b) end
end

-- Whether the enemy is part of a quest of yours. Asked only with the setting on.
local function OnQuest(unit)
    local related = C_QuestLog.UnitIsRelatedToActiveQuest and C_QuestLog.UnitIsRelatedToActiveQuest(unit)
    return not issecretvalue(related) and related == true
end

-- The Bar color setting: the hostile or neutral color by the enemy's reaction
-- (the game's red or yellow), class colors for players, the full health color
-- for By health (its layers do the rest), or the custom color. Quest enemies
-- get the quest colors with the reaction or class colors.
local function BarColor(unit)
    local mode = ns.db.barColor
    if mode == "CUSTOM" then return ColorRGB("barCustomColor") end
    if mode == "HEALTH" then return ColorRGB("healthFullColor") end
    local r, g = UnitSelectionColor(unit)
    local neutral = r > 0.5 and g > 0.5
    if ns.db.questColor and OnQuest(unit) then return ColorRGB(neutral and "questNeutralColor" or "questHostileColor") end
    if mode == "CLASS" and UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        local color = not issecretvalue(class) and class and RAID_CLASS_COLORS[class]
        if color then return color.r, color.g, color.b end
    end
    return ColorRGB(neutral and "neutralColor" or "hostileColor")
end

local GRADIENT_COLORS = { mid = "healthHalfColor", low = "healthLowColor" }
local function ShowGradient(bar, shown, muted)
    for key, layer in pairs(bar.gradient) do
        layer:SetShown(shown)
        local r, g, b = ColorRGB(GRADIENT_COLORS[key])
        if muted then r, g, b = r * MUTED, g * MUTED, b * MUTED end
        layer:SetVertexColor(r, g, b)
    end
end

-- Name and bar color. With Click to target the color is on the nameplate's
-- bar, bright, and the frame's own is darker where that one doesn't reach.
-- The target of target style keeps its art's color and gets the portrait.
local function UpdateLook(slot)
    local name = UnitName(slot.unit)
    slot.name:SetText(name)
    slot.aggroParts.name:SetText(name)
    if slot.warning then slot.warning.parts.name:SetText(name) end
    local r, g, b = 1, 1, 1
    if ns.db.style == "TOT" then
        SetPortraitTexture(slot.tot.portrait, slot.unit)
    else
        r, g, b = BarColor(slot.unit)
    end
    if slot.plateBar then ColorPlateBar(slot.plateBar, r, g, b) end
    local muted = ClickToTarget() and slot.plateBar and ns.db.style ~= "TOT"
    if muted then r, g, b = r * MUTED, g * MUTED, b * MUTED end
    slot.health:SetStatusBarColor(r, g, b, slot.seeAlpha or 1)
    local gradient = ns.db.barColor == "HEALTH" and ns.db.style ~= "TOT"
    ShowGradient(slot.health, gradient, muted)
    if slot.plateBar then ShowGradient(slot.plateBar, gradient) end
    UpdateGradient(slot) -- (a color sets a texture's alpha back to 1)
end

-- Blizzard's art for the enemy's power type (as UnitFrameManaBar_UpdateType
-- picks it), or the plain mana bar in the type's color.
local function UpdatePower(slot)
    if ns.db.style ~= "TOT" then return end
    local power = slot.tot.power
    local _, token, r, g, b = UnitPowerType(slot.unit)
    local info = token and PowerBarColor and PowerBarColor[token]
    local art = TOT.bar .. "Mana"
    if info then
        art = info.atlasElementName and TOT.bar .. info.atlasElementName or info.atlas or art
        r, g, b = 1, 1, 1
    elseif r then
        art = TOT.bar .. "Mana-Status"
    else
        r, g, b = 1, 1, 1
    end
    if slot.tot.powerArt ~= art then
        power:SetStatusBarTexture(art) -- (only on a change: the mask stays on the bar's texture)
        slot.tot.powerArt = art
    end
    power:SetStatusBarColor(r, g, b)
    power:SetMinMaxValues(0, UnitPowerMax(slot.unit))
    power:SetValue(UnitPower(slot.unit))
end

-- Enemies not in combat are faded, like an out-of-range raid member.
local function UpdateFade(slot)
    local alpha = UnitAffectingCombat(slot.unit) and 1 or FADED
    slot.health:SetAlpha(alpha)
    slot.tot.frame:SetAlpha(alpha)
    if slot.plateBar then slot.plateBar:SetAlpha(alpha) end
end

ns.Park, ns.Reveal, ns.PlaceName, ns.CastRoom, ns.PlaceCastBar = Park, Reveal, PlaceName, CastRoom, PlaceCastBar
ns.NewCell, ns.ApplyStyle, ns.slots, ns.byIndex, ns.StyleAggro = NewCell, ApplyStyle, slots, byIndex, StyleAggro
ns.ShowAggro, ns.ShowHealthText, ns.UpdateHealth = ShowAggro, ShowHealthText, UpdateHealth
ns.UpdateThreat, ns.ShowMarker, ns.UpdateMarker = UpdateThreat, ShowMarker, UpdateMarker
ns.UpdateTarget, ns.UpdateFocus, ns.ShowClassification = UpdateTarget, UpdateFocus, ShowClassification
ns.UpdateClassification, ns.ShowTargetOf = UpdateClassification, ShowTargetOf
ns.UpdateEnemyTarget, ns.casting, ns.HideCast, ns.StartCast = UpdateEnemyTarget, casting, HideCast, StartCast
ns.SetOnMe = SetOnMe -- (Test.lua: samples that target you)
ns.Present, ns.UpdateCast, ns.ShowInterrupted, ns.UpdateLook = Present, UpdateCast, ShowInterrupted, UpdateLook
ns.UpdatePower, ns.UpdateFade = UpdatePower, UpdateFade
ns.SetArt, ns.NewGradient, ns.ShowGradient, ns.UpdateGradient = SetArt, NewGradient, ShowGradient, UpdateGradient
ns.InfoText, ns.ShortNumber = InfoText, ShortNumber
-- For Auras.lua's crowd control bar, which looks like a cast bar.
ns.NewGlow, ns.ApplyFont, ns.SetShaded, ns.PlaceTwoLines = NewGlow, ApplyFont, SetShaded, PlaceTwoLines
ns.AddTextShade = AddTextShade
ns.CAST_TEXTURE, ns.CAST_SPARK, ns.CAST_BACK = CAST_TEXTURE, CAST_SPARK, CAST_BACK
ns.ShowLevel, ns.UpdateLevel, ns.UpdateRole, ns.ShowWarning = ShowLevel, UpdateLevel, UpdateRole, ShowWarning
