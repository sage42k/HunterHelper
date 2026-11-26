-- HunterHelper core: class gate, saved variables, migration, event dispatch, slash commands.
--
-- Hunter features live in modules (modules/*.lua). A module registers itself at load time with
-- ns.RegisterModule(name, mod). For a hunter, Core opens HunterHelperDB, hands each module its own
-- sub-table (db[name]) through mod.Init(subdb), registers the events the module lists in mod.events
-- and routes "/hh <name> ..." to mod.Slash(rest). Every other class: Core does nothing at all, it
-- registers no events, no slash command and writes no saved data.
--
-- Rules this file keeps:
--  * No Blizzard-owned global is written. The slash commands only add our own keys to SlashCmdList.
--  * Nothing is hooked and no secure attribute is touched here.
--
-- Forever (Midnight 12.x engine, Interface 16001) API notes, checked against the forever branch of
-- Gethe/wow-ui-source (Blizzard_APIDocumentationGenerated):
--   * C_AddOns.IsAddOnLoaded(name), AddOnsDocumentation.lua.
local ADDON, ns = ...
ns = ns or {}

local issecret = issecretvalue or function() return false end

ns.name = ADDON
ns.VERSION = "0.1.0"
ns.modules = {}
ns.moduleOrder = {}

-- Module "name" keeps its settings in HunterHelperDB[name]; "/hh <slash>" reaches it.
function ns.RegisterModule(name, mod)
	mod.name = name
	ns.modules[name] = mod
	ns.moduleOrder[#ns.moduleOrder + 1] = name
end

local function say(msg) print("HunterHelper: " .. msg) end
ns.say = say

-- Copy the three AutoTrack settings from the standalone addon's saved variables.
-- AutoTrackDB is that addon's own file: the client only loads it while AutoTrack is enabled, so this
-- works only when both addons are installed and enabled at once (OptionalDeps loads AutoTrack first).
-- Nothing is recorded unless something was really copied, so a first load without AutoTrackDB just
-- uses defaults and a later load with it can still migrate, as long as the settings are still the
-- untouched defaults (a player's own HunterHelper choices are never overwritten).
local MIGRATE_DEFAULTS = { enabled = true, scope = "attackable", default = "none" }
local function migrate(db)
	if db.migratedFromAutoTrack then return end
	local old = _G.AutoTrackDB
	if type(old) ~= "table" or next(old) == nil then return end
	local sub = db.autotrack
	if type(sub) == "table" then
		for k, v in pairs(MIGRATE_DEFAULTS) do
			if sub[k] ~= nil and sub[k] ~= v then return end
		end
	else
		sub = {}
	end
	local copied = false
	for k in pairs(MIGRATE_DEFAULTS) do
		if old[k] ~= nil then sub[k] = old[k]; copied = true end
	end
	if copied then
		db.autotrack = sub
		db.migratedFromAutoTrack = true
	end
end

local function help()
	say("/hh track on|off|status|scope attackable|any|default <type|none>|retry   (/autotrack works too)")
end

local function slash(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	local mod = ns.modules[cmd] or (cmd == "track" and ns.modules.autotrack) or nil
	if mod then
		if mod.active then
			mod.Slash(rest)
		else
			say("the separate AutoTrack addon is handling tracking. Disable it in the AddOns list and reload to use HunterHelper's AutoTrack.")
		end
	elseif cmd == "" or cmd == "status" then
		say("version " .. ns.VERSION)
		for _, name in ipairs(ns.moduleOrder) do
			local m = ns.modules[name]
			if m.active and m.Slash then m.Slash("status") else say(name .. " is off, the separate AutoTrack addon is handling tracking") end
		end
	else
		help()
	end
end

local frame = CreateFrame("Frame")
ns.frame = frame
local handlers = {} -- event -> list of module handlers

local function onEvent(self, event, ...)
	if event == "ADDON_LOADED" then
		if (...) ~= ADDON then return end
		self:UnregisterEvent("ADDON_LOADED")
		local _, class = UnitClass("player")
		if issecret(class) or class ~= "HUNTER" then return end -- silent for everyone else
		if type(HunterHelperDB) ~= "table" then HunterHelperDB = {} end
		local db = HunterHelperDB
		migrate(db)
		db.version = ns.VERSION
		self:RegisterEvent("PLAYER_LOGIN")
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		local db = HunterHelperDB
		if type(db) ~= "table" then return end
		migrate(db) -- again, in case AutoTrack's variables were not there at our own load
		-- All addons are loaded now, so this answer does not depend on load order. The standalone
		-- AutoTrack would switch tracking too: leave it the job and say so once.
		local standalone = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("AutoTrack")
		if standalone then
			say("the separate AutoTrack addon is still enabled. Disable it, then reload, so HunterHelper can take over tracking.")
		end
		SLASH_HUNTERHELPER1 = "/hunterhelper"
		SLASH_HUNTERHELPER2 = "/hh"
		SlashCmdList["HUNTERHELPER"] = slash
		for _, name in ipairs(ns.moduleOrder) do
			local mod = ns.modules[name]
			if not (standalone and name == "autotrack") then
				if type(db[name]) ~= "table" then db[name] = {} end
				mod.active = true
				mod.Init(db[name], ns)
				for event2, fn in pairs(mod.events or {}) do
					if not handlers[event2] then handlers[event2] = {}; self:RegisterEvent(event2) end
					handlers[event2][#handlers[event2] + 1] = fn
				end
				if mod.alias then
					_G["SLASH_" .. mod.alias.key .. "1"] = mod.alias.slash
					SlashCmdList[mod.alias.key] = mod.Slash
				end
			end
		end
	else
		local list = handlers[event]
		if list then for i = 1, #list do list[i](event, ...) end end
	end
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", onEvent)

BINDING_HEADER_HUNTERHELPER = "HunterHelper"

HunterHelper = ns -- the one global besides the saved variable and the binding functions
