-- HunterHelper module: AutoTrack. Switches minimap tracking to the track that matches
-- the creature type of your target.
--
-- Rules this file keeps:
--  * UnitCreatureType and the spell cooldown fields can be secret values. A secret is never
--    compared, indexed or used in arithmetic here; if one shows up we do nothing with it.
--  * No Blizzard-owned global is written (the slash command only adds its own key to
--    SlashCmdList) and nothing is hooked.
--  * C_Minimap.SetTracking is called untainted, in or out of combat (it has no combat
--    restriction). If it does not take effect, or the client reports it blocked or forbidden for
--    this addon out of combat, we fall back to a secure button the player keybinds. Its "spell"
--    attribute is only ever changed out of combat.
--  * The toggle keybind only flips db.enabled. While off, refresh() returns before any tracking
--    or secure attribute change.
--  * If the client blocks SetTracking in combat, we remember that, hold the switch until combat
--    ends and stay in automatic mode.
--  * Hunter Track spells start the global cooldown (GCD), and a switch made during the GCD fails.
--    So before every switch we ask C_Spell.GetSpellCooldown(61304) (the GCD spell). If it is
--    active we do not call SetTracking: one single switch is queued, and when the GCD ends the
--    current target is read again, so quick retargeting always ends on the latest target. A
--    failure caused by the GCD never counts toward the keybind fallback.
--
-- Forever (Midnight 12.x engine, Interface 16001) API notes, checked against the forever branch of
-- Gethe/wow-ui-source (Blizzard_APIDocumentationGenerated):
--   * C_Spell.GetSpellCooldown(spellIdentifier) returns SpellCooldownInfo, and is marked
--     SecretWhenCooldownsRestricted. isActive and isEnabled are NeverSecret; startTime and duration
--     may be secret. isOnGCD is NeverSecret but is only to be trusted inside a SPELL_UPDATE_COOLDOWN
--     event. So the GCD test uses isActive of the GCD spell, and the remaining time is only used
--     when it is not secret (otherwise we poll in short steps and listen for SPELL_UPDATE_COOLDOWN).
--   * C_Minimap.SetTracking(index, on), GetNumTrackingTypes, GetTrackingInfo, C_Timer.After.
--   * Events SPELL_UPDATE_COOLDOWN, MINIMAP_UPDATE_TRACKING, ADDON_ACTION_BLOCKED/FORBIDDEN.
local _, ns = ...
ns = ns or {}

local issecret = issecretvalue or function() return false end

-- Creature type IDs, as returned second by UnitCreatureType. Locale safe.
local TYPE_BY_ID = {
	[1] = "BEAST", [2] = "DRAGONKIN", [3] = "DEMON", [4] = "ELEMENTAL",
	[5] = "GIANT", [6] = "UNDEAD", [7] = "HUMANOID",
}
-- English names, used only when the client gives no usable ID. Not locale safe.
local TYPE_BY_NAME = {
	Beast = "BEAST", Dragonkin = "DRAGONKIN", Demon = "DEMON", Elemental = "ELEMENTAL",
	Giant = "GIANT", Undead = "UNDEAD", Humanoid = "HUMANOID",
}
-- Hunter tracking spell per type. Matched against GetTrackingInfo(i).spellID,
-- with the localised spell name as a second chance.
local TRACK_SPELL = {
	BEAST = 1494, HUMANOID = 19883, UNDEAD = 19884, DEMON = 19878,
	ELEMENTAL = 19880, GIANT = 19882, DRAGONKIN = 19879,
}
local WORDS = {
	beast = "BEAST", beasts = "BEAST", humanoid = "HUMANOID", humanoids = "HUMANOID",
	undead = "UNDEAD", demon = "DEMON", demons = "DEMON", elemental = "ELEMENTAL",
	elementals = "ELEMENTAL", giant = "GIANT", giants = "GIANT", dragonkin = "DRAGONKIN",
}
local LABEL = {
	BEAST = "beasts", HUMANOID = "humanoids", UNDEAD = "undead", DEMON = "demons",
	ELEMENTAL = "elementals", GIANT = "giants", DRAGONKIN = "dragonkin",
}

local DEFAULTS = { enabled = true, scope = "attackable", default = "none" }
local THROTTLE = 1.0 -- seconds between switches
local CONFIRM_TIMEOUT = 3.0 -- seconds to wait for the client to confirm a switch
local GCD_SPELL = 61304 -- the standard global cooldown spell
local GCD_MARGIN = 0.05 -- seconds added to the remaining GCD before the queued switch runs
local GCD_UNKNOWN_WAIT = 0.25 -- poll interval when the remaining GCD is secret or unreadable
local GCD_MAX_WAIT = 2.0 -- never wait longer than this on one GCD reading
local GCD_MAX_RETRIES = 5 -- GCD failures re-queued for one target before giving up quietly

local mod = {}
local db
local mode = "direct"       -- "direct" or "fallback"
local lastSwitch = -1e9
local retryArmed = false
local pending = nil         -- { idx, key } awaiting confirmation
local pendingClear = false  -- the button spell must be cleared once combat ends
local pendingCombat = false -- a refresh was held back because of combat lockdown
local combatBlocked = false -- the client refused SetTracking in combat
local saidCombatBlocked = false
local gcdQueued = nil       -- token of the one queued GCD wait, or nil
local gcdRetries = 0
local button

local function say(msg) print("AutoTrack: " .. msg) end

-- ----------------------------------------------------------------- target --

-- A plain boolean from a unit query, or nil if it is secret.
local function plainBool(v)
	if issecret(v) then return nil end
	return v and true or false
end

local wantedKey

-- The track key to use for the current target, or nil to do nothing.
function wantedKey()
	if plainBool(UnitExists("target")) ~= true then return nil end
	if plainBool(UnitIsPlayer("target")) ~= false then return nil end -- a player, or secret
	if db.scope ~= "any" and plainBool(UnitCanAttack("player", "target")) ~= true then return nil end
	local name, id = UnitCreatureType("target")
	if issecret(name) or issecret(id) then return nil end
	if type(id) == "number" and TYPE_BY_ID[id] then return TYPE_BY_ID[id] end
	if type(name) == "string" and TYPE_BY_NAME[name] then return TYPE_BY_NAME[name] end
	if name == nil and id == nil then return nil end -- no information at all
	-- a creature type with no hunter track (critter, mechanical, ...)
	if db.default ~= "none" and TRACK_SPELL[db.default] then return db.default end
	return nil
end

-- Index and active flag of the learned tracking entry for a key, else nil.
local function findTrack(key)
	local spellID = TRACK_SPELL[key]
	if not spellID or not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return nil end
	local wantName = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(i)
		if type(info) == "table" then
			local sid, nm, act = info.spellID, info.name, info.active
			if not (issecret(sid) or issecret(nm) or issecret(act)) then
				if (sid ~= nil and sid == spellID) or (wantName and nm == wantName) then
					return i, act == true
				end
			end
		end
	end
	return nil
end

-- -------------------------------------------------------------------- GCD --

-- Whether the global cooldown is running, and how long is left (nil when that is unknown).
-- isActive is never secret. startTime and duration may be, and then only the boolean is used.
local function gcdState()
	if not (C_Spell and C_Spell.GetSpellCooldown) then return false, nil end
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if type(info) ~= "table" then return false, nil end
	local act = info.isActive
	if issecret(act) or act ~= true then return false, nil end
	local start, dur = info.startTime, info.duration
	if issecret(start) or issecret(dur) or type(start) ~= "number" or type(dur) ~= "number" then
		return true, nil
	end
	local left = start + dur - GetTime()
	if left < 0 then left = 0 end
	return true, left
end

-- --------------------------------------------------------------- fallback --

local function ensureButton()
	if button then return button end
	button = CreateFrame("Button", "HunterHelperAutoTrackButton", UIParent, "SecureActionButtonTemplate")
	-- The template only acts on the down or the up half of a press, chosen by
	-- the useOnKeyDown attribute. Pin it to up and register only up, so one
	-- key press is one cast whatever the player's key-down setting is.
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	button:SetAttribute("type", "spell")
	return button
end

local function setButtonSpell(key)
	if InCombatLockdown() then pendingCombat = true; return end
	local spellID = TRACK_SPELL[key]
	local name = spellID and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	if name then ensureButton():SetAttribute("spell", name) end
end

local refresh

local function enterFallback()
	if mode == "fallback" then return end
	mode = "fallback"
	pending = nil
	gcdQueued = nil
	say("the game needs a keypress to switch tracking. Bind a key in Options, Keybindings, HunterHelper.")
	if not InCombatLockdown() then ensureButton() end
	refresh()
end

-- ---------------------------------------------------------------- refresh --

local function isActive(idx)
	local info = C_Minimap.GetTrackingInfo(idx)
	if type(info) ~= "table" then return false end
	local act = info.active
	return not issecret(act) and act == true
end

-- The client confirms a switch with MINIMAP_UPDATE_TRACKING, after a server
-- round trip. Only a long silence counts as failure.
local function confirm()
	if pending and isActive(pending.idx) then pending = nil end
end

local function expect(idx, key)
	local mine = { idx = idx, key = key }
	pending = mine
	C_Timer.After(CONFIRM_TIMEOUT, function()
		if pending ~= mine then return end -- confirmed, or superseded
		if not db or not db.enabled then pending = nil; return end -- turned off meanwhile
		if isActive(idx) then pending = nil; return end
		if wantedKey() ~= key then pending = nil; return end -- target moved on
		if mine.gcd or gcdState() then
			-- The GCD ate the switch. That says nothing about the client refusing it, so no
			-- fallback: try again, a few times at most.
			pending = nil
			if gcdRetries < GCD_MAX_RETRIES then gcdRetries = gcdRetries + 1; refresh() end
			return
		end
		enterFallback()
	end)
end

local function armRetry(delay)
	if retryArmed then return end
	retryArmed = true
	C_Timer.After(delay, function() retryArmed = false; refresh() end)
end

-- Hold one switch until the GCD ends. Repeated requests collapse into the one already queued;
-- when it runs, refresh() reads the target again.
local function queueGcd(left)
	if gcdQueued then return end
	local token = {}
	gcdQueued = token
	local wait = left and (left + GCD_MARGIN) or GCD_UNKNOWN_WAIT
	if wait > GCD_MAX_WAIT then wait = GCD_MAX_WAIT end
	C_Timer.After(wait, function()
		if gcdQueued ~= token then return end -- already run by the cooldown event, or cleared
		gcdQueued = nil
		refresh()
	end)
end

function refresh()
	if not db or not db.enabled then return end
	local key = wantedKey()
	if not key then return end
	local idx, active = findTrack(key)
	if not idx then return end -- not learned
	if mode == "fallback" then setButtonSpell(key); return end
	-- A switch still waiting for confirmation for another track is superseded: neither a success
	-- nor a failure, so its timeout must not push us into keybind mode.
	if pending and pending.key ~= key then pending = nil end
	if active then return end
	if combatBlocked and InCombatLockdown() then pendingCombat = true; return end
	local onGcd, left = gcdState()
	if onGcd then queueGcd(left); return end
	local wait = lastSwitch + THROTTLE - GetTime()
	if wait > 0 then armRetry(wait); return end
	lastSwitch = GetTime()
	C_Minimap.SetTracking(idx, true)
	expect(idx, key)
end

-- SPELL_UPDATE_COOLDOWN: a queued switch runs as soon as the GCD is over. While a switch
-- awaits confirmation, a GCD seen now marks it as one the GCD may have swallowed.
local function onCooldown()
	if not db then return end
	if pending and not pending.gcd and gcdState() then pending.gcd = true end
	if gcdQueued and not gcdState() then
		gcdQueued = nil
		refresh()
	end
end

-- ------------------------------------------------------------------ slash --

local function status()
	say(string.format("%s, mode %s, scope %s, default %s",
		db.enabled and "on" or "off", mode, db.scope, db.default == "none" and "none" or LABEL[db.default]))
end

-- Shared by "on|off" and the keybind. Only a Lua flag is flipped, so
-- it is safe in combat. Turning on in combat leaves the refresh for after the
-- fight. Turning off clears the keybind button's spell so its key does nothing,
-- but only out of combat (a secure attribute never changes in combat); a clear
-- held back by combat happens when the fight ends.
local function setEnabled(on)
	db.enabled = on
	if on then
		pendingClear = false
		print("AutoTrack on")
		if InCombatLockdown() then pendingCombat = true else refresh() end
	else
		print("AutoTrack off (pick tracking by hand)")
		gcdQueued = nil
		if button then
			if InCombatLockdown() then pendingClear = true else button:SetAttribute("spell", nil) end
		end
	end
end

-- Global for Bindings.xml. Addon-owned name; does nothing for non hunters.
function HunterHelper_AutoTrack_Toggle()
	if not db then return end
	setEnabled(not db.enabled)
end

function mod.Slash(msg)
	local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
	if cmd == "on" or cmd == "off" then
		setEnabled(cmd == "on")
	elseif cmd == "scope" and (arg == "attackable" or arg == "any") then
		db.scope = arg
		say("scope " .. arg)
	elseif cmd == "default" and (arg == "none" or WORDS[arg]) then
		db.default = arg == "none" and "none" or WORDS[arg]
		say("default " .. (arg == "none" and "none" or LABEL[db.default]))
	elseif cmd == "retry" then
		mode = "direct"
		combatBlocked = false
		say("mode direct")
	elseif cmd == "" or cmd == "status" then
		status()
	else
		say("/hh track on|off|status|scope attackable|any|default <beasts|humanoids|undead|demons|elementals|giants|dragonkin|none>|retry")
	end
end

-- ----------------------------------------------------------------- events --

local function onRegenEnabled()
	if pendingClear and not db.enabled and button then button:SetAttribute("spell", nil) end
	pendingClear = false
	if pendingCombat then pendingCombat = false; refresh() end
end

local function onBlocked(_, a1)
	if issecret(a1) or a1 ~= ns.name then return end
	if InCombatLockdown() and mode == "direct" then
		-- Blocked in combat only: keep automatic mode, switch after combat.
		combatBlocked = true
		pending = nil
		pendingCombat = true
		if not saidCombatBlocked then
			saidCombatBlocked = true
			say("the game blocks tracking changes during combat, so AutoTrack will switch as soon as the fight ends.")
		end
	else
		enterFallback()
	end
end

mod.events = {
	PLAYER_TARGET_CHANGED = function() gcdRetries = 0; refresh() end,
	MINIMAP_UPDATE_TRACKING = function() confirm() end,
	SPELL_UPDATE_COOLDOWN = onCooldown,
	PLAYER_REGEN_ENABLED = onRegenEnabled,
	ADDON_ACTION_BLOCKED = onBlocked,
	ADDON_ACTION_FORBIDDEN = onBlocked,
}

-- Called by Core for hunters only, with this module's saved sub-table.
function mod.Init(sub)
	db = sub
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	mod.alias = { key = "AUTOTRACK", slash = "/autotrack" } -- keeps the old command working
end

-- Binding labels (our own names, not Blizzard's).
_G["BINDING_NAME_CLICK HunterHelperAutoTrackButton:LeftButton"] = "AutoTrack: track my target's type"
BINDING_NAME_HUNTERHELPER_AUTOTRACK_TOGGLE = "AutoTrack: turn on or off"

mod.TYPE_BY_ID = TYPE_BY_ID
mod.TRACK_SPELL = TRACK_SPELL
if ns.RegisterModule then ns.RegisterModule("autotrack", mod) end
