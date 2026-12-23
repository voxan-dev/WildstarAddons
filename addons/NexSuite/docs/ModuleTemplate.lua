-----------------------------------------------------------------------------------------------
-- Vorlage fuer ein NexSuite-Modul. Kopieren nach Modules/MeinModul.lua, in toc.xml eintragen
-- (nach Core.lua, Menu.lua und Options.lua), Namen und Texte anpassen.
--
-- Vergleich mit einem Einzel-Addon:
--   Einzel-Addon                              NexSuite-Modul
--   local A = {}; function A:new() ...        local M = NexSuite:NewModule("Name", { ... })
--   Apollo.RegisterAddon(self, ...)           (macht der Kern einmal fuer alle)
--   OnLoad + XmlDoc + OnDocLoaded             strXml = "Modules/Name.xml"; OnInitialize/OnEnable
--   Apollo.RegisterEventHandler(ev, fn, self) self:RegisterEvent(ev, fn)
--   ApolloTimer.Create(n, b, fn, self)        self:CreateTimer(n, b, fn)
--   Apollo.LoadForm(self.xmlDoc, f, nil, self) self:LoadForm(f)
--   Apollo.RegisterSlashCommand(...)          arSlash = { ... } -> M:OnSlash(strCmd, strArgs)
--   InterfaceMenuList_NewAddOn                tMenu = { ... }   -> M:OnMenu()
--   OnSave/OnRestore                          gleich; der Kern speichert unter dem Modulnamen
--
-- Wie in C mit einer Struktur voller Funktionszeiger: NewModule gibt eine Tabelle zurueck, an die
-- man die Funktionen haengt; der Kern ruft sie zur passenden Zeit auf. Was das Modul ueber die
-- Hilfen (RegisterEvent, CreateTimer, LoadForm ohne Eltern) anlegt, raeumt der Kern beim
-- Ausschalten selbst weg.
-----------------------------------------------------------------------------------------------

local M = NexSuite:NewModule("Template", {
	tTitle = { de = "Vorlage", en = "Template", fr = "Modèle" },
	tDesc = {
		de = "Zählt Ziele, die du anklickst. /bstpl", en = "Counts the targets you click. /bstpl",
		fr = "Compte les cibles que vous sélectionnez. /bstpl",
	},
	bDefaultEnabled = false,
	-- strXml = "Modules/Template.xml",
	arSlash = { "bstpl" },
	tMenu = { de = "Vorlage", en = "Template", fr = "Modèle" },
	-- strLegacyAddon = "AlterAddonName",
})

-- einmal, nachdem die XML geladen ist; hier Zustand anlegen, der das Ausschalten ueberlebt
function M:OnInitialize()
	self.nCount = 0
end

-- beim Einschalten (auch beim Start, wenn das Modul an ist): Events, Timer, Fenster anlegen
function M:OnEnable()
	self:RegisterEvent("TargetUnitChanged")
end

-- beim Ausschalten: nur eigenes Aufraeumen; Events/Timer/Fenster erledigt der Kern
function M:OnDisable()
end

function M:OnTargetUnitChanged(unitTarget)
	if unitTarget then self.nCount = self.nCount + 1 end
end

function M:OnSlash(strCmd, strArgs)
	self:Print(string.format(self:Text({ de = "%d Ziele angeklickt.", en = "%d targets clicked.", fr = "%d cibles sélectionnées." }), self.nCount))
end

-- Sprache: Die Suite hat EINE Spracheinstellung (/ns lang, Optionen). Texte immer ueber
-- self:Text({ de = ..., en = ..., fr = ... }) holen, dann folgen sie ihr von selbst. Hat das Modul
-- eigene Tabellen oder Fenster, meldet der Kern einen Wechsel hier; neu beschriften nicht vergessen:
-- function M:OnLanguage(strLang)
--   self.L = ktStrings[strLang] or ktStrings.en
--   if self.wndMain then --[[ Texte neu setzen ]] end
-- end

function M:OnMenu()
	self:OnSlash()
end

-- Speichern je Ebene; nil heisst "auf dieser Ebene nichts"
function M:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	return { nCount = self.nCount }
end

function M:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character or type(tData) ~= "table" then return end
	self.nCount = tonumber(tData.nCount) or 0
end

-- nur wenn strLegacyAddon gesetzt ist und das alte Addon ein anderes Speicherformat hatte:
-- function M:ImportLegacy(eLevel, tOld) return { nCount = tOld.count } end
