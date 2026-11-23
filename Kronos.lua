-- What Test.lua and Clicking.lua gave the other files in the 12.x version.
-- RegisterSettings is a stand-in that Settings.lua replaces (it stays only
-- if Settings.lua didn't load).

local _, ns = ...

local AnchorGrid, FrameSize, holder, title = ns.AnchorGrid, ns.FrameSize, ns.holder, ns.title
local ApplyStyle, PlaceCastBar, PlaceName, StyleAggro = ns.ApplyStyle, ns.PlaceCastBar, ns.PlaceName, ns.StyleAggro
local ForEachListed, Layout, UpdateRole, UpdateThreat = ns.ForEachListed, ns.Layout, ns.UpdateRole, ns.UpdateThreat
local byIndex = ns.byIndex
if not (ns.NewFrame and ns.Layout and ns.UpdateSlot) then return end -- (a file before this one didn't load)

-- From Test.lua: Bar size, Rows or Style changed.
local function UpdateSize()
    local width = FrameSize()
    title:SetWidth(width)
    holder:SetWidth(width)
    AnchorGrid()
    for _, slot in ipairs(byIndex) do
        ApplyStyle(slot)
        PlaceName(slot)
        PlaceCastBar(slot)
        if ns.StyleAuras then ns.StyleAuras(slot) end
    end
    if ns.testing and ns.ShowSamples then ns.ShowSamples() end
    if ns.StyleRoster then ns.StyleRoster() end
    Layout()
end

-- From Settings.lua: the Highlight setting or your role changed.
local function OnAggroChanged()
    UpdateRole()
    for _, slot in ipairs(byIndex) do StyleAggro(slot) end
    ForEachListed(UpdateThreat)
end

local function Nothing() end

ns.UpdateSize, ns.OnAggroChanged = UpdateSize, OnAggroChanged
ns.EndTest = ns.EndTest or Nothing -- (Test.lua's, when it loaded)
ns.RetryDebuffLook, ns.RegisterSettings = Nothing, Nothing
