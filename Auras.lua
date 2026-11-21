-- The icons on a frame: debuffs, buffs you can dispel and crowd control.
-- The 12.x version filled them through Blizzard's aura container, which
-- 1.14.2 doesn't have; the UnitAura version comes in Phase 4. Until then this
-- file only holds the full update a newly listed enemy gets.

local _, ns = ...

local StyleAggro, UpdateCast, UpdateClassification = ns.StyleAggro, ns.UpdateCast, ns.UpdateClassification
local UpdateEnemyTarget, UpdateFade, UpdateFocus = ns.UpdateEnemyTarget, ns.UpdateFade, ns.UpdateFocus
local UpdateHealth, UpdateLook, UpdateMarker = ns.UpdateHealth, ns.UpdateLook, ns.UpdateMarker
local UpdatePower, UpdateTarget, UpdateThreat = ns.UpdatePower, ns.UpdateTarget, ns.UpdateThreat
local UpdateLevel = ns.UpdateLevel
if not UpdateLook then return end -- (a file before this one didn't load)

local function UpdateAuras() end -- (Phase 4)

-- Everything on a frame, for an enemy that just joined.
local function UpdateSlot(slot)
    UpdateLook(slot)
    StyleAggro(slot)
    UpdateMarker(slot)
    UpdateHealth(slot)
    UpdateThreat(slot)
    UpdateTarget(slot)
    UpdateFocus(slot)
    UpdateClassification(slot)
    UpdateLevel(slot)
    UpdateEnemyTarget(slot)
    UpdateFade(slot)
    UpdatePower(slot)
    UpdateAuras(slot)
    UpdateCast(slot)
end

ns.UpdateAuras, ns.UpdateSlot = UpdateAuras, UpdateSlot
