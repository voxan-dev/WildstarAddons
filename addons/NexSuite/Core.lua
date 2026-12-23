-----------------------------------------------------------------------------------------------
-- NexSuite: mehrere Werkzeuge als EIN Addon.
--
-- Warum: Jedes Addon mit eigener toc.xml ist im Addons-Fenster (Esc -> Addons) ein eigener
-- Eintrag und bringt meist einen eigenen Eintrag im Interface-Menue mit. Eine Suite aus vielen
-- kleinen Addons macht beide Listen voll. Hier gibt es dafuer:
--   * EINE toc.xml, die mehrere Lua-Dateien laedt (Core.lua, Menu.lua, Options.lua, Modules/*.lua).
--     Nur der Kern meldet sich mit Apollo.RegisterAddon an -> ein Eintrag im Addons-Fenster und
--     ein Knopf unter "Konfigurieren".
--   * Module, die der Kern ein- und ausschaltet (Optionsfenster oder /ns an|aus <Modul>).
--     Ein ausgeschaltetes Modul hat keine Events, Timer oder Fenster, kostet also keine Rechenzeit.
--   * Einen Eintrag im Interface-Menue fuer die ganze Suite, die Module stehen in dessen Untermenue.
--   * Optional das Gruppieren fremder Eintraege im Interface-Menue (Menu.lua).
--
-- Ein Modul ist eine Lua-Datei, die sich beim Laden mit NexSuite:NewModule(...) anmeldet und dann
-- seine Funktionen an die zurueckgegebene Tabelle haengt. Vorlage: docs/ModuleTemplate.lua.
--
-- Reihenfolge im Client: Zuerst laufen alle Script-Dateien aller Addons (dabei melden sich Kern und
-- Module an), danach ruft der Client OnLoad, spaeter OnRestore je Speicherebene. OnRestore kann vor
-- oder nach dem Laden der Fenster-XML kommen, darum puffert der Kern die Daten.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "Apollo"

local kstrVersion = "0.2.0"
local knSaveVersion = 1

-- Eintrag im Interface-Menue und Namen der Slash-Befehle der Suite selbst
local kstrMenuEvent = "NexSuite_OpenSuiteMenu"
local karSuiteSlash = { "ns", "nexsuite" }

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 then return "en" elseif nId == 3 then return "fr" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	if ok2 and strCancel == "Annuler" then return "fr" end
	return "en"
end

local ktStrings = {
	en = {
		suite = "NexSuite",
		options = "Options",
		modOff = "Module %s is turned off. Turn it on with /ns on %s or in the options (/ns).",
		modOn = "%s turned on.",
		modOffNow = "%s turned off.",
		unknown = "Unknown module \"%s\". Modules: %s",
		legacy = "%s stays off because the separate addon %s is still installed. Remove its folder from the Addons folder, then /reloadui.",
		imported = "Settings of %s taken over from the separate addon %s. Its folder can now be removed.",
		failed = "Module %s failed and was turned off: %s",
		help = "NexSuite %s: /ns (options), /ns list, /ns on <module>, /ns off <module>, /ns lang [auto|de|en|fr]",
		list = "Modules: %s",
		stOn = "on", stOff = "off", stLegacy = "off (old addon installed)", stError = "error",
		optModules = "Modules", optMenu = "Interface menu",
		optGroup = "Group entries in the interface menu",
		optGroupTip = "Entries whose name starts with the prefix become one entry with a small menu. Groups need at least two entries.",
		menuActive = "Grouping is active.",
		menuOff = "Grouping is off.",
		menuUnavailable = "Not possible: another addon replaces the interface menu (e.g. ForgeUI or CandyUI). NexSuite keeps its own single entry.",
		menuFailed = "Interface menu grouping turned off after an error: %s",
		groupName = "Name", groupPrefix = "Prefix", groupAdd = "Add group", groupReset = "Defaults",
		groupDelete = "Remove group", groupCount = "%d entries",
		footer = "NexSuite %s · /ns · changes apply right away",
		lang = "Language", langTip = "Language of NexSuite and its modules. Auto follows the game client.",
		langNow = "Language: %s", langUsage = "Usage: /ns lang auto|de|en|fr",
	},
	de = {
		suite = "NexSuite",
		options = "Optionen",
		modOff = "Modul %s ist ausgeschaltet. Einschalten mit /ns an %s oder in den Optionen (/ns).",
		modOn = "%s eingeschaltet.",
		modOffNow = "%s ausgeschaltet.",
		unknown = "Unbekanntes Modul \"%s\". Module: %s",
		legacy = "%s bleibt aus, weil das einzelne Addon %s noch installiert ist. Seinen Ordner aus dem Addons-Ordner entfernen, dann /reloadui.",
		imported = "Einstellungen von %s aus dem einzelnen Addon %s übernommen. Dessen Ordner kann jetzt weg.",
		failed = "Modul %s hatte einen Fehler und wurde ausgeschaltet: %s",
		help = "NexSuite %s: /ns (Optionen), /ns liste, /ns an <Modul>, /ns aus <Modul>, /ns lang [auto|de|en|fr]",
		list = "Module: %s",
		stOn = "an", stOff = "aus", stLegacy = "aus (altes Addon installiert)", stError = "Fehler",
		optModules = "Module", optMenu = "Interface-Menü",
		optGroup = "Einträge im Interface-Menü gruppieren",
		optGroupTip = "Einträge, deren Name mit dem Präfix beginnt, werden zu einem Eintrag mit kleinem Menü. Eine Gruppe braucht mindestens zwei Einträge.",
		menuActive = "Gruppieren ist aktiv.",
		menuOff = "Gruppieren ist aus.",
		menuUnavailable = "Nicht möglich: Ein anderes Addon ersetzt das Interface-Menü (z. B. ForgeUI oder CandyUI). NexSuite behält trotzdem ihren einen Eintrag.",
		menuFailed = "Gruppieren im Interface-Menü nach einem Fehler abgeschaltet: %s",
		groupName = "Name", groupPrefix = "Präfix", groupAdd = "Gruppe hinzufügen", groupReset = "Vorgabe",
		groupDelete = "Gruppe entfernen", groupCount = "%d Einträge",
		footer = "NexSuite %s · /ns · Änderungen wirken sofort",
		lang = "Sprache", langTip = "Sprache von NexSuite und seinen Modulen. Auto folgt dem Spiel-Client.",
		langNow = "Sprache: %s", langUsage = "Verwendung: /ns lang auto|de|en|fr",
	},
	fr = {
		suite = "NexSuite",
		options = "Options",
		modOff = "Le module %s est désactivé. Activez-le avec /ns on %s ou dans les options (/ns).",
		modOn = "%s activé.",
		modOffNow = "%s désactivé.",
		unknown = "Module inconnu \"%s\". Modules : %s",
		legacy = "%s reste désactivé car l'addon séparé %s est encore installé. Supprimez son dossier du dossier Addons, puis /reloadui.",
		imported = "Réglages de %s repris de l'addon séparé %s. Son dossier peut maintenant être supprimé.",
		failed = "Le module %s a rencontré une erreur et a été désactivé : %s",
		help = "NexSuite %s : /ns (options), /ns list, /ns on <module>, /ns off <module>, /ns lang [auto|de|en|fr]",
		list = "Modules : %s",
		stOn = "actif", stOff = "inactif", stLegacy = "inactif (ancien addon installé)", stError = "erreur",
		optModules = "Modules", optMenu = "Menu d'interface",
		optGroup = "Regrouper les entrées du menu d'interface",
		optGroupTip = "Les entrées dont le nom commence par le préfixe forment une seule entrée avec un petit menu. Un groupe nécessite au moins deux entrées.",
		menuActive = "Le regroupement est actif.",
		menuOff = "Le regroupement est désactivé.",
		menuUnavailable = "Impossible : un autre addon remplace le menu d'interface (p. ex. ForgeUI ou CandyUI). NexSuite conserve tout de même sa propre entrée.",
		menuFailed = "Regroupement du menu d'interface désactivé après une erreur : %s",
		groupName = "Nom", groupPrefix = "Préfixe", groupAdd = "Ajouter un groupe", groupReset = "Par défaut",
		groupDelete = "Supprimer le groupe", groupCount = "%d entrées",
		footer = "NexSuite %s · /ns · les modifications sont immédiates",
		lang = "Langue", langTip = "Langue de NexSuite et de ses modules. Auto suit le client du jeu.",
		langNow = "Langue : %s", langUsage = "Utilisation : /ns lang auto|de|en|fr",
	},
}

-- Sprachwahl der Suite: "auto" = Client-Sprache. Die Module nutzen dieselbe Sprache.
local karLangOrder = { "auto", "de", "en", "fr" }
local ktLangName = { auto = "Auto", de = "Deutsch", en = "English", fr = "Français" }

-----------------------------------------------------------------------------------------------
-- Der Kern
-----------------------------------------------------------------------------------------------

local Suite = {
	kstrVersion = kstrVersion,
	tModules = {},        -- Name -> Modul
	arOrder = {},         -- Namen in Anmeldereihenfolge
	tEnabled = {},        -- Name -> true/false (Konto-Ebene); fehlt = Vorgabe des Moduls
	tSaved = {},          -- [eLevel][Name] = Daten des Moduls; bleiben erhalten, wenn es aus ist
	tImported = {},       -- [eLevel][Name] = aus einem alten Einzel-Addon uebernommen (ImportLegacy)
	tSlash = {},          -- Slash-Befehl -> Modulname
	tSettings = {         -- Einstellungen des Kerns (Konto)
		bGroupMenu = true,
		arGroups = nil,   -- nil = Vorgabe aus Menu.lua
		strLangSetting = "auto",   -- "auto" | "de" | "en" | "fr"
	},
	nPendingDocs = 0,
	bLoaded = false,      -- OnLoad gelaufen
	bReady = false,       -- alle Modul-XML geladen, Module initialisiert
}

-- global, damit die Modul-Dateien (und notfalls andere Addons) sich anmelden koennen
NexSuite = Suite

function Suite:Text(t)
	if type(t) ~= "table" then return tostring(t or "") end
	return t[self.strLang] or t.en or t.de or ""
end

function Suite:Print(str)
	Print("NexSuite: " .. str)
end

-- Namen der Sprachen fuer die Anzeige (Optionen, /ns lang)
function Suite:LangName(strSetting)
	return ktLangName[strSetting] or ktLangName.auto
end

function Suite:GetStrings() return ktStrings end

-- Sprache bestimmen (Einstellung oder Client), Module benachrichtigen, Fenster neu beschriften.
-- Wirkt sofort; ohne OnLoad (Skripte laufen noch) bleibt es beim Vormerken.
function Suite:ApplyLanguage()
	local strSetting = self.tSettings.strLangSetting
	if strSetting == "auto" or not ktStrings[strSetting] then
		self.strLang = DetectLanguage()
	else
		self.strLang = strSetting
	end
	self.L = ktStrings[self.strLang] or ktStrings.en
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if mod.bInitialized then self:SafeCall(mod, "OnLanguage", self.strLang) end
	end
	if self.RelabelOptions then self:RelabelOptions() end
end

function Suite:SetLanguageSetting(strSetting)
	if strSetting ~= "auto" and not ktStrings[strSetting] then return false end
	self.tSettings.strLangSetting = strSetting
	self:ApplyLanguage()
	return true
end

function Suite:LangSummary()
	if self.tSettings.strLangSetting == "auto" then return "auto → " .. self.strLang end
	return self.strLang
end

function Suite:ModuleNames()
	local ar = {}
	for _, strName in ipairs(self.arOrder) do table.insert(ar, strName) end
	return table.concat(ar, ", ")
end

-----------------------------------------------------------------------------------------------
-- Modul-Grundlage: Hilfen, die jedes Modul ueber seine Metatabelle bekommt.
-- Wichtig: Events, Timer und Fenster ueber diese Hilfen anlegen, dann raeumt der Kern sie beim
-- Ausschalten selbst weg (wie ein Destruktor, den man nicht vergessen kann).
-----------------------------------------------------------------------------------------------

local Module = {}
Module.__index = Module

function Module:Text(t) return Suite:Text(t) end
function Module:Print(str) Print(Suite:Text(self.tTitle) .. ": " .. str) end
function Module:IsEnabled() return self.bEnabled == true end

-- Event fuer die Dauer "eingeschaltet" abonnieren. strFn = Name der Methode (Vorgabe "On"..Event).
function Module:RegisterEvent(strEvent, strFn)
	strFn = strFn or ("On" .. strEvent)
	assert(type(self[strFn]) == "function", "NexSuite: " .. self.strName .. " hat keine Methode " .. strFn)
	Apollo.RegisterEventHandler(strEvent, strFn, self)
	self.tEvents[strEvent] = true
end

function Module:UnregisterEvent(strEvent)
	if self.tEvents[strEvent] then
		Apollo.RemoveEventHandler(strEvent, self)
		self.tEvents[strEvent] = nil
	end
end

-- Timer, der beim Ausschalten angehalten wird.
function Module:CreateTimer(nSeconds, bRepeat, strFn)
	local timer = ApolloTimer.Create(nSeconds, bRepeat, strFn, self)
	table.insert(self.arTimers, timer)
	return timer
end

-- Fenster aus der XML des Moduls. Fenster ohne Eltern werden beim Ausschalten zerstoert;
-- also in OnEnable anlegen und nicht ueber das Ausschalten hinweg aufheben.
function Module:LoadForm(strForm, wndParent, tHandler)
	local wnd = Apollo.LoadForm(self.xmlDoc, strForm, wndParent, tHandler or self)
	if wnd and wndParent == nil then table.insert(self.arWindows, wnd) end
	return wnd
end

-----------------------------------------------------------------------------------------------
-- Anmelden eines Moduls
--
-- tInfo-Felder (alle optional ausser tTitle):
--   tTitle         { de = "...", en = "..." }      Name in Optionen und Menue
--   tDesc          { de = "...", en = "..." }      eine Zeile Beschreibung
--   bDefaultEnabled  true/false                    Vorgabe, solange der Spieler nichts gewaehlt hat
--   strXml         "Modules/Name.xml"              Fenster-Datei (Pfad relativ zum Addon-Ordner)
--   arSlash        { "bia", "itemadd" }            Slash-Befehle -> Modul:OnSlash(strCmd, strArgs)
--   tMenu          { de = "...", en = "..." }      Eintrag im Suite-Menue -> Modul:OnMenu()
--   strMenuIcon    Sprite fuer den Eintrag
--   strLegacyAddon "NexItemAdd"                    frueheres Einzel-Addon (siehe Migration)
-- Methoden, die das Modul anbieten kann:
--   OnInitialize()  einmal, nachdem die XML geladen ist (auch wenn das Modul aus ist)
--   OnEnable() / OnDisable()
--   OnSave(eLevel) -> Tabelle oder nil, OnRestore(eLevel, tData)
--   ImportLegacy(eLevel, tData) -> Tabelle  (Daten des alten Einzel-Addons umbauen)
-----------------------------------------------------------------------------------------------

function Suite:NewModule(strName, tInfo)
	assert(type(strName) == "string" and strName ~= "", "NexSuite:NewModule braucht einen Namen")
	assert(self.tModules[strName] == nil, "NexSuite: Modul " .. strName .. " gibt es schon")
	local mod = setmetatable(tInfo or {}, Module)
	mod.strName = strName
	mod.tTitle = mod.tTitle or { en = strName }
	mod.bEnabled = false
	mod.bInitialized = false
	mod.tEvents, mod.arTimers, mod.arWindows = {}, {}, {}
	self.tModules[strName] = mod
	table.insert(self.arOrder, strName)

	for _, strCmd in ipairs(mod.arSlash or {}) do
		self.tSlash[string.lower(strCmd)] = strName
		if self.bLoaded then Apollo.RegisterSlashCommand(strCmd, "OnModuleSlash", self) end
	end
	if self.bLoaded then self:LoadModuleXml(mod) end
	return mod
end

-----------------------------------------------------------------------------------------------
-- Lebenszyklus des Kerns
-----------------------------------------------------------------------------------------------

function Suite:Init()
	-- true: Knopf unter Esc -> "Konfigurieren", ruft OnConfigure
	Apollo.RegisterAddon(self, true, "NexSuite", {})
end

function Suite:OnLoad()
	self:ApplyLanguage()
	self.bLoaded = true

	for _, strCmd in ipairs(karSuiteSlash) do Apollo.RegisterSlashCommand(strCmd, "OnSuiteSlash", self) end
	for strCmd in pairs(self.tSlash) do Apollo.RegisterSlashCommand(strCmd, "OnModuleSlash", self) end
	Apollo.RegisterEventHandler(kstrMenuEvent, "OnSuiteMenu", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)

	-- eigene Fenster (Optionen, Menue-Popup)
	self.nPendingDocs = 1
	self.xmlDoc = XmlDoc.CreateFromFile("NexSuite.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)

	for _, strName in ipairs(self.arOrder) do self:LoadModuleXml(self.tModules[strName]) end
end

function Suite:OnDocLoaded()
	self:DocDone()
end

-- XML eines Moduls laden; jedes Dokument meldet sich ueber einen kleinen Zwischenhalter zurueck.
function Suite:LoadModuleXml(mod)
	if not mod.strXml then
		if self.bReady then self:InitModule(mod); self:ApplyEnabled() end
		return
	end
	self.nPendingDocs = self.nPendingDocs + 1
	local tLoader = {}
	function tLoader.OnDocLoaded()
		mod.xmlDoc = tLoader.xmlDoc
		Suite:DocDone()
	end
	tLoader.xmlDoc = XmlDoc.CreateFromFile(mod.strXml)
	tLoader.xmlDoc:RegisterCallback("OnDocLoaded", tLoader)
end

function Suite:DocDone()
	self.nPendingDocs = self.nPendingDocs - 1
	if self.nPendingDocs > 0 then return end
	local bFirst = not self.bReady
	self.bReady = true
	for _, strName in ipairs(self.arOrder) do self:InitModule(self.tModules[strName]) end
	self:ApplyEnabled()
	if bFirst then
		self:MenuInstall()        -- Menu.lua
		self:RegisterMenuEntry()
	end
end

function Suite:SafeCall(mod, strFn, ...)
	local fn = mod[strFn]
	if type(fn) ~= "function" then return true end
	local ok, res = pcall(fn, mod, ...)
	if not ok then
		mod.strError = tostring(res)
		self:Print(string.format(self.L.failed, self:Text(mod.tTitle), mod.strError))
	end
	return ok, res
end

function Suite:InitModule(mod)
	if mod.bInitialized then return end
	mod.bInitialized = true
	self:SafeCall(mod, "OnInitialize")
	for eLevel, tByModule in pairs(self.tSaved) do
		if tByModule[mod.strName] ~= nil then self:SafeCall(mod, "OnRestore", eLevel, tByModule[mod.strName]) end
	end
end

-- Laeuft das alte Einzel-Addon noch? Apollo.GetAddon kennt jedes angemeldete Addon, sobald
-- dessen Script gelaufen ist, also vor jedem OnLoad. Eine "Bruecke" (siehe docs/MIGRATION) zaehlt nicht.
function Suite:LegacyRunning(mod)
	if not mod.strLegacyAddon then return false end
	local ok, addon = pcall(Apollo.GetAddon, mod.strLegacyAddon)
	return ok and type(addon) == "table" and not addon.bNexSuiteBridge
end

function Suite:WantsEnabled(mod)
	local b = self.tEnabled[mod.strName]
	if b == nil then b = mod.bDefaultEnabled ~= false end
	return b
end

function Suite:Status(mod)
	if mod.strError then return "error" end
	if mod.bEnabled then return "on" end
	if self:WantsEnabled(mod) and self:LegacyRunning(mod) then return "legacy" end
	return "off"
end

-- Ist-Zustand an den Wunsch angleichen (nach Laden, Wiederherstellen, Umschalten).
function Suite:ApplyEnabled()
	if not self.bReady then return end
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		local bWant = self:WantsEnabled(mod) and not mod.strError
		if bWant and self:LegacyRunning(mod) then
			if not mod.bLegacyWarned then
				mod.bLegacyWarned = true
				self:Print(string.format(self.L.legacy, self:Text(mod.tTitle), mod.strLegacyAddon))
			end
			bWant = false
		end
		if bWant and not mod.bEnabled then
			self:EnableModule(mod)
		elseif not bWant and mod.bEnabled then
			self:DisableModule(mod)
		end
	end
	if self.RefreshOptions then self:RefreshOptions() end
end

function Suite:EnableModule(mod)
	mod.bEnabled = true
	local ok = self:SafeCall(mod, "OnEnable")
	if not ok then self:DisableModule(mod) end
end

function Suite:DisableModule(mod)
	if mod.bEnabled then
		-- letzten Stand je Ebene sichern: OnSave fragt nur eingeschaltete Module
		if type(mod.OnSave) == "function" then
			for _, eLevel in pairs(GameLib.CodeEnumAddonSaveLevel) do
				local ok, tData = pcall(mod.OnSave, mod, eLevel)
				if ok and tData ~= nil then
					self.tSaved[eLevel] = self.tSaved[eLevel] or {}
					self.tSaved[eLevel][mod.strName] = tData
				end
			end
		end
		self:SafeCall(mod, "OnDisable")
	end
	mod.bEnabled = false
	for strEvent in pairs(mod.tEvents) do Apollo.RemoveEventHandler(strEvent, mod) end
	mod.tEvents = {}
	for _, timer in ipairs(mod.arTimers) do timer:Stop() end
	mod.arTimers = {}
	for _, wnd in ipairs(mod.arWindows) do
		if wnd:IsValid() then wnd:Destroy() end
	end
	mod.arWindows = {}
end

-- von Optionen und /ns an|aus
function Suite:SetModuleEnabled(strName, bEnabled)
	local mod = self.tModules[strName]
	if not mod then return false end
	self.tEnabled[strName] = bEnabled and true or false
	if bEnabled then mod.strError = nil; mod.bLegacyWarned = nil end
	self:ApplyEnabled()
	return true
end

-----------------------------------------------------------------------------------------------
-- Speichern: eine Datei fuer die ganze Suite je Ebene. Daten ausgeschalteter oder entfernter
-- Module werden unveraendert weitergereicht, damit Ausschalten keine Einstellungen loescht.
-----------------------------------------------------------------------------------------------

function Suite:OnSave(eLevel)
	local tOut = { nVersion = knSaveVersion, tModules = {} }
	for strName, tData in pairs(self.tSaved[eLevel] or {}) do tOut.tModules[strName] = tData end
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if mod.bInitialized and mod.bEnabled and type(mod.OnSave) == "function" then
			local ok, tData = pcall(mod.OnSave, mod, eLevel)
			if ok and tData ~= nil then tOut.tModules[strName] = tData end
		end
	end
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		tOut.tEnabled = self.tEnabled
		tOut.tSettings = { bGroupMenu = self.tSettings.bGroupMenu, arGroups = self.tSettings.arGroups, strLang = self.tSettings.strLangSetting }
	end
	return tOut
end

function Suite:OnRestore(eLevel, tData)
	if type(tData) ~= "table" or tData.nVersion ~= knSaveVersion then return end
	self.tSaved[eLevel] = type(tData.tModules) == "table" and tData.tModules or {}
	-- schon vorher uebernommene Daten alter Einzel-Addons behalten, wenn die Suite selbst noch keine hat
	for strName, tImported in pairs(self.tImported[eLevel] or {}) do
		if self.tSaved[eLevel][strName] == nil then self.tSaved[eLevel][strName] = tImported end
	end
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		if type(tData.tEnabled) == "table" then self.tEnabled = tData.tEnabled end
		if type(tData.tSettings) == "table" then
			self.tSettings.bGroupMenu = tData.tSettings.bGroupMenu ~= false
			if type(tData.tSettings.arGroups) == "table" then self.tSettings.arGroups = tData.tSettings.arGroups end
			local strLang = tData.tSettings.strLang
			if type(strLang) == "string" and (strLang == "auto" or ktStrings[strLang]) then
				self.tSettings.strLangSetting = strLang
				if self.bLoaded then self:ApplyLanguage() end
			end
		end
	end
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if mod.bInitialized and self.tSaved[eLevel][strName] ~= nil then
			self:SafeCall(mod, "OnRestore", eLevel, self.tSaved[eLevel][strName])
		end
	end
	self:ApplyEnabled()
	if self.MenuRefresh then self:MenuRefresh() end
end

-- Uebernahme aus einem alten Einzel-Addon. Dessen letzte Version ("Bruecke") ruft das aus ihrem
-- OnRestore auf: Apollo.GetAddon("NexSuite"):ImportLegacy("NexItemAdd", eLevel, tData).
-- Vorhandene Suite-Daten gewinnen, damit nichts doppelt uebernommen wird.
function Suite:ImportLegacy(strLegacyAddon, eLevel, tData)
	if type(tData) ~= "table" then return false end
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if mod.strLegacyAddon == strLegacyAddon then
			self.tSaved[eLevel] = self.tSaved[eLevel] or {}
			if self.tSaved[eLevel][strName] ~= nil then return false end
			local tNew = tData
			if type(mod.ImportLegacy) == "function" then
				local ok, tConv = pcall(mod.ImportLegacy, mod, eLevel, tData)
				tNew = ok and tConv or nil
			end
			if tNew == nil then return false end
			self.tSaved[eLevel][strName] = tNew
			self.tImported[eLevel] = self.tImported[eLevel] or {}
			self.tImported[eLevel][strName] = tNew
			if mod.bInitialized then self:SafeCall(mod, "OnRestore", eLevel, tNew) end
			if not mod.bImportNoted and self.L then
				mod.bImportNoted = true
				self:Print(string.format(self.L.imported, self:Text(mod.tTitle), strLegacyAddon))
			end
			return true
		end
	end
	return false
end

-----------------------------------------------------------------------------------------------
-- Slash-Befehle
-----------------------------------------------------------------------------------------------

function Suite:FindModule(str)
	str = string.lower(str or "")
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if string.lower(strName) == str or string.lower(self:Text(mod.tTitle)) == str then return mod end
	end
end

function Suite:OnModuleSlash(strCmd, strArgs)
	local mod = self.tModules[self.tSlash[string.lower(strCmd or "")] or ""]
	if not mod then return end
	if not mod.bEnabled then
		self:Print(string.format(self.L.modOff, self:Text(mod.tTitle), mod.strName))
		return
	end
	self:SafeCall(mod, "OnSlash", strCmd, strArgs)
end

function Suite:OnSuiteSlash(strCmd, strArgs)
	local strVerb, strRest = string.match(strArgs or "", "^%s*(%S*)%s*(.-)%s*$")
	strVerb = string.lower(strVerb or "")
	if strVerb == "" then
		self:ToggleOptions()
	elseif strVerb == "on" or strVerb == "an" or strVerb == "off" or strVerb == "aus" then
		local mod = self:FindModule(strRest)
		if not mod then
			self:Print(string.format(self.L.unknown, strRest, self:ModuleNames()))
			return
		end
		local bOn = strVerb == "on" or strVerb == "an"
		self:SetModuleEnabled(mod.strName, bOn)
		if bOn and mod.bEnabled then
			self:Print(string.format(self.L.modOn, self:Text(mod.tTitle)))
		elseif not bOn then
			self:Print(string.format(self.L.modOffNow, self:Text(mod.tTitle)))
		end
	elseif strVerb == "lang" or strVerb == "sprache" or strVerb == "langue" then
		local strArg = string.lower(strRest or "")
		if strArg == "" then
			self:Print(string.format(self.L.langNow, self:LangSummary()))
		elseif self:SetLanguageSetting(strArg) then
			self:Print(string.format(self.L.langNow, self:LangSummary()))
		else
			self:Print(self.L.langUsage)
		end
	elseif strVerb == "list" or strVerb == "liste" then
		local ar = {}
		for _, strName in ipairs(self.arOrder) do
			local strStatus = self:Status(self.tModules[strName])
			local strText = ({ on = self.L.stOn, off = self.L.stOff, legacy = self.L.stLegacy, error = self.L.stError })[strStatus]
			table.insert(ar, strName .. " (" .. strText .. ")")
		end
		self:Print(string.format(self.L.list, table.concat(ar, ", ")))
	else
		self:Print(string.format(self.L.help, kstrVersion))
	end
end

function Suite:OnConfigure()
	self:ToggleOptions(true)
end

-----------------------------------------------------------------------------------------------
-- Eintrag der Suite im Interface-Menue: oeffnet ein kleines Menue mit den Modulen
-----------------------------------------------------------------------------------------------

function Suite:RegisterMenuEntry()
	-- doppelt haelt besser: jetzt (falls das Menue schon da ist) und wenn es fertig geladen meldet
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.L.suite, { kstrMenuEvent, "", "" })
end

function Suite:OnInterfaceMenuListHasLoaded()
	self:MenuInstall()
	self:RegisterMenuEntry()
end

-- Eintraege fuer das Suite-Menue: eingeschaltete Module mit tMenu, dann "Optionen"
function Suite:SuiteMenuItems()
	local ar = {}
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		if mod.bEnabled and mod.tMenu then
			table.insert(ar, { strText = self:Text(mod.tMenu), strIcon = mod.strMenuIcon or "",
				fn = function() Suite:SafeCall(mod, "OnMenu") end })
		end
	end
	table.insert(ar, { strText = self.L.options, strIcon = "", fn = function() Suite:ToggleOptions(true) end })
	return ar
end

function Suite:OnSuiteMenu()
	self:OpenPopup(self.L.suite, self:SuiteMenuItems())
end

-----------------------------------------------------------------------------------------------

Suite:Init()
