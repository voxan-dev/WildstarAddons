-----------------------------------------------------------------------------------------------
-- NexGroupDots 2.0.0: Bruecke zur NexSuite
--
-- Die Punkte auf der Minimap sind jetzt das Modul "GroupDots" der NexSuite. Diese letzte Version
-- zeichnet nichts mehr. Sie ist nur noch da, weil der Client die gespeicherten Einstellungen
-- (Groesse, Farben) unter dem Namen NexGroupDots ablegt und nur an ein Addon dieses Namens
-- herausgibt. OnRestore reicht sie an die NexSuite weiter; danach kann der Ordner weg.
--
-- bNexSuiteBridge sagt der Suite: Das ist kein echtes altes Addon, das Modul darf laufen.
-----------------------------------------------------------------------------------------------

require "GameLib"
require "ChatSystemLib"

local Bridge = { bNexSuiteBridge = true, tKeep = {} }

local function Say(strText)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "NexGroupDots: " .. strText, "")
end

local ktText = {
	en = {
		noSuite = "is now part of NexSuite (module Group dots). Please install NexSuite; your settings will be taken over.",
		handedOver = "settings handed over to NexSuite. The NexGroupDots folder can be deleted now.",
	},
	de = {
		noSuite = "ist jetzt Teil von NexSuite (Modul Gruppenpunkte). Bitte NexSuite installieren, deine Einstellungen werden dann übernommen.",
		handedOver = "Einstellungen an NexSuite übergeben. Der Ordner NexGroupDots kann jetzt gelöscht werden.",
	},
	fr = {
		noSuite = "fait désormais partie de NexSuite (module Points de groupe). Veuillez installer NexSuite ; vos réglages seront repris.",
		handedOver = "réglages transmis à NexSuite. Le dossier NexGroupDots peut maintenant être supprimé.",
	},
}

-- Sprache: die der NexSuite (dort per Option einstellbar), sonst die des Clients.
local function Language()
	local suite = Apollo.GetAddon("NexSuite")
	if suite and ktText[suite.strLang] then return suite.strLang end
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 3 then return "fr" elseif nId == 1 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	if ok2 and strCancel == "Annuler" then return "fr" end
	return "en"
end

function Bridge:OnLoad()
	self.timer = ApolloTimer.Create(8.0, false, "OnHint", self)
end

-- Einstellungen weiterreichen und selbst behalten, damit ohne Suite nichts verloren geht
function Bridge:OnRestore(eLevel, tData)
	self.tKeep[eLevel] = tData
	local suite = Apollo.GetAddon("NexSuite")
	if suite and suite.ImportLegacy then
		suite:ImportLegacy("NexGroupDots", eLevel, tData)
	end
end

function Bridge:OnSave(eLevel)
	return self.tKeep[eLevel]
end

function Bridge:OnHint()
	local suite = Apollo.GetAddon("NexSuite")
	local tText = ktText[Language()]
	Say(suite == nil and tText.noSuite or tText.handedOver)
end

Apollo.RegisterAddon(Bridge, false, "", {})
