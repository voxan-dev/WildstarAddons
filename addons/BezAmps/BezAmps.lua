-----------------------------------------------------------------------------------------------
-- BezAmps: AMP-Finder neben dem AMP-Fenster.
--
-- Was es macht:
--   * Sobald im Fenster "Fähigkeiten" der Reiter "AMPs" aufgeht, dockt rechts daneben ein
--     eigenes Fenster an (verschiebbar, dann frei; "Andocken" holt es zurück).
--   * Suche in Name UND Tooltip-Text der AMPs. Mehrere Wörter: alle müssen passen.
--     "-wort" schließt aus. Kategorie- und Stufen-Namen zählen mit ("assault", "t2", "stufe 2").
--   * Filter-Chips: sechs Kategorien (Farben wie im Rad) und Zustand
--     (aktiv, wählbar, gesperrt, Merkliste).
--   * Trefferliste mit hervorgehobenem Suchwort und Tooltip-Ausschnitt um den Treffer.
--   * Klick auf einen Treffer: das Rad scrollt hin, eine pulsierende Zielmarkierung liegt um
--     den AMP. Nicht passende AMPs im Rad werden abgedunkelt (abschaltbar).
--   * "Wählen" an wählbaren AMPs ruft genau den Klick-Handler des Carbine-Fensters auf. Alle
--     Regeln, Meldungen und das spätere Speichern über "Speichern" im Fähigkeiten-Fenster
--     bleiben beim Original.
--   * Merkliste je Charakter (Knopf "+" an jeder Zeile).
--
-- Woher die Daten kommen:
--   * AbilityBook.GetEldanAugmentationData(AbilityBook.GetCurrentSpec()) - dieselbe Quelle wie
--     das Carbine-Addon "AbilityAMPs" (strTitle, strDescription, nCategoryId, nCategoryTier,
--     nPowerCost, eEldanAvailability, nEldanAugmentationIdRequired, bIsCached).
--   * Die Fenster des Rads holt BezAmps über Apollo.GetAddon("AbilityAMPs").tWndRefs.wndMain
--     (Kinder von "ScrollContainer:Amps" tragen die AMP-Tabelle als Data). BezAmps ersetzt das
--     Carbine-Addon nicht; es hängt sich nur hinter dessen RedrawAll, um nach jedem Neuaufbau
--     Abdunkeln und Markierung neu zu setzen.
--   * Ist "AbilityAMPs" nicht da (z. B. durch ein anderes Addon ersetzt), läuft BezAmps als
--     reine Such-Liste ohne Rad-Markierung und ohne "Wählen".
-----------------------------------------------------------------------------------------------

require "Window"
require "AbilityBook"
require "GameLib"

local BezAmps = {}

local kstrVersion = "1.0.0"
local knSaveVersion = 1
local knRowHeight = 66
local knRowHeightCompact = 46
local knPanelWidth = 380
local knTick = 0.05             -- Sekunden: Andocken nachführen, Zielmarkierung animieren
local knDockGap = 6
local knDimOpacity = 0.18
local knSnippetBytes = 56      -- Länge des Tooltip-Ausschnitts in einer Zeile

-- Kategorie-Ids wie im Carbine-Addon AbilityAMPs (dort "TODO: Replace with enums").
local knUtility, knSupport, knAssault, knHybrid, knPvPOff, knPvPDef = 1, 2, 3, 4, 5, 6
local karCatOrder = { knAssault, knSupport, knUtility, knHybrid, knPvPOff, knPvPDef }

-- Farben bewusst kräftig; Reihenfolge der Kategorien wie im Rad.
local ktCat = {
	[knAssault] = { color = "ff4a5a", key = "AMP_Assault",    en = "Assault",     de = "Angriff",      short = { en = "ASLT", de = "ANGR" } },
	[knSupport] = { color = "3dff8a", key = "AMP_Support",    en = "Support",     de = "Unterstützung", short = { en = "SUPP", de = "UNT" } },
	[knUtility] = { color = "ffd23f", key = "AMP_Utility",    en = "Utility",     de = "Nutzen",       short = { en = "UTIL", de = "NUTZ" } },
	[knHybrid]  = { color = "c86bff", key = "AMP_Hybrid",     en = "Hybrid",      de = "Hybrid",       short = { en = "HYB", de = "HYB" } },
	[knPvPOff]  = { color = "ff8f2e", key = "AMP_PvPOffense", en = "PvP Offense", de = "PvP-Angriff",  short = { en = "PVP-O", de = "PVP-A" } },
	[knPvPDef]  = { color = "3fd6ff", key = "AMP_PvPDefense", en = "PvP Defense", de = "PvP-Abwehr",   short = { en = "PVP-D", de = "PVP-V" } },
}

-- Zustände einer Zeile (eigene Einteilung, angelehnt an AbilityAMPs:RedrawSelections)
local ksActive, ksPending, ksPickable, ksNeedsPrereq, ksLocked, ksInaccessible = "active", "pending", "pickable", "prereq", "locked", "inaccessible"
local ktStateColor = {
	[ksActive] = "ffe0344a", [ksPending] = "ffff7a1a", [ksPickable] = "ff0c8fb8",
	[ksNeedsPrereq] = "ff3b5f86", [ksLocked] = "ff5a2430", [ksInaccessible] = "ff2a3140",
}

local ktStateFilters = { "all", "active", "pickable", "locked", "fav" }
local ktSorts = { "cat", "name", "cost", "tier", "state" }

-- Kopf-Verlauf (links nach rechts), 12 Bänder
local karHeaderBands = { "ff4a1d8f", "ff4f23a0", "ff5129b0", "ff4f33bf", "ff4840c9", "ff3b4fd0",
	"ff2c60d4", "ff1d72d6", "ff1384d6", "ff0c96d3", "ff08a8cf", "ff06b8c9" }

local ktStrings = {
	en = {
		points = "%d of %d AMP points free", pointsAll = "All %d AMP points spent",
		pointsTip = "Free points are not saved until you press Save in the Abilities window.",
		prompt = "Name or tooltip text …",
		promptTip = "Searches names AND tooltip text.\nSeveral words: all must match.\n-word excludes.\nCategory and tier count too (assault, t2).\nEsc clears.",
		hits = "%d / %d", none = "No AMP matches.\nFewer words or other filters?",
		noData = "No AMP data yet.\nAMPs unlock at level 6.",
		states = { all = "All", active = "Active", pickable = "Pickable", locked = "Locked", fav = "Starred" },
		stateTips = { all = "Show every AMP", active = "Selected AMPs (also unsaved picks)", pickable = "Can be picked right now",
			locked = "Tier locked, prerequisite missing or unavailable", fav = "Your starred AMPs" },
		catTip = "Click: only this category (click again: all).\nRight-click: add or remove from the filter.",
		badge = { [ksActive] = "ACTIVE", [ksPending] = "PICKED", [ksPickable] = "FREE", [ksNeedsPrereq] = "NEEDS PREV", [ksLocked] = "LOCKED", [ksInaccessible] = "N/A" },
		badgeTip = { [ksPending] = "Picked but not saved yet. Press Save in the Abilities window." },
		meta = "%s · Tier %d · %d pt", metaPts = "%s · Tier %d · %d pts",
		pick = "PICK", pickTip = "Selects this AMP (same as clicking it in the wheel)",
		fav = "Star (saved per character)", unfav = "Remove star",
		sort = "Sort: %s", sortTip = "Click: next, right-click: previous",
		sorts = { cat = "category", name = "name", cost = "cost", tier = "tier", state = "state" },
		dim = "Dim wheel: %s", dimTip = "Fade AMPs in the wheel that do not match",
		on = "on", off = "off",
		dock = "Dock", docked = "Docked", dockTip = "Snap to the right edge of the Abilities window.\nDrag the window to place it freely.",
		close = "Close (/amp)",
		requires = "Needs: %s",
		help = "BezAmps %s: /amp (open AMP finder), /amp <words> (search), /amp dock, /amp auto, /amp reset",
		autoOn = "BezAmps opens with the AMP tab again.", autoOff = "BezAmps no longer opens by itself. /amp opens it.",
		noAbilities = "BezAmps: the Abilities window is not available.",
	},
	de = {
		points = "%d von %d AMP-Punkten frei", pointsAll = "Alle %d AMP-Punkte verteilt",
		pointsTip = "Freie Punkte werden erst gespeichert, wenn du im Fähigkeiten-Fenster auf Speichern drückst.",
		prompt = "Name oder Tooltip-Text …",
		promptTip = "Sucht in Namen UND Tooltip-Text.\nMehrere Wörter: alle müssen passen.\n-wort schließt aus.\nKategorie und Stufe zählen mit (angriff, t2).\nEsc leert.",
		hits = "%d / %d", none = "Kein AMP passt.\nWeniger Wörter oder andere Filter?",
		noData = "Noch keine AMP-Daten.\nAMPs gibt es ab Stufe 6.",
		states = { all = "Alle", active = "Aktiv", pickable = "Wählbar", locked = "Gesperrt", fav = "Merkliste" },
		stateTips = { all = "Alle AMPs zeigen", active = "Gewählte AMPs (auch noch nicht gespeicherte)", pickable = "Jetzt wählbar",
			locked = "Stufe gesperrt, Voraussetzung fehlt oder nicht verfügbar", fav = "Deine gemerkten AMPs" },
		catTip = "Klick: nur diese Kategorie (nochmal: alle).\nRechtsklick: zum Filter hinzufügen oder entfernen.",
		badge = { [ksActive] = "AKTIV", [ksPending] = "GEWÄHLT", [ksPickable] = "FREI", [ksNeedsPrereq] = "VORAUSS.", [ksLocked] = "GESPERRT", [ksInaccessible] = "N. V." },
		badgeTip = { [ksPending] = "Gewählt, aber noch nicht gespeichert. Im Fähigkeiten-Fenster auf Speichern drücken." },
		meta = "%s · Stufe %d · %d Punkt", metaPts = "%s · Stufe %d · %d Punkte",
		pick = "WÄHLEN", pickTip = "Wählt diesen AMP (wie ein Klick im Rad)",
		fav = "Merken (je Charakter gespeichert)", unfav = "Nicht mehr merken",
		sort = "Sortierung: %s", sortTip = "Klick: nächste, Rechtsklick: vorherige",
		sorts = { cat = "Kategorie", name = "Name", cost = "Kosten", tier = "Stufe", state = "Zustand" },
		dim = "Rad abdunkeln: %s", dimTip = "AMPs im Rad, die nicht passen, ausblenden",
		on = "an", off = "aus",
		dock = "Andocken", docked = "Angedockt", dockTip = "Rechts an das Fähigkeiten-Fenster heften.\nFenster ziehen, um es frei zu platzieren.",
		close = "Schließen (/amp)",
		requires = "Braucht: %s",
		help = "BezAmps %s: /amp (AMP-Finder öffnen), /amp <wörter> (suchen), /amp andocken, /amp auto, /amp reset",
		autoOn = "BezAmps geht wieder mit dem Reiter AMPs auf.", autoOff = "BezAmps geht nicht mehr von selbst auf. /amp öffnet es.",
		noAbilities = "BezAmps: Das Fähigkeiten-Fenster ist nicht verfügbar.",
	},
}

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 or nId == 3 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
end

-----------------------------------------------------------------------------------------------
-- Text-Hilfen
-----------------------------------------------------------------------------------------------

-- Kleinschreibung, die die Byte-Länge behält (ASCII + deutsche/französische Großbuchstaben in
-- UTF-8). Dadurch passen Fundstellen im normalisierten Text 1:1 auf den Originaltext.
local ktUpperUtf8 = {
	["\195\132"] = "\195\164", ["\195\150"] = "\195\182", ["\195\156"] = "\195\188", -- Ä Ö Ü
	["\195\137"] = "\195\169", ["\195\136"] = "\195\168", ["\195\138"] = "\195\170", -- É È Ê
	["\195\128"] = "\195\160", ["\195\130"] = "\195\162", ["\195\142"] = "\195\174", -- À Â Î
	["\195\148"] = "\195\180", ["\195\155"] = "\195\187", ["\195\135"] = "\195\167", -- Ô Û Ç
}
local function Lower(str)
	return (string.lower(str):gsub("\195[\128-\159]", function(c) return ktUpperUtf8[c] or c end))
end

-- Tooltip-Text ohne Markup und mehrfache Leerzeichen
local function PlainText(str)
	if type(str) ~= "string" then return "" end
	str = str:gsub("<[^>]->", ""):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", "\""):gsub("&amp;", "&")
	str = str:gsub("[\r\n\t]+", " "):gsub("  +", " ")
	return (str:gsub("^ +", ""):gsub(" +$", ""))
end

local function EscapeAML(str)
	return (str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- Suchtext in Wörter zerlegen; "-wort" schließt aus
local function ParseQuery(str)
	local tTerms = { include = {}, exclude = {} }
	for strWord in Lower(str or ""):gmatch("%S+") do
		if strWord:sub(1, 1) == "-" and #strWord > 1 then
			table.insert(tTerms.exclude, strWord:sub(2))
		else
			table.insert(tTerms.include, strWord)
		end
	end
	return tTerms
end

-- Fundstellen (Byte-Bereiche) aller Suchwörter in einem Text, zusammengelegt
local function FindRanges(strLower, arWords)
	local arRanges = {}
	for _, strWord in ipairs(arWords) do
		local nStart = 1
		while true do
			local a, b = string.find(strLower, strWord, nStart, true)
			if not a then break end
			table.insert(arRanges, { a, b })
			nStart = b + 1
		end
	end
	table.sort(arRanges, function(x, y) return x[1] < y[1] end)
	local arMerged = {}
	for _, r in ipairs(arRanges) do
		local tLast = arMerged[#arMerged]
		if tLast and r[1] <= tLast[2] + 1 then
			if r[2] > tLast[2] then tLast[2] = r[2] end
		else
			table.insert(arMerged, { r[1], r[2] })
		end
	end
	return arMerged
end

-- Text mit hervorgehobenen Fundstellen als AML-Stück (ohne <P>)
local function HighlightAML(str, arRanges, strHitColor, nOffset)
	nOffset = nOffset or 0
	local arOut, nPos = {}, 1
	for _, r in ipairs(arRanges) do
		local a, b = r[1] - nOffset, r[2] - nOffset
		if b >= 1 and a <= #str then
			if a < 1 then a = 1 end
			if b > #str then b = #str end
			if a > nPos then table.insert(arOut, EscapeAML(str:sub(nPos, a - 1))) end
			if b >= nPos then
				table.insert(arOut, string.format('<T TextColor="%s">%s</T>', strHitColor, EscapeAML(str:sub(math.max(a, nPos), b))))
				nPos = b + 1
			end
		end
	end
	if nPos <= #str then table.insert(arOut, EscapeAML(str:sub(nPos))) end
	return table.concat(arOut)
end

-- Byte-Position auf UTF-8-Zeichenanfang schieben (nicht mitten in ein Ä schneiden)
local function CharStart(str, n)
	while n > 1 and n <= #str do
		local b = str:byte(n)
		if b < 128 or b >= 192 then break end
		n = n - 1
	end
	return n
end

-----------------------------------------------------------------------------------------------
-- Addon
-----------------------------------------------------------------------------------------------

function BezAmps:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tFav = {}
	o.tCatFilter = {}       -- leer = alle
	o.strState = "all"
	o.strSort = "cat"
	o.bDim = true
	o.bDocked = true
	o.bAutoOpen = true      -- mit dem Reiter AMPs automatisch aufgehen
	o.strQuery = ""
	o.arAmps = {}
	o.tRows = {}
	o.nSelectedId = nil
	o.fPulse = 0
	return o
end

function BezAmps:Init()
	Apollo.RegisterAddon(self)
end

function BezAmps:OnLoad()
	self.L = ktStrings[DetectLanguage()]
	self.strLang = DetectLanguage()
	self.xmlDoc = XmlDoc.CreateFromFile("BezAmps.xml")
	self.xmlDoc:RegisterCallback("OnDocumentReady", self)
end

function BezAmps:OnDocumentReady()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end

	Apollo.RegisterEventHandler("GenericEvent_OpenEldanAugmentation", "OnAmpPageOpen", self)
	Apollo.RegisterEventHandler("GenericEvent_CloseEldanAugmentation", "OnAmpPageClose", self)
	Apollo.RegisterEventHandler("CharacterEldanAugmentationsUpdated", "OnAmpDataChanged", self)
	Apollo.RegisterEventHandler("CharacterUnlockedInlaidEldanAugmentation", "OnAmpDataChanged", self)
	Apollo.RegisterEventHandler("LevelUpUnlock_AMPPoint", "OnAmpDataChanged", self)
	Apollo.RegisterEventHandler("PlayerLevelChange", "OnAmpDataChanged", self)
	Apollo.RegisterEventHandler("SpecChanged", "OnAmpDataChanged", self)
	Apollo.RegisterSlashCommand("amp", "OnSlash", self)
	Apollo.RegisterSlashCommand("amps", "OnSlash", self)
	Apollo.RegisterSlashCommand("bezamps", "OnSlash", self)

	self.timerTick = ApolloTimer.Create(knTick, true, "OnTick", self)
	self.timerTick:Stop()
	-- GenericEvent_OpenEldanAugmentation erreicht Carbine und BezAmps in unbekannter Reihenfolge;
	-- kurz warten, bis das Rad gebaut ist.
	self.timerAttach = ApolloTimer.Create(0.1, false, "OnAttachTimer", self)
	self.timerAttach:Stop()

	self:HookCarbine()
end

-----------------------------------------------------------------------------------------------
-- Speichern
-----------------------------------------------------------------------------------------------

function BezAmps:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		local tFav = {}
		for nId in pairs(self.tFav) do table.insert(tFav, nId) end
		return { nVersion = knSaveVersion, arFav = tFav }
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		local arCats = {}
		for nCat in pairs(self.tCatFilter) do table.insert(arCats, nCat) end
		return { nVersion = knSaveVersion, bDim = self.bDim, bDocked = self.bDocked, bAutoOpen = self.bAutoOpen, strSort = self.strSort,
			strState = self.strState, arCats = arCats, tPos = self.tPos }
	end
end

function BezAmps:OnRestore(eLevel, tData)
	if type(tData) ~= "table" then return end
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		self.tFav = {}
		for _, nId in ipairs(tData.arFav or {}) do self.tFav[nId] = true end
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		if tData.bDim ~= nil then self.bDim = tData.bDim and true or false end
		if tData.bDocked ~= nil then self.bDocked = tData.bDocked and true or false end
		if tData.bAutoOpen ~= nil then self.bAutoOpen = tData.bAutoOpen and true or false end
		for _, s in ipairs(ktSorts) do if s == tData.strSort then self.strSort = s end end
		for _, s in ipairs(ktStateFilters) do if s == tData.strState then self.strState = s end end
		self.tCatFilter = {}
		for _, nCat in ipairs(tData.arCats or {}) do if ktCat[nCat] then self.tCatFilter[nCat] = true end end
		if type(tData.tPos) == "table" and #tData.tPos == 4 then self.tPos = tData.tPos end
	end
end

-----------------------------------------------------------------------------------------------
-- Carbine-Fenster finden und einhaken
-----------------------------------------------------------------------------------------------

function BezAmps:GetCarbineAmps()
	local addon = Apollo.GetAddon("AbilityAMPs")
	if not addon or type(addon.tWndRefs) ~= "table" then return nil end
	local wndMain = addon.tWndRefs.wndMain
	if not wndMain or not wndMain:IsValid() then return nil end
	return addon, wndMain
end

function BezAmps:GetAbilitiesWindow()
	local addon = Apollo.GetAddon("Abilities")
	if not addon or type(addon.tWndRefs) ~= "table" then return nil end
	local wnd = addon.tWndRefs.wndMain
	if not wnd or not wnd:IsValid() then return nil end
	return wnd, addon
end

-- Nach jedem Neuaufbau des Rads (Kauf, Reset, Zoom) Markierung und Abdunkeln neu setzen.
function BezAmps:HookCarbine()
	local addon = Apollo.GetAddon("AbilityAMPs")
	if not addon or self.bHooked or type(addon.RedrawAll) ~= "function" then return end
	local fnOrig = addon.RedrawAll
	local me = self
	addon.RedrawAll = function(this, ...)
		local r = fnOrig(this, ...)
		local ok, strErr = pcall(me.OnCarbineRedrawn, me)
		if not ok then Print("BezAmps: " .. tostring(strErr)) end
		return r
	end
	self.bHooked = true
end

function BezAmps:OnCarbineRedrawn()
	-- Normalerweise baut Carbine dabei das ganze Fenster neu, die alte Markierung ist dann weg.
	if self.wndLock and self.wndLock:IsValid() then self.wndLock:Destroy() end
	self.wndLock = nil
	if self.wndMain and self.wndMain:IsShown() then
		self:RefreshData()
	end
end

-- Map AMP-Id -> Fenster im Rad
function BezAmps:GetWheelForms()
	local _, wndMain = self:GetCarbineAmps()
	if not wndMain then return nil end
	local wndAmps = wndMain:FindChild("ScrollContainer:Amps")
	if not wndAmps then return nil end
	local tForms = {}
	for _, wnd in ipairs(wndAmps:GetChildren() or {}) do
		local tAmp = wnd:GetData()
		if type(tAmp) == "table" and tAmp.nId then tForms[tAmp.nId] = wnd end
	end
	return tForms, wndMain
end

-----------------------------------------------------------------------------------------------
-- Ereignisse
-----------------------------------------------------------------------------------------------

function BezAmps:OnAmpPageOpen()
	self:HookCarbine()
	self.timerAttach:Stop()
	self.timerAttach:Start()
end

function BezAmps:OnAttachTimer()
	if self.bAutoOpen then self:Open() end
end

function BezAmps:OnAmpPageClose()
	self:Close()
end

function BezAmps:OnAmpDataChanged()
	if self.wndMain and self.wndMain:IsShown() then
		self:RefreshData()
	end
end

function BezAmps:OnSlash(strCmd, strArg)
	strArg = strArg or ""
	local strLow = Lower(strArg):gsub("^ +", ""):gsub(" +$", "")
	if strLow == "help" or strLow == "hilfe" or strLow == "?" then
		Print(string.format(self.L.help, kstrVersion))
		return
	elseif strLow == "dock" or strLow == "andocken" then
		self.bDocked = true
		self:Open()
		return
	elseif strLow == "auto" then
		self.bAutoOpen = not self.bAutoOpen
		Print(self.bAutoOpen and self.L.autoOn or self.L.autoOff)
		return
	elseif strLow == "reset" then
		self.bDocked, self.tPos = true, nil
		self.tCatFilter, self.strState = {}, "all"
		self:Open()
		return
	end

	-- /amp ohne Wort: umschalten. Mit Wörtern: öffnen und suchen.
	if strLow == "" and self.wndMain and self.wndMain:IsShown() then
		self:Close()
		return
	end
	if strLow ~= "" then self.strQuery = strArg end
	if not self:GetCarbineAmps() then
		self:OpenAmpTab()
	end
	self:Open()
	if self.wndSearch then
		self.wndSearch:SetText(self.strQuery)
		self:ApplyFilter()
	end
end

-- Fähigkeiten-Fenster mit Reiter AMPs öffnen (derselbe Weg wie Carbine beim AMP-Freischalten)
function BezAmps:OpenAmpTab()
	local addon = Apollo.GetAddon("Abilities")
	if not addon then Print(self.L.noAbilities); return end
	if type(addon.OnLevelUpUnlock_AMPSystem) == "function" then
		local ok = pcall(addon.OnLevelUpUnlock_AMPSystem, addon)
		if ok then return end
	end
	Event_FireGenericEvent("ToggleAbilitiesWindow")
end

-----------------------------------------------------------------------------------------------
-- Fenster
-----------------------------------------------------------------------------------------------

function BezAmps:BuildWindow()
	if self.wndMain and self.wndMain:IsValid() then return end
	local L = self.L
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BezAmpsForm", nil, self)
	self.wndSearch = self.wndMain:FindChild("Search")
	self.wndList = self.wndMain:FindChild("List")
	self.wndSearch:SetPrompt(L.prompt)
	self.wndSearch:SetPromptColor("ff5d6b7e")
	self.wndSearch:SetTooltip(L.promptTip)
	self.wndMain:FindChild("BtnClose"):SetTooltip(L.close)
	self.wndMain:FindChild("Points"):SetTooltip(L.pointsTip)
	self.wndMain:FindChild("BtnSort"):SetTooltip(L.sortTip)
	self.wndMain:FindChild("BtnDim"):SetTooltip(L.dimTip)
	self.wndMain:FindChild("BtnDock"):SetTooltip(L.dockTip)

	-- Kopf-Verlauf
	local wndBands = self.wndMain:FindChild("HeaderBands")
	local n = #karHeaderBands
	for i, strColor in ipairs(karHeaderBands) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "Fill", wndBands, self)
		wnd:SetAnchorPoints((i - 1) / n, 0, i / n, 1)
		wnd:SetAnchorOffsets(0, 0, 1, 0)
		wnd:SetBGColor(strColor)
	end
	local wndShade = Apollo.LoadForm(self.xmlDoc, "Fill", wndBands, self)
	wndShade:SetAnchorPoints(0, 0.62, 1, 1)
	wndShade:SetAnchorOffsets(0, 0, 0, 0)
	wndShade:SetBGColor("55000000")

	-- Kategorie-Chips
	local wndCats = self.wndMain:FindChild("Cats")
	self.tCatChips = {}
	local nCats = #karCatOrder
	for i, nCat in ipairs(karCatOrder) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "Chip", wndCats, self)
		wnd:SetAnchorPoints((i - 1) / nCats, 0, i / nCats, 1)
		wnd:SetAnchorOffsets(i > 1 and 2 or 0, 0, i < nCats and -2 or 0, 0)
		wnd:SetData({ strKind = "cat", nCat = nCat })
		wnd:SetText(ktCat[nCat].short[self.strLang])
		wnd:SetTooltip(self:CatName(nCat) .. "\n" .. L.catTip)
		self.tCatChips[nCat] = wnd
	end

	-- Zustands-Chips
	local wndStates = self.wndMain:FindChild("States")
	self.tStateChips = {}
	local nStates = #ktStateFilters
	for i, strState in ipairs(ktStateFilters) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "Chip", wndStates, self)
		wnd:SetAnchorPoints((i - 1) / nStates, 0, i / nStates, 1)
		wnd:SetAnchorOffsets(i > 1 and 2 or 0, 0, i < nStates and -2 or 0, 0)
		wnd:SetData({ strKind = "state", strState = strState })
		wnd:SetText(L.states[strState])
		wnd:SetTooltip(L.stateTips[strState])
		self.tStateChips[strState] = wnd
	end

	if self.tPos and not self.bDocked then
		self.wndMain:SetAnchorOffsets(self.tPos[1], self.tPos[2], self.tPos[3], self.tPos[4])
	end
end

function BezAmps:Open()
	self:BuildWindow()
	self.wndMain:Show(true)
	self.wndMain:ToFront()
	self:DockNow()
	self.wndSearch:SetText(self.strQuery or "")
	self:RefreshData()
	self.timerTick:Start()
end

function BezAmps:Close()
	self.timerTick:Stop()
	self:ClearWheel()
	if self.wndMain and self.wndMain:IsValid() and self.wndMain:IsShown() then
		self.bClosing = true
		self.wndMain:Close()
		self.bClosing = false
	end
end

function BezAmps:OnWindowClosed(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.timerTick:Stop()
	self:ClearWheel()
end

function BezAmps:OnCloseClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:Close()
end

-- Fenster per Maus verschoben -> frei platziert
function BezAmps:OnWindowMove(wndHandler, wndControl)
	if wndHandler ~= wndControl or self.bMovingSelf then return end
	self.bDocked = false
	local l, t, r, b = self.wndMain:GetAnchorOffsets()
	self.tPos = { l, t, r, b }
	self:UpdateFooter()
end

function BezAmps:DockNow()
	if not self.bDocked or not self.wndMain then return end
	local wndAbilities = self:GetAbilitiesWindow()
	if not wndAbilities or not wndAbilities:IsShown() then return end
	local l, t, r, b = wndAbilities:GetRect()
	local nL, nT, nR, nB = r + knDockGap, t + 24, r + knDockGap + knPanelWidth, b - 24
	local cl, ct, cr, cb = self.wndMain:GetAnchorOffsets()
	if cl ~= nL or ct ~= nT or cr ~= nR or cb ~= nB then
		self.bMovingSelf = true
		self.wndMain:SetAnchorPoints(0, 0, 0, 0)
		self.wndMain:SetAnchorOffsets(nL, nT, nR, nB)
		self.bMovingSelf = false
	end
end

function BezAmps:OnTick()
	if not self.wndMain or not self.wndMain:IsShown() then
		self.timerTick:Stop()
		return
	end
	-- Fähigkeiten-Fenster zu (ohne Close-Ereignis) -> mit schließen
	if not self:GetCarbineAmps() then
		local wndAbilities = self:GetAbilitiesWindow()
		if not wndAbilities or not wndAbilities:IsShown() then
			self:Close()
			return
		end
	end
	self:DockNow()
	self:AnimateLock()
end

-----------------------------------------------------------------------------------------------
-- Daten
-----------------------------------------------------------------------------------------------

function BezAmps:CatName(nCat)
	local t = ktCat[nCat]
	if not t then return "?" end
	local ok, str = pcall(Apollo.GetString, t.key)
	if ok and type(str) == "string" and str ~= "" and not str:find("^#") and str ~= t.key then return str end
	return t[self.strLang]
end

local function AvailabilityEnum()
	local t = AbilityBook and AbilityBook.CodeEnumEldanAvailability or {}
	return {
		Unavailable = t.Unavailable or 0,
		Inaccessible = t.Inaccessible or 1,
		Activated = t.Activated or 2,
	}
end

function BezAmps:RefreshData()
	local tData = nil
	if AbilityBook and AbilityBook.GetEldanAugmentationData then
		local ok, r = pcall(AbilityBook.GetEldanAugmentationData, AbilityBook.GetCurrentSpec())
		if ok and type(r) == "table" then tData = r end
	end
	local E = AvailabilityEnum()
	local addon = self:GetCarbineAmps()
	local tCachedCarbine = addon and addon.tCachedAmps or {}

	self.arAmps = {}
	self.tById = {}
	local tActive = {}
	for _, tAmp in ipairs(tData and tData.tAugments or {}) do
		if tAmp.eEldanAvailability == E.Activated then tActive[tAmp.nId] = true end
	end
	for _, tAmp in ipairs(tData and tData.tAugments or {}) do
		local strTitle = type(tAmp.strTitle) == "string" and tAmp.strTitle or ""
		if strTitle == "" then strTitle = "AMP " .. tostring(tAmp.nId) end
		local strDesc = PlainText(tAmp.strDescription)
		local strState
		if tAmp.eEldanAvailability == E.Activated then
			strState = (tAmp.bIsCached or tCachedCarbine[tAmp.nId]) and ksPending or ksActive
		elseif tAmp.eEldanAvailability == E.Unavailable then
			strState = ksLocked
		elseif tAmp.eEldanAvailability == E.Inaccessible then
			strState = ksInaccessible
		else
			local nReq = tAmp.nEldanAugmentationIdRequired
			if nReq and nReq ~= 0 and not tActive[nReq] then strState = ksNeedsPrereq else strState = ksPickable end
		end
		local nTier = tonumber(tAmp.nCategoryTier) or 1
		local strCat = self:CatName(tAmp.nCategoryId)
		local tEntry = {
			nId = tAmp.nId, tAmp = tAmp, strTitle = strTitle, strDesc = strDesc,
			nCat = tAmp.nCategoryId, strCat = strCat, nTier = nTier,
			nCost = tonumber(tAmp.nPowerCost) or 0, strState = strState,
			nReq = tAmp.nEldanAugmentationIdRequired,
			strTitleLow = Lower(strTitle), strDescLow = Lower(strDesc),
			-- Zusatzwörter: Kategorie (beide Sprachen), Stufe
			strExtraLow = Lower(table.concat({ strCat, ktCat[tAmp.nCategoryId] and ktCat[tAmp.nCategoryId].en or "",
				ktCat[tAmp.nCategoryId] and ktCat[tAmp.nCategoryId].de or "", "t" .. nTier, "tier" .. nTier, "stufe" .. nTier,
				"tier " .. nTier, "stufe " .. nTier }, " ")),
		}
		table.insert(self.arAmps, tEntry)
		self.tById[tEntry.nId] = tEntry
	end

	-- Punkte
	local nTotal = AbilityBook.GetTotalPower and AbilityBook.GetTotalPower() or 0
	local nFree = AbilityBook.GetAvailablePower and AbilityBook.GetAvailablePower() or 0
	local wndPoints = self.wndMain:FindChild("Points")
	if nTotal > 0 and nFree <= 0 then
		wndPoints:SetText(string.format(self.L.pointsAll, nTotal))
	else
		wndPoints:SetText(string.format(self.L.points, nFree, nTotal))
	end
	local fFrac = nTotal > 0 and math.max(0, math.min(1, (nTotal - nFree) / nTotal)) or 0
	self.wndMain:FindChild("PointsFill"):SetAnchorPoints(0, 0, fFrac, 1)
	self.wndMain:FindChild("PointsFill"):SetBGColor(nFree > 0 and "ff00e5ff" or "ffff4fd0")

	self:BuildRows()
	self:ApplyFilter()
end

function BezAmps:BuildRows()
	self.wndList:DestroyChildren()
	self.tRows = {}
	for _, tEntry in ipairs(self.arAmps) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "ResultRow", self.wndList, self)
		wnd:SetData(tEntry)
		local strColor = ktCat[tEntry.nCat] and ktCat[tEntry.nCat].color or "8899aa"
		wnd:FindChild("Stripe"):SetBGColor("ff" .. strColor)
		wnd:FindChild("Tint"):SetBGColor("16" .. strColor)
		wnd:FindChild("Fav"):SetData(tEntry)
		wnd:FindChild("Pick"):SetData(tEntry)
		wnd:FindChild("Pick"):SetText(self.L.pick)
		wnd:FindChild("Pick"):SetTooltip(self.L.pickTip)
		self.tRows[tEntry.nId] = wnd
		self:DrawRowStatic(wnd, tEntry)
	end
end

function BezAmps:DrawRowStatic(wnd, tEntry)
	local L = self.L
	local strMeta = string.format(tEntry.nCost == 1 and L.meta or L.metaPts, tEntry.strCat, tEntry.nTier, tEntry.nCost)
	if tEntry.strState == ksNeedsPrereq and self.tById[tEntry.nReq] then
		strMeta = strMeta .. " · " .. string.format(L.requires, self.tById[tEntry.nReq].strTitle)
	end
	wnd:FindChild("Meta"):SetText(strMeta)
	local wndState = wnd:FindChild("State")
	wndState:SetText(L.badge[tEntry.strState] or "")
	wndState:SetBGColor(ktStateColor[tEntry.strState] or "ff2a3344")
	wnd:FindChild("Pick"):Show(tEntry.strState == ksPickable and self:GetCarbineAmps() ~= nil)
	local bFav = self.tFav[tEntry.nId] and true or false
	local wndFav = wnd:FindChild("Fav")
	wndFav:SetText(bFav and "*" or "+")
	wndFav:SetBGColor(bFav and "ffffc21a" or "ff1a2030")
	wndFav:SetTextColor(bFav and "ff201400" or "ff6d7c90")
	wndFav:SetTooltip(bFav and L.unfav or L.fav)
	local strTip = tEntry.strTitle .. "\n" .. strMeta .. "\n\n" .. tEntry.strDesc
	if L.badgeTip[tEntry.strState] then strTip = strTip .. "\n\n" .. L.badgeTip[tEntry.strState] end
	wnd:SetTooltip(strTip)
	wnd:FindChild("Selected"):Show(self.nSelectedId == tEntry.nId)
end

-----------------------------------------------------------------------------------------------
-- Suche und Filter
-----------------------------------------------------------------------------------------------

-- Passt der Eintrag? Liefert zusätzlich die Fundstellen in Titel und Beschreibung.
function BezAmps:Match(tEntry, tTerms)
	for _, strWord in ipairs(tTerms.exclude) do
		if tEntry.strTitleLow:find(strWord, 1, true) or tEntry.strDescLow:find(strWord, 1, true)
			or tEntry.strExtraLow:find(strWord, 1, true) then
			return false
		end
	end
	for _, strWord in ipairs(tTerms.include) do
		if not (tEntry.strTitleLow:find(strWord, 1, true) or tEntry.strDescLow:find(strWord, 1, true)
			or tEntry.strExtraLow:find(strWord, 1, true)) then
			return false
		end
	end
	return true
end

function BezAmps:PassesFilters(tEntry)
	if next(self.tCatFilter) and not self.tCatFilter[tEntry.nCat] then return false end
	local s = self.strState
	if s == "active" then return tEntry.strState == ksActive or tEntry.strState == ksPending end
	if s == "pickable" then return tEntry.strState == ksPickable end
	if s == "locked" then return tEntry.strState == ksLocked or tEntry.strState == ksNeedsPrereq or tEntry.strState == ksInaccessible end
	if s == "fav" then return self.tFav[tEntry.nId] and true or false end
	return true
end

local ktStateRank = { [ksPending] = 1, [ksActive] = 2, [ksPickable] = 3, [ksNeedsPrereq] = 4, [ksLocked] = 5, [ksInaccessible] = 6 }
local ktCatRank = {}
for i, nCat in ipairs(karCatOrder) do ktCatRank[nCat] = i end

function BezAmps:SortEntries(ar)
	local s = self.strSort
	local function byName(a, b)
		if a.strTitleLow ~= b.strTitleLow then return a.strTitleLow < b.strTitleLow end
		return a.nId < b.nId
	end
	table.sort(ar, function(a, b)
		local fa, fb = self.tFav[a.nId] and 0 or 1, self.tFav[b.nId] and 0 or 1
		if fa ~= fb then return fa < fb end   -- Gemerkte immer oben
		if s == "name" then return byName(a, b) end
		if s == "cost" then
			if a.nCost ~= b.nCost then return a.nCost > b.nCost end
			return byName(a, b)
		end
		if s == "tier" then
			if a.nTier ~= b.nTier then return a.nTier < b.nTier end
			return byName(a, b)
		end
		if s == "state" then
			local ra, rb = ktStateRank[a.strState] or 9, ktStateRank[b.strState] or 9
			if ra ~= rb then return ra < rb end
			return byName(a, b)
		end
		local ca, cb = ktCatRank[a.nCat] or 9, ktCatRank[b.nCat] or 9
		if ca ~= cb then return ca < cb end
		if a.nTier ~= b.nTier then return a.nTier < b.nTier end
		return byName(a, b)
	end)
end

function BezAmps:ApplyFilter()
	if not self.wndMain then return end
	local tTerms = ParseQuery(self.strQuery)
	local bQuery = #tTerms.include > 0 or #tTerms.exclude > 0
	local arShown = {}
	self.tMatch = {}
	for _, tEntry in ipairs(self.arAmps) do
		local bText = self:Match(tEntry, tTerms)
		if bText then self.tMatch[tEntry.nId] = true end
		if bText and self:PassesFilters(tEntry) then table.insert(arShown, tEntry) end
	end
	self:SortEntries(arShown)

	-- Zeilen anordnen (versteckte Zeilen liegen außerhalb)
	local tShown = {}
	local y = 0
	for _, tEntry in ipairs(arShown) do
		local wnd = self.tRows[tEntry.nId]
		if wnd then
			tShown[tEntry.nId] = true
			self:DrawRowText(wnd, tEntry, tTerms)
			local h = tEntry.strDesc ~= "" and knRowHeight or knRowHeightCompact
			wnd:SetAnchorOffsets(0, y, 0, y + h)
			wnd:Show(true)
			y = y + h
		end
	end
	for nId, wnd in pairs(self.tRows) do
		if not tShown[nId] then wnd:Show(false) end
	end
	self.wndList:RecalculateContentExtents()
	self.nShown = #arShown

	self.wndMain:FindChild("Hits"):SetText(string.format(self.L.hits, #arShown, #self.arAmps))
	local wndEmpty = self.wndMain:FindChild("Empty")
	if #self.arAmps == 0 then
		wndEmpty:SetText(self.L.noData)
		wndEmpty:Show(true)
	elseif #arShown == 0 then
		wndEmpty:SetText(self.L.none)
		wndEmpty:Show(true)
	else
		wndEmpty:Show(false)
	end
	self.wndMain:FindChild("SearchGlow"):SetBGColor(bQuery and (#arShown > 0 and "ff00e5ff" or "ffff4a5a") or "ff2b3a55")

	-- Das erste Ergebnis automatisch markieren, wenn gesucht wird
	self.bQuery = bQuery
	self:UpdateChips()
	self:UpdateFooter()
	self:ApplyWheel()
end

-- Name hervorheben, Ausschnitt aus dem Tooltip um den ersten Treffer
function BezAmps:DrawRowText(wnd, tEntry, tTerms)
	local arTitle = FindRanges(tEntry.strTitleLow, tTerms.include)
	local strName = HighlightAML(tEntry.strTitle, arTitle, "ff00f0ff")
	wnd:FindChild("Name"):SetAML('<P Font="CRB_InterfaceMedium_B" TextColor="ffffffff">' .. strName .. '</P>')

	local arDesc = FindRanges(tEntry.strDescLow, tTerms.include)
	local strDesc = tEntry.strDesc
	local strAML = ""
	tEntry.bSnippet = false
	if strDesc ~= "" then
		-- Eine Zeile: rund 60 Zeichen, bei einem Treffer im Text ab dem Wort kurz davor.
		local nFrom, nLen = 1, knSnippetBytes
		if arDesc[1] then
			tEntry.bSnippet = true
			local a = arDesc[1][1]
			if a > 24 then
				nFrom = a - 18
				local nSpace = strDesc:find(" ", nFrom, true)
				if nSpace and nSpace < a then nFrom = nSpace + 1 end
				nFrom = CharStart(strDesc, nFrom)
			end
		end
		local nTo = math.min(#strDesc, nFrom + nLen - 1)
		if nTo < #strDesc then
			-- am Wortende aufhören, nicht mitten im Zeichen
			local nCut = nTo
			while nCut > nFrom + nLen / 2 and strDesc:sub(nCut + 1, nCut + 1) ~= " " do nCut = nCut - 1 end
			if nCut > nFrom + nLen / 2 then nTo = nCut end
			local nNext = nTo + 1
			while nNext <= #strDesc do
				local c = strDesc:byte(nNext)
				if c < 128 or c >= 192 then break end
				nNext = nNext + 1
			end
			nTo = nNext - 1
		end
		local strPart = strDesc:sub(nFrom, nTo)
		local strLead = nFrom > 1 and "… " or ""
		local strTail = nTo < #strDesc and " …" or ""
		strAML = '<P Font="CRB_InterfaceSmall" TextColor="ff8a9bb0">' .. strLead
			.. HighlightAML(strPart, arDesc, "ffffd23f", nFrom - 1) .. strTail .. '</P>'
	end
	local wndSnippet = wnd:FindChild("Snippet")
	wndSnippet:SetAML(strAML)
	wndSnippet:Show(strAML ~= "")
end

function BezAmps:UpdateChips()
	if not self.tCatChips then return end
	local bAll = next(self.tCatFilter) == nil
	for nCat, wnd in pairs(self.tCatChips) do
		local bOn = bAll or self.tCatFilter[nCat]
		local strColor = ktCat[nCat].color
		wnd:SetBGColor(bOn and ("cc" .. strColor) or "ff151a24")
		wnd:SetTextColor(bOn and "ff10131a" or ("ff" .. strColor))
		wnd:FindChild("Bar"):SetBGColor(bOn and "ffffffff" or ("ff" .. strColor))
		wnd:FindChild("Bar"):Show(not bAll and bOn)
	end
	for strState, wnd in pairs(self.tStateChips) do
		local bOn = self.strState == strState
		wnd:SetBGColor(bOn and "ff00b8d9" or "ff151a24")
		wnd:SetTextColor(bOn and "ff051014" or "ffaebfd2")
		wnd:FindChild("Bar"):SetBGColor(strState == "fav" and "ffffc21a" or "ff00e5ff")
		wnd:FindChild("Bar"):Show(bOn)
	end
end

function BezAmps:UpdateFooter()
	if not self.wndMain then return end
	local L = self.L
	self.wndMain:FindChild("BtnSort"):SetText(string.format(L.sort, L.sorts[self.strSort]))
	local wndDim = self.wndMain:FindChild("BtnDim")
	wndDim:SetText(string.format(L.dim, self.bDim and L.on or L.off))
	wndDim:SetBGColor(self.bDim and "ff1f3550" or "ff1a2030")
	local wndDock = self.wndMain:FindChild("BtnDock")
	wndDock:SetText(self.bDocked and L.docked or L.dock)
	wndDock:SetBGColor(self.bDocked and "ff1f3550" or "ff4a1d8f")
end

-----------------------------------------------------------------------------------------------
-- Rad: abdunkeln, hinscrollen, Zielmarkierung
-----------------------------------------------------------------------------------------------

function BezAmps:ApplyWheel()
	local tForms = self:GetWheelForms()
	if not tForms then return end
	local bFilterActive = self.bQuery or next(self.tCatFilter) ~= nil or self.strState ~= "all"
	for nId, wnd in pairs(tForms) do
		local fOpacity = 1
		if self.bDim and bFilterActive then
			local tEntry = self.tById[nId]
			local bOn = self.tMatch[nId] and tEntry and self:PassesFilters(tEntry)
			fOpacity = bOn and 1 or knDimOpacity
		end
		wnd:SetOpacity(fOpacity, 6)
	end
	if self.nSelectedId then self:PlaceLock(self.nSelectedId, false) end
end

function BezAmps:ClearWheel()
	local tForms = self:GetWheelForms()
	if tForms then
		for _, wnd in pairs(tForms) do wnd:SetOpacity(1, 6) end
	end
	if self.wndLock and self.wndLock:IsValid() then self.wndLock:Destroy() end
	self.wndLock = nil
end

-- Zielmarkierung um den AMP im Rad; bScroll = Rad dorthin scrollen
function BezAmps:PlaceLock(nId, bScroll)
	local tForms, wndMain = self:GetWheelForms()
	local wndAmp = tForms and tForms[nId]
	if not wndAmp then return false end
	local wndLayer = wndMain:FindChild("ScrollContainer:LightBulbLayer")
	if not wndLayer then return false end
	if not self.wndLock or not self.wndLock:IsValid() then
		self.wndLock = Apollo.LoadForm(self.xmlDoc, "Lock", wndLayer, self)
		self.arCorners = {}
		for i = 1, 8 do
			local wnd = Apollo.LoadForm(self.xmlDoc, "Fill", self.wndLock, self)
			wnd:SetAnchorPoints(0, 0, 0, 0)
			table.insert(self.arCorners, wnd)
		end
	end
	local l, t, r, b = wndAmp:GetAnchorOffsets()
	self.tLockCenter = { (l + r) / 2, (t + b) / 2, (r - l) / 2 }
	local tEntry = self.tById[nId]
	self.strLockColor = tEntry and ktCat[tEntry.nCat] and ("ff" .. ktCat[tEntry.nCat].color) or "ff00e5ff"
	self.wndLock:ToFront()
	self:AnimateLock()

	if bScroll then
		local wndScroll = wndMain:FindChild("ScrollContainer")
		if wndScroll then
			local nViewH = wndScroll:GetHeight()
			local nY = self.tLockCenter[2] - nViewH / 2
			local nMax = wndScroll:GetVScrollRange() or 0
			wndScroll:SetVScrollPos(math.max(0, math.min(nMax, nY)))
		end
	end
	return true
end

-- Vier Eckwinkel, die um den AMP pulsieren (pro Tick ein Stück)
function BezAmps:AnimateLock()
	if not self.wndLock or not self.wndLock:IsValid() or not self.tLockCenter then return end
	self.fPulse = (self.fPulse + knTick * 4.2) % (2 * math.pi)
	local s = (math.sin(self.fPulse) + 1) / 2          -- 0..1
	local cx, cy, nHalf = self.tLockCenter[1], self.tLockCenter[2], self.tLockCenter[3]
	local d = nHalf + 6 + s * 7                         -- Abstand der Winkel vom Mittelpunkt
	local nLen, nThick = 10, 3
	self.wndLock:SetAnchorOffsets(cx - d - 2, cy - d - 2, cx + d + 2, cy + d + 2)
	local w = 2 * d + 4
	local tBars = {
		{ 0, 0, nLen, nThick }, { 0, 0, nThick, nLen },                         -- oben links
		{ w - nLen, 0, w, nThick }, { w - nThick, 0, w, nLen },                 -- oben rechts
		{ 0, w - nThick, nLen, w }, { 0, w - nLen, nThick, w },                 -- unten links
		{ w - nLen, w - nThick, w, w }, { w - nThick, w - nLen, w, w },         -- unten rechts
	}
	local nAlpha = math.floor(150 + 105 * (1 - s))
	local strColor = string.format("%02x", nAlpha) .. (self.strLockColor or "ff00e5ff"):sub(3)
	for i, wnd in ipairs(self.arCorners or {}) do
		local tb = tBars[i]
		wnd:SetAnchorOffsets(tb[1], tb[2], tb[3], tb[4])
		wnd:SetBGColor(strColor)
	end
end

function BezAmps:Select(nId, bScroll)
	local nOld = self.nSelectedId
	self.nSelectedId = nId
	if nOld and self.tRows[nOld] then self.tRows[nOld]:FindChild("Selected"):Show(false) end
	if self.tRows[nId] then self.tRows[nId]:FindChild("Selected"):Show(true) end
	self:PlaceLock(nId, bScroll)
end

-----------------------------------------------------------------------------------------------
-- Bedienung
-----------------------------------------------------------------------------------------------

function BezAmps:OnSearchChanged(wndHandler, wndControl, strText)
	self.strQuery = strText or wndControl:GetText() or ""
	self:ApplyFilter()
end

function BezAmps:OnSearchEscape(wndHandler, wndControl)
	if (self.strQuery or "") == "" then
		self:Close()
		return
	end
	self.strQuery = ""
	self.wndSearch:SetText("")
	self:ApplyFilter()
end

-- Enter: ersten Treffer im Rad anspringen
function BezAmps:OnSearchReturn()
	local arShown = {}
	for _, tEntry in ipairs(self.arAmps) do
		if self.tMatch[tEntry.nId] and self:PassesFilters(tEntry) then table.insert(arShown, tEntry) end
	end
	self:SortEntries(arShown)
	if arShown[1] then self:Select(arShown[1].nId, true) end
end

function BezAmps:OnChipClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local tData = wndHandler:GetData()
	if not tData then return end
	local bRight = eMouseButton == GameLib.CodeEnumInputMouse.Right
	if tData.strKind == "cat" then
		local n = tData.nCat
		if bRight then
			if self.tCatFilter[n] then self.tCatFilter[n] = nil else self.tCatFilter[n] = true end
		else
			local nCount = 0
			for _ in pairs(self.tCatFilter) do nCount = nCount + 1 end
			if self.tCatFilter[n] and nCount == 1 then
				self.tCatFilter = {}
			else
				self.tCatFilter = { [n] = true }
			end
		end
	elseif tData.strKind == "state" then
		self.strState = tData.strState
	end
	self:ApplyFilter()
end

function BezAmps:OnRowClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local tEntry = wndHandler:GetData()
	if tEntry then self:Select(tEntry.nId, true) end
end

function BezAmps:OnRowEnter(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	wndHandler:FindChild("Hover"):Show(true)
end

function BezAmps:OnRowExit(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	wndHandler:FindChild("Hover"):Show(false)
end

function BezAmps:OnFavClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local tEntry = wndHandler:GetData()
	if not tEntry then return end
	self.tFav[tEntry.nId] = (not self.tFav[tEntry.nId]) or nil
	self:DrawRowStatic(self.tRows[tEntry.nId], tEntry)
	self:ApplyFilter()
end

-- "Wählen": den Klick-Handler des Carbine-Rads mit dessen eigenem Knopf aufrufen
function BezAmps:OnPickClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local tEntry = wndHandler:GetData()
	if not tEntry or tEntry.strState ~= ksPickable then return end
	local addon = self:GetCarbineAmps()
	local tForms = self:GetWheelForms()
	local wndAmp = tForms and tForms[tEntry.nId]
	local wndBtn = wndAmp and wndAmp:FindChild("AmpFormButton")
	if not addon or not wndBtn or type(addon.OnAmpFormBtn) ~= "function" then return end
	self:Select(tEntry.nId, true)
	addon:OnAmpFormBtn(wndBtn, wndBtn, GameLib.CodeEnumInputMouse.Left)
	-- Carbine baut das Rad nur bei CharacterEldanAugmentationsUpdated neu; der gewählte AMP
	-- steht aber sofort in tCachedAmps. Liste deshalb gleich auffrischen.
	self:RefreshData()
end

function BezAmps:OnSortClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local nIdx = 1
	for i, s in ipairs(ktSorts) do if s == self.strSort then nIdx = i end end
	local nStep = eMouseButton == GameLib.CodeEnumInputMouse.Right and -1 or 1
	self.strSort = ktSorts[(nIdx - 1 + nStep) % #ktSorts + 1]
	self:ApplyFilter()
end

function BezAmps:OnDimClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.bDim = not self.bDim
	self:ApplyFilter()
end

function BezAmps:OnDockClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.bDocked = true
	self.tPos = nil
	self:DockNow()
	self:UpdateFooter()
end

local BezAmpsInst = BezAmps:new()
BezAmpsInst:Init()
