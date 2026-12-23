-----------------------------------------------------------------------------------------------
-- NexPlates: alle Einstellungen an einer Stelle.
-- Jede Zeile beschreibt eine Einstellung: Schlüssel, Art, Standardwert und Grenzen. Das
-- Optionsfenster, die Standardwerte und die Prüfung gespeicherter Profile entstehen daraus.
-- Eine neue Einstellung braucht deshalb nur eine Zeile hier und ihren Text in Locale.lua.
--
--   check   an/aus
--   slider  Zahl mit min, max, step
--   choice  eine von mehreren Möglichkeiten (values), Texte "v_<Wert>" in Locale.lua
--   font    Schrift des Clients
--   color   Farbe als AARRGGBB
-----------------------------------------------------------------------------------------------

NexPlatesConfig = {}
local Config = NexPlatesConfig

local ktModes = { "full", "name", "off" }

Config.tTabs = {
	{ key = "General", rows = {
		{ key = "nScale", kind = "slider", default = 100, min = 60, max = 160, step = 5 },
		{ key = "nTargetScale", kind = "slider", default = 115, min = 80, max = 160, step = 5 },
		{ key = "nRange", kind = "slider", default = 70, min = 20, max = 120, step = 5 },
		{ key = "nOffsetY", kind = "slider", default = 0, min = -60, max = 60, step = 2 },
		{ key = "strOccluded", kind = "choice", default = "show", values = { "show", "fade", "hide" } },
		{ key = "nOtherAlpha", kind = "slider", default = 100, min = 30, max = 100, step = 5 },
		{ key = "bTargetMark", kind = "check", default = true },
		{ key = "bRaidMarker", kind = "check", default = true },
		{ key = "bQuestIcons", kind = "check", default = true },
		{ key = "bClickable", kind = "check", default = false },
	} },
	{ key = "Bar", rows = {
		{ key = "strBarWhen", kind = "choice", default = "always", values = { "always", "damaged", "target" } },
		{ key = "nWidth", kind = "slider", default = 140, min = 80, max = 260, step = 5 },
		{ key = "nHeight", kind = "slider", default = 14, min = 6, max = 24, step = 1 },
		{ key = "strHealthText", kind = "choice", default = "percent", values = { "percent", "value", "both", "none" } },
		{ key = "bShield", kind = "check", default = true },
		{ key = "bGhost", kind = "check", default = true },
		{ key = "strNamePos", kind = "choice", default = "above", values = { "above", "inside", "off" } },
		{ key = "bLevel", kind = "check", default = true },
		{ key = "bGuild", kind = "check", default = false },
		{ key = "strNameFont", kind = "font", default = "Nameplates" },
		{ key = "strNumberFont", kind = "font", default = "CRB_Pixel_O" },
	} },
	{ key = "Cast", rows = {
		{ key = "bCast", kind = "check", default = true },
		{ key = "nCastHeight", kind = "slider", default = 13, min = 6, max = 24, step = 1 },
		{ key = "bCastName", kind = "check", default = true },
		{ key = "bCastTime", kind = "check", default = true },
		{ key = "strArmor", kind = "choice", default = "always", values = { "always", "cast", "off" } },
		{ key = "nArmorHeight", kind = "slider", default = 5, min = 3, max = 10, step = 1 },
	} },
	{ key = "Auras", rows = {
		{ key = "bDebuffs", kind = "check", default = true },
		{ key = "strAuraFilter", kind = "choice", default = "all", values = { "all", "mine" } },
		{ key = "bBuffs", kind = "check", default = false },
		{ key = "nAuraSize", kind = "slider", default = 22, min = 14, max = 40, step = 1 },
		{ key = "nAuraPerRow", kind = "slider", default = 7, min = 3, max = 12, step = 1 },
		{ key = "nAuraMax", kind = "slider", default = 21, min = 1, max = 36, step = 1 },
		{ key = "bAuraTime", kind = "check", default = true },
	} },
	{ key = "Threat", rows = {
		{ key = "strThreat", kind = "choice", default = "bar", values = { "bar", "edge", "off" } },
		{ key = "strRole", kind = "choice", default = "auto", values = { "auto", "damage", "tank" } },
		{ key = "bThreatPct", kind = "check", default = true },
		{ key = "nThreatWarn", kind = "slider", default = 85, min = 50, max = 99, step = 1 },
		{ key = "bThreatSolo", kind = "check", default = false },
	} },
	{ key = "Visible", rows = {
		{ key = "strHostile", kind = "choice", default = "full", values = ktModes },
		{ key = "strNeutral", kind = "choice", default = "full", values = ktModes },
		{ key = "strGroup", kind = "choice", default = "full", values = ktModes },
		{ key = "strPlayer", kind = "choice", default = "name", values = ktModes },
		{ key = "strNpc", kind = "choice", default = "name", values = ktModes },
		{ key = "strPet", kind = "choice", default = "name", values = ktModes },
		{ key = "strOwn", kind = "choice", default = "off", values = ktModes },
	} },
	{ key = "Colors", rows = {
		{ key = "bClassColors", kind = "check", default = true },
		{ key = "cHostile", kind = "color", default = "FFC8434B" },
		{ key = "cNeutral", kind = "color", default = "FFD9B44A" },
		{ key = "cFriendly", kind = "color", default = "FF5DB862" },
		{ key = "cTagged", kind = "color", default = "FF7C858E" },
		{ key = "cShield", kind = "color", default = "FF5FD9F2" },
		{ key = "cAbsorb", kind = "color", default = "FFFFE08A" },
		{ key = "cSafe", kind = "color", default = "FF3FA7D6" },
		{ key = "cWarn", kind = "color", default = "FFFFC02E" },
		{ key = "cDanger", kind = "color", default = "FFFF6A00" },
		{ key = "cCast", kind = "color", default = "FFFF9A3C" },
		{ key = "cCastBreak", kind = "color", default = "FFFF4F5E" },
		{ key = "cCastEvade", kind = "color", default = "FF3F8CFF" },
		{ key = "cLocked", kind = "color", default = "FF8A949E" },
		{ key = "cArmor", kind = "color", default = "FFE9F4FA" },
		{ key = "cVulnerable", kind = "color", default = "FFC65BFF" },
		{ key = "cTarget", kind = "color", default = "FF65E6EF" },
		{ key = "cBack", kind = "color", default = "D010161C" },
	} },
	{ key = "Profiles", rows = {} },   -- eigene Zeilen, siehe Options.lua
}

Config.tByKey = {}
for _, tab in ipairs(Config.tTabs) do
	for _, row in ipairs(tab.rows) do Config.tByKey[row.key] = row end
end

-- Vorlagen: setzen nur die genannten Werte, alles andere geht auf Standard. Farben bleiben.
Config.tPresetOrder = { "clean", "compact", "tank", "healer", "loud" }
Config.tPresets = {
	clean = {},
	compact = { nWidth = 105, nHeight = 9, strHealthText = "none", nCastHeight = 9, nArmorHeight = 3, nAuraSize = 17, nTargetScale = 130, bLevel = false },
	tank = { nWidth = 155, nHeight = 16, strRole = "tank", nThreatWarn = 75, strHealthText = "both" },
	healer = { strPlayer = "full", nHeight = 16, strGroup = "full", strHostile = "full", strNeutral = "name", bBuffs = true, nAuraPerRow = 8 },
	loud = { nScale = 120, nTargetScale = 130, nWidth = 170, nHeight = 20, strNamePos = "inside", nCastHeight = 18, nArmorHeight = 8, nAuraSize = 28, strNumberFont = "CRB_InterfaceSmall_BO" },
}

local function ValidColor(v)
	return type(v) == "string" and #v == 8 and v:match("^%x+$") ~= nil
end

-- Liefert den Wert, wenn er zur Einstellung passt, sonst den Standard.
function Config.Clean(row, v)
	if row.kind == "check" then
		if type(v) == "boolean" then return v end
	elseif row.kind == "slider" then
		if type(v) == "number" and v == v then return math.max(row.min, math.min(row.max, v)) end
	elseif row.kind == "choice" then
		for _, str in ipairs(row.values) do if str == v then return v end end
	elseif row.kind == "font" then
		if type(v) == "string" and v ~= "" then return v end
	elseif row.kind == "color" then
		if ValidColor(v) then return v end
	end
	return row.default
end

-- Vollständiges Profil aus einem (vielleicht alten oder beschädigten) gespeicherten Profil.
function Config.Complete(tSaved)
	local cfg = {}
	if type(tSaved) ~= "table" then tSaved = {} end
	for key, row in pairs(Config.tByKey) do cfg[key] = Config.Clean(row, tSaved[key]) end
	return cfg
end

function Config.ApplyPreset(cfg, strPreset)
	local t = Config.tPresets[strPreset]
	if not t then return false end
	for key, row in pairs(Config.tByKey) do
		if row.kind ~= "color" then
			if t[key] ~= nil then cfg[key] = t[key] else cfg[key] = row.default end
		end
	end
	return true
end
