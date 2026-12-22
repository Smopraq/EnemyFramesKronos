-- BossSlot: puts a mob you choose in boss1, boss2, boss3, boss4 or boss5, so
-- a secure button or a macro can target exactly that mob, also among mobs
-- with the same name. Needs a jimsproxy with the "BOSS" command; without it
-- nothing is sent and nothing changes.
--
--   BossSlot.Set(1, guid)  this mob is now boss1 (guid: from UnitGUID; nil or
--                          anything but a creature or pet empties the slot)
--   BossSlot.Clear(1)      boss1 is empty again
--   BossSlot.IsReady()     true once the proxy has answered
--
-- Set and Clear return true when the message was sent. The mob is in the slot
-- a moment later, after the trip to the proxy and back: call Set when the
-- mouse comes over a button, not in its click.
--
-- One file, no dependencies. Every addon can include its own copy: they share
-- one BossSlot, and the newest version wins. The slots are shared too: when
-- two addons use the same slot, the last Set wins.

local VERSION = 1
if BossSlot and (BossSlot.version or 0) >= VERSION then return end

local lib = BossSlot or {}
BossSlot = lib
lib.version = VERSION

local PREFIX = "JP" -- (the proxy keeps these messages from the server)

local function Send(message)
    return C_ChatInfo.SendAddonMessage(PREFIX, "BOSS\t" .. message, "WHISPER", UnitName("player"))
end

local function CheckSlot(slot)
    if slot ~= 1 and slot ~= 2 and slot ~= 3 and slot ~= 4 and slot ~= 5 then
        error("BossSlot: the slot must be a number from 1 to 5", 3)
    end
end

function lib.IsReady()
    return lib.ready == true
end

function lib.Set(slot, guid)
    CheckSlot(slot)
    if not lib.ready then return false end
    return Send("SET\t" .. slot .. "\t" .. (guid or ""))
end

function lib.Clear(slot)
    CheckSlot(slot)
    if not lib.ready then return false end
    return Send("CLEAR\t" .. slot)
end

-- HELLO at a loading screen until the proxy answers OK. It changes no slot.
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
lib.frame = lib.frame or CreateFrame("Frame")
lib.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
lib.frame:RegisterEvent("CHAT_MSG_ADDON")
lib.frame:SetScript("OnEvent", function(_, event, prefix, message)
    if event == "PLAYER_ENTERING_WORLD" then
        if not lib.ready then Send("HELLO") end
    elseif prefix == PREFIX and message == "BOSS\tOK" then
        lib.ready = true
    end
end)
if IsLoggedIn() and not lib.ready then Send("HELLO") end -- (loaded later, on demand)
