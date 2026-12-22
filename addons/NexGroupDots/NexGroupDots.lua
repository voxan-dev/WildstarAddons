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

function Bridge:OnLoad()
	self.bGerman = Apollo.GetString("CRB_Cancel") == "Abbrechen"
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
	if suite == nil then
		Say(self.bGerman
			and "ist jetzt Teil von NexSuite (Modul Gruppenpunkte). Bitte NexSuite installieren, deine Einstellungen werden dann übernommen."
			or "is now part of NexSuite (module Group dots). Please install NexSuite; your settings will be taken over.")
	else
		Say(self.bGerman
			and "Einstellungen an NexSuite übergeben. Der Ordner NexGroupDots kann jetzt gelöscht werden."
			or "settings handed over to NexSuite. The NexGroupDots folder can be deleted now.")
	end
end

Apollo.RegisterAddon(Bridge, false, "", {})
