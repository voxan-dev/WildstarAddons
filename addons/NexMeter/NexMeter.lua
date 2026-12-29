-----------------------------------------------------------------------------------------------
-- NexMeter: Schaden, Heilung, erlittener Schaden und Bedrohung als flache Balken.
--
-- Ein bis acht Fenster mit demselben Aufbau. Am Anfang zeigt Fenster 1 Schaden und Fenster 2 die
-- Bedrohung auf dem eigenen Ziel; der Modus ist in jedem Fenster frei waehlbar (Klick auf den
-- Titel). Der Menue-Knopf (drei Striche) legt Fenster an und entfernt sie.
--
-- Datenquellen (API 16, docs/community/lua-api/api.json im Bezgelor-Repo):
--   * CombatLogDamage / ...MultiHit / ...DamageShields / ...Reflect / ...Transference / ...Heal /
--     ...MultiHeal: Schaden = Leben + Schild + Absorbiert (wie die Kampflog-Seite auf Datacube),
--     Ueberschaden zaehlt nicht. Heilung = nHealAmount, Ueberheilung extra.
--   * CombatLogLifeSteal(unitCaster, nHealthStolen): Heilung durch Lebensraub, ohne Faehigkeit.
--   * TargetThreatListUpdated(unit1, n1, ..., unit5, n5): die Top 5 der Bedrohungsliste des
--     eigenen Ziels; der Server schickt sie nur an Spieler, die den Gegner im Ziel haben.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "GroupLib"
require "Unit"
require "Spell"
require "ChatSystemLib"

local NexMeter = {}

local kstrVersion = "1.3.0"
local knSaveVersion = 2          -- ab 2 steht im Speicher die genaue Fensterliste (davor immer zwei)
local knMaxWindows = 8
local knReportRows = 5               -- Zeilen eines Berichts in den Chat
local knHistory = 10          -- so viele abgeschlossene Kaempfe bleiben gespeichert (nur im Speicher)
local knRowHeight = 19
local knRowGap = 2
local knIdleEnd = 2.0         -- Sekunden ohne Kampfereignis und ohne Kampfstatus -> Kampf vorbei
local knThreatWarn = 0.9      -- ab diesem Anteil vom Aggro-Halter wird der eigene Wert rot
local knMinWidth, knMinHeight = 200, 70
local knRopeMax = 1.1         -- das Zugseil reicht bis 110 % der Aggro
local knLaneHeight = 18       -- eine Bahn im Rennen
local knDotSize = 18
local knGlide = 0.3           -- Anteil des Wegs, den ein Punkt je Animationsschritt (40 ms) zuruecklegt

local ktModes = { "damage", "heal", "taken", "threat" }

-- Klassenfarben (flach, gut unterscheidbar). Schluessel: GameLib.CodeEnumClass-Name.
local ktClassColor = {
	Warrior      = "e05252",
	Engineer     = "f08a2c",
	Esper        = "4f8bf5",
	Medic        = "3dd68c",
	Stalker      = "a66cff",
	Spellslinger = "f5d547",
}
local kstrDefaultColor = "8a96a3"   -- unbekannte Klasse, Gegner, Faehigkeiten anderer
local kstrBarAlpha = "c7"            -- ca. 78 % Deckkraft der Balken

local ktStrings = {
	en = {
		damage = "Damage", heal = "Healing", taken = "Damage taken", threat = "Threat",
		current = "Current fight", total = "Overall", fight = "Fight", ago = "ago",
		noData = "No data yet", noThreat = "Target has no threat list", noTarget = "No target",
		youHaveAggro = "You have aggro", warn = "Careful: %d%% of aggro",
		reset = "Reset all fights", lock = "Lock / unlock this window", close = "Hide (/nm to show again)",
		pickTip = "Choose mode and fight",
		rowTip = "Click: abilities, right-click: back", back = "Right-click: back",
		abilities = "abilities", crit = "crit", hits = "hits", max = "max", overheal = "overheal", lifesteal = "Lifesteal",
		persec = "/s", target = "target",
		viewGraphic = "Graphic", viewList = "List", viewTip = "Now: %s. Click for: %s",
		race = "Race", raceVs = "%s · %d %% health", raceShare = "Share", raceTip = "%s\n%s damage · %d %% of %s\n%s%s",
		ropeTip = "%s\n%s threat · %d %%", tank = "Tank", noEnemy = "No enemy yet",
		help = "NexMeter %s: /nm (show/hide), /nm reset, /nm lock, /nm threat, /nm window [mode], /nm report [n], /nm mode damage|heal|taken|threat, /nm view graphic|list, /nm lang [auto|de|en|fr]",
		reportHead = "NexMeter %s - %s (%s):",
		menu = "NexMeter",
		menuTip = "Menu: new window, view, report, reset", newWindow = "New window", thisWindow = "This window", allWindows = "All windows",
		combatOnly = "Only show in combat", removeWindow = "Remove window", showHidden = "Show hidden windows (%d)",
		lockAll = "Lock all windows", unlockAll = "Unlock all windows", maxWindows = "NexMeter: no more than %d windows",
		langNow = "Language: %s", langUsage = "Usage: /nm lang auto|de|en|fr",
		locked = "Position and size locked", mode = "Mode", whichFight = "Fight", backAll = "« Back to all players",
		reportTo = "Report to chat …", reportHeadMenu = "Report to", party = "Group", instance = "Instance", guild = "Guild", say = "Say", threatHead = "NexMeter %s - %s:",
	},
	de = {
		damage = "Schaden", heal = "Heilung", taken = "Erlittener Schaden", threat = "Bedrohung",
		current = "Aktueller Kampf", total = "Gesamt", fight = "Kampf", ago = "her",
		noData = "Noch keine Daten", noThreat = "Ziel hat keine Bedrohungsliste", noTarget = "Kein Ziel",
		youHaveAggro = "Du hast die Aggro", warn = "Achtung: %d %% der Aggro",
		reset = "Alle Kämpfe löschen", lock = "Dieses Fenster fixieren / lösen", close = "Ausblenden (/nm zeigt es wieder)",
		pickTip = "Modus und Kampf wählen",
		rowTip = "Klick: Fähigkeiten, Rechtsklick: zurück", back = "Rechtsklick: zurück",
		abilities = "Fähigkeiten", crit = "Krit", hits = "Treffer", max = "max", overheal = "Überheilung", lifesteal = "Lebensraub",
		persec = "/s", target = "Ziel",
		viewGraphic = "Grafik", viewList = "Liste", viewTip = "Jetzt: %s. Klick für: %s",
		race = "Rennen", raceVs = "%s · %d %% Leben", raceShare = "Anteil", raceTip = "%s\n%s Schaden · %d %% von %s\n%s%s",
		ropeTip = "%s\n%s Bedrohung · %d %%", tank = "Tank", noEnemy = "Noch kein Gegner",
		help = "NexMeter %s: /nm (zeigen/verbergen), /nm reset, /nm lock, /nm threat, /nm fenster [modus], /nm melden [n], /nm modus schaden|heilung|erlitten|bedrohung, /nm ansicht grafik|liste, /nm lang [auto|de|en|fr]",
		reportHead = "NexMeter %s - %s (%s):",
		menu = "NexMeter",
		menuTip = "Menü: neues Fenster, Ansicht, Bericht, Zurücksetzen", newWindow = "Neues Fenster", thisWindow = "Dieses Fenster", allWindows = "Alle Fenster",
		combatOnly = "Nur im Kampf zeigen", removeWindow = "Fenster entfernen", showHidden = "Ausgeblendete zeigen (%d)",
		lockAll = "Alle Fenster fixieren", unlockAll = "Alle Fenster lösen", maxWindows = "NexMeter: höchstens %d Fenster",
		langNow = "Sprache: %s", langUsage = "Verwendung: /nm lang auto|de|en|fr",
		locked = "Position und Größe fixiert", mode = "Modus", whichFight = "Kampf", backAll = "« Zurück zu allen Spielern",
		reportTo = "Bericht in den Chat …", reportHeadMenu = "Bericht an", party = "Gruppe", instance = "Instanz", guild = "Gilde", say = "Sagen", threatHead = "NexMeter %s - %s:",
	},
	fr = {
		damage = "Dégâts", heal = "Soins", taken = "Dégâts subis", threat = "Menace",
		current = "Combat actuel", total = "Total", fight = "Combat", ago = "il y a",
		noData = "Pas encore de données", noThreat = "La cible n'a pas de liste de menace", noTarget = "Aucune cible",
		youHaveAggro = "Vous avez l'aggro", warn = "Attention : %d %% de l'aggro",
		reset = "Effacer tous les combats", lock = "Verrouiller / déverrouiller cette fenêtre", close = "Masquer (/nm pour réafficher)",
		pickTip = "Choisir le mode et le combat",
		rowTip = "Clic : capacités, clic droit : retour", back = "Clic droit : retour",
		abilities = "capacités", crit = "crit.", hits = "coups", max = "max", overheal = "surplus de soins", lifesteal = "Vol de vie",
		persec = "/s", target = "cible",
		viewGraphic = "Graphique", viewList = "Liste", viewTip = "Actuel : %s. Clic pour : %s",
		race = "Course", raceVs = "%s · %d %% de vie", raceShare = "Part", raceTip = "%s\n%s dégâts · %d %% de %s\n%s%s",
		ropeTip = "%s\n%s menace · %d %%", tank = "Tank", noEnemy = "Pas encore d'ennemi",
		help = "NexMeter %s : /nm (afficher/masquer), /nm reset, /nm lock, /nm threat, /nm fenetre [mode], /nm report [n], /nm mode degats|soins|subis|menace, /nm vue graphique|liste, /nm lang [auto|de|en|fr]",
		reportHead = "NexMeter %s - %s (%s) :",
		menu = "NexMeter",
		menuTip = "Menu : nouvelle fenêtre, vue, rapport, remise à zéro", newWindow = "Nouvelle fenêtre", thisWindow = "Cette fenêtre", allWindows = "Toutes les fenêtres",
		combatOnly = "Afficher seulement en combat", removeWindow = "Supprimer la fenêtre", showHidden = "Afficher les masquées (%d)",
		lockAll = "Verrouiller toutes les fenêtres", unlockAll = "Déverrouiller toutes les fenêtres", maxWindows = "NexMeter : %d fenêtres au maximum",
		langNow = "Langue : %s", langUsage = "Utilisation : /nm lang auto|de|en|fr",
		locked = "Position et taille verrouillées", mode = "Mode", whichFight = "Combat", backAll = "« Retour à tous les joueurs",
		reportTo = "Rapport dans le chat …", reportHeadMenu = "Rapport à", party = "Groupe", instance = "Instance", guild = "Guilde", say = "Dire", threatHead = "NexMeter %s - %s :",
	},
}

local ktModeAlias = {
	damage = "damage", schaden = "damage", dmg = "damage",
	heal = "heal", heilung = "heal", heals = "heal",
	taken = "taken", erlitten = "taken", subis = "taken",
	threat = "threat", bedrohung = "threat", aggro = "threat", menace = "threat",
	degats = "damage", ["dégâts"] = "damage", soins = "heal",
}

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 3 then return "fr" elseif nId == 1 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	if ok2 and strCancel == "Annuler" then return "fr" end
	return "en"
end

-- Sprache aufloesen: "auto" = Client-Sprache, sonst de/en/fr.
local function ResolveLanguage(strSetting)
	if strSetting ~= nil and strSetting ~= "auto" and ktStrings[strSetting] then return strSetting end
	return DetectLanguage()
end

local function Now()
	return GameLib.GetGameTime()
end

-----------------------------------------------------------------------------------------------
-- Zahlen und Texte
-----------------------------------------------------------------------------------------------

-- 1234 -> "1,2k", 1820000 -> "1,82M" (deutsches Komma, wie im Rest der Nex-Addons)
local function Short(n)
	n = n or 0
	local strOut
	if n >= 1e6 then
		strOut = string.format("%.2fM", n / 1e6)
	elseif n >= 1e4 then
		strOut = string.format("%.0fk", n / 1e3)
	elseif n >= 1e3 then
		strOut = string.format("%.1fk", n / 1e3)
	else
		strOut = string.format("%d", math.floor(n + 0.5))
	end
	return (strOut:gsub("%.", ","))
end

local function Clock(nSeconds)
	nSeconds = math.max(0, math.floor(nSeconds or 0))
	return string.format("%d:%02d", math.floor(nSeconds / 60), nSeconds % 60)
end

local function EscapeXml(str)
	return (tostring(str):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub("\"", "&quot;"))
end

local function SpellName(spl)
	if spl == nil then return "?" end
	local ok, str = pcall(spl.GetName, spl)
	if ok and str and str ~= "" then return str end
	return "?"
end

local function UnitName(unit)
	if unit == nil then return "?" end
	local ok, str = pcall(unit.GetName, unit)
	if ok and str and str ~= "" then return str end
	return "?"
end

local function ClassKey(unit)
	if unit == nil or GameLib.CodeEnumClass == nil then return nil end
	local ok, eClass = pcall(unit.GetClassId, unit)
	if not ok or eClass == nil then return nil end
	for strKey, eValue in pairs(GameLib.CodeEnumClass) do
		if eValue == eClass then return strKey end
	end
	return nil
end

-----------------------------------------------------------------------------------------------
-- Wer gehoert zu "uns": ich selbst und meine Gruppe (Spieler). Begleiter zaehlen zum Besitzer.
-----------------------------------------------------------------------------------------------

local function IsOurs(unit)
	if unit == nil then return false end
	local okC, bChar = pcall(unit.IsACharacter, unit)
	if not okC or not bChar then return false end
	local okMe, bMe = pcall(unit.IsThePlayer, unit)
	if okMe and bMe then return true end
	local okG, bGroup = pcall(unit.IsInYourGroup, unit)
	return okG and bGroup or false
end

-- Der Spieler hinter einem Ereignis: der Wirker selbst oder der Besitzer seines Begleiters.
local function Owner(unit, unitOwner)
	if unitOwner ~= nil and IsOurs(unitOwner) then return unitOwner end
	if IsOurs(unit) then return unit end
	return nil
end

-----------------------------------------------------------------------------------------------
-- Kampfdaten
--   tFight = { nStart, nEnd, nLast, strEnemy, tEnemies = {Name -> Schaden}, tActors = {Name -> tActor} }
--   tActor = { strName, strClass, bMe, damage, heal, overheal, taken, tSpells = { damage = {}, heal = {}, taken = {} } }
--   tSpell = { strName, nTotal, nHits, nCrits, nMax, nOverheal }
-----------------------------------------------------------------------------------------------

local function NewFight(nNow)
	return { nStart = nNow, nEnd = nil, nLast = nNow, tActors = {}, tEnemies = {}, tEnemyUnits = {}, strEnemy = nil }
end

-- Kampfdauer in Sekunden (mindestens 1, damit "pro Sekunde" nie durch 0 teilt).
-- Gesamt: Summe der abgeschlossenen Kampfzeiten plus die des laufenden Kampfs (tRunning).
local function FightDuration(tFight, nNow, tRunning)
	if tFight == nil then return 0 end
	if tFight.nDuration then
		local nRunning = tRunning and (nNow - tRunning.nStart) or 0
		return math.max(1, tFight.nDuration + nRunning)
	end
	local nEnd = tFight.nEnd or nNow
	return math.max(1, nEnd - tFight.nStart)
end

local function GetActor(tFight, unit)
	local strName = UnitName(unit)
	local tActor = tFight.tActors[strName]
	if tActor == nil then
		local okMe, bMe = pcall(unit.IsThePlayer, unit)
		tActor = {
			strName = strName, strClass = ClassKey(unit), bMe = okMe and bMe or false,
			damage = 0, heal = 0, overheal = 0, taken = 0,
			tSpells = { damage = {}, heal = {}, taken = {} }, tByEnemy = {},
		}
		tFight.tActors[strName] = tActor
	elseif tActor.strClass == nil then
		tActor.strClass = ClassKey(unit)
	end
	return tActor
end

local function AddSpell(tActor, strMode, strSpell, nAmount, bCrit, nOverheal)
	local tList = tActor.tSpells[strMode]
	local tSpell = tList[strSpell]
	if tSpell == nil then
		tSpell = { strName = strSpell, nTotal = 0, nHits = 0, nCrits = 0, nMax = 0, nOverheal = 0 }
		tList[strSpell] = tSpell
	end
	tSpell.nTotal = tSpell.nTotal + nAmount
	tSpell.nHits = tSpell.nHits + 1
	if bCrit then tSpell.nCrits = tSpell.nCrits + 1 end
	if nAmount > tSpell.nMax then tSpell.nMax = nAmount end
	tSpell.nOverheal = tSpell.nOverheal + (nOverheal or 0)
end

-----------------------------------------------------------------------------------------------
-- Initialisierung
-----------------------------------------------------------------------------------------------

function NexMeter:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tFights = {}            -- abgeschlossene Kaempfe, neuester zuerst
	o.tCurrent = nil          -- laufender Kampf
	o.tTotal = nil            -- Gesamt seit dem letzten Zuruecksetzen
	o.tThreat = { strTarget = nil, tList = {} }
	o.tWindows = {}
	o.tSettings = {
		strLangSetting = "auto",   -- "auto" | "de" | "en" | "fr"
		tWindows = {
			{ strMode = "damage", nSegment = 0, bShown = true, bGraphic = false, tOffsets = { 40, 300, 340, 440 } },
			{ strMode = "threat", nSegment = 0, bShown = true, bGraphic = true, bAutoHide = true, tOffsets = { 40, 450, 340, 540 } },
		},
	}
	return o
end

function NexMeter:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function NexMeter:OnLoad()
	self:ApplyLanguage()
	Apollo.LoadSprites("NexMeterSprites.xml", "NexMeter")
	self.xmlDoc = XmlDoc.CreateFromFile("NexMeter.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexMeter:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end

	self:SyncWindows()

	Apollo.RegisterEventHandler("CombatLogDamage", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogMultiHit", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogDamageShields", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogMultiHitShields", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogReflect", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogTransference", "OnCombatLogTransference", self)
	Apollo.RegisterEventHandler("CombatLogHeal", "OnCombatLogHeal", self)
	Apollo.RegisterEventHandler("CombatLogMultiHeal", "OnCombatLogHeal", self)
	Apollo.RegisterEventHandler("CombatLogLifeSteal", "OnCombatLogLifeSteal", self)
	Apollo.RegisterEventHandler("TargetThreatListUpdated", "OnTargetThreatListUpdated", self)
	Apollo.RegisterEventHandler("TargetUnitChanged", "OnTargetUnitChanged", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("NexMeter_Toggle", "OnToggle", self)

	Apollo.RegisterSlashCommand("nm", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("nexmeter", "OnSlashCommand", self)

	self.timer = ApolloTimer.Create(0.5, true, "OnTimer", self)
	self.timerGlide = ApolloTimer.Create(0.04, true, "OnGlideTimer", self)
	self:ApplySettings()
	self:RefreshAll()
end

function NexMeter:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.L.menu, { "NexMeter_Toggle", "", "" })
end

-- Feste Texte und Tooltips eines Fensters setzen (auch beim Sprachwechsel).
function NexMeter:LabelWindow(wnd)
	local L = self.L
	wnd:FindChild("BtnPick"):SetTooltip(L.pickTip)
	wnd:FindChild("BtnMenu"):SetTooltip(L.menuTip)
	wnd:FindChild("BtnLock"):SetTooltip(L.lock)
	wnd:FindChild("BtnClose"):SetTooltip(L.close)
end

-- Sprache aus Einstellung/Client bestimmen und alles neu beschriften.
function NexMeter:GetStrings() return ktStrings end

function NexMeter:ApplyLanguage()
	self.strLang = ResolveLanguage(self.tSettings.strLangSetting)
	self.L = ktStrings[self.strLang] or ktStrings.en
	if self.tWindows then
		for _, tWindow in pairs(self.tWindows) do
			if tWindow.wnd then self:LabelWindow(tWindow.wnd) end
		end
		if self.timer then self:RefreshAll() end
	end
end

function NexMeter:CreateWindow(nIndex)
	local wnd = Apollo.LoadForm(self.xmlDoc, "BMWindow", nil, self)
	wnd:SetSizingMinimum(knMinWidth, knMinHeight)
	self:LabelWindow(wnd)
	local wndCanvas = Apollo.LoadForm(self.xmlDoc, "BMCanvas", wnd:FindChild("List"), self)
	self.tWindows[nIndex] = {
		wnd = wnd, tRows = {}, strDetail = nil,
		tCanvas = { wnd = wndCanvas, tRects = {}, nRects = 0, tTexts = {}, nTexts = 0, tDots = {} },
	}
	self:NumberWindow(nIndex)
end

-- Die Fensternummer steht in den Daten der Knoepfe; nach dem Entfernen eines Fensters neu vergeben.
function NexMeter:NumberWindow(nIndex)
	local wnd = self.tWindows[nIndex].wnd
	wnd:SetData(nIndex)
	for _, strChild in ipairs({ "BtnPick", "BtnView", "BtnMenu", "BtnLock", "BtnClose", "List" }) do
		wnd:FindChild(strChild):SetData(nIndex)
	end
end

-- Genau so viele Fenster bauen, wie in den Einstellungen stehen.
function NexMeter:SyncWindows()
	self:CloseMenu()
	while #self.tWindows > #self.tSettings.tWindows do
		table.remove(self.tWindows).wnd:Destroy()
	end
	for nIndex = #self.tWindows + 1, #self.tSettings.tWindows do
		self:CreateWindow(nIndex)
	end
end

-- Neues Fenster, leicht versetzt neben Fenster nFrom und gleich gross. false: Hoechstzahl erreicht.
function NexMeter:AddWindow(strMode, nFrom)
	if #self.tSettings.tWindows >= knMaxWindows then
		ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, string.format(self.L.maxWindows, knMaxWindows), "")
		return false
	end
	self:StoreOffsets()
	local o = (self.tSettings.tWindows[nFrom or 0] or self.tSettings.tWindows[1]).tOffsets
	local nX, nY = o[1], o[2]
	-- nicht genau auf ein vorhandenes Fenster legen
	local bTaken = true
	while bTaken do
		nX, nY = nX + 26, nY + 26
		bTaken = false
		for _, tWin in ipairs(self.tSettings.tWindows) do
			if math.abs(tWin.tOffsets[1] - nX) < 10 and math.abs(tWin.tOffsets[2] - nY) < 10 then bTaken = true end
		end
	end
	table.insert(self.tSettings.tWindows, {
		strMode = strMode, nSegment = 0, bShown = true, bGraphic = (strMode == "threat"), bAutoHide = false,
		tOffsets = { nX, nY, nX + o[3] - o[1], nY + o[4] - o[2] },
	})
	self:SyncWindows()
	self:ApplySettings()
	self:RefreshAll()
	return true
end

-- Ein Fenster samt Einstellungen entfernen; das letzte bleibt immer.
function NexMeter:RemoveWindow(nIndex)
	if #self.tSettings.tWindows <= 1 or self.tWindows[nIndex] == nil then return end
	self:StoreOffsets()
	table.remove(self.tSettings.tWindows, nIndex)
	table.remove(self.tWindows, nIndex).wnd:Destroy()
	for nAt = nIndex, #self.tWindows do self:NumberWindow(nAt) end
	self:RefreshAll()
end

-----------------------------------------------------------------------------------------------
-- Speichern (Charakter: Fensterlage, Modus, Sperre)
-----------------------------------------------------------------------------------------------

function NexMeter:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	self:StoreOffsets()
	local tOut = { nVersion = knSaveVersion, strLang = self.tSettings.strLangSetting, tWindows = {} }
	for nIndex, tWin in ipairs(self.tSettings.tWindows) do
		tOut.tWindows[nIndex] = {
			strMode = tWin.strMode, bShown = tWin.bShown, bAutoHide = tWin.bAutoHide, bGraphic = tWin.bGraphic, bLocked = tWin.bLocked and true or false,
			tOffsets = { tWin.tOffsets[1], tWin.tOffsets[2], tWin.tOffsets[3], tWin.tOffsets[4] },
		}
	end
	return tOut
end

function NexMeter:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character or type(tData) ~= "table" then return end
	if type(tData.strLang) == "string" and (tData.strLang == "auto" or ktStrings[tData.strLang]) then
		self.tSettings.strLangSetting = tData.strLang
	end
	if type(tData.tWindows) == "table" then
		if (tonumber(tData.nVersion) or 1) >= 2 and #tData.tWindows >= 1 then
			local nCount = math.min(#tData.tWindows, knMaxWindows)
			while #self.tSettings.tWindows > nCount do table.remove(self.tSettings.tWindows) end
			while #self.tSettings.tWindows < nCount do
				local nShift = 26 * #self.tSettings.tWindows
				table.insert(self.tSettings.tWindows, {
					strMode = "damage", nSegment = 0, bShown = true, bGraphic = false, bAutoHide = false,
					tOffsets = { 40 + nShift, 300 + nShift, 340 + nShift, 440 + nShift },
				})
			end
		end
		for nIndex, tSaved in ipairs(tData.tWindows) do
			local tWin = self.tSettings.tWindows[nIndex]
			if tWin and type(tSaved) == "table" then
				if ktModeAlias[tSaved.strMode or ""] then tWin.strMode = ktModeAlias[tSaved.strMode] end
				if tSaved.bShown ~= nil then tWin.bShown = tSaved.bShown and true or false end
				if tSaved.bAutoHide ~= nil then tWin.bAutoHide = tSaved.bAutoHide and true or false end
				if tSaved.bGraphic ~= nil then tWin.bGraphic = tSaved.bGraphic and true or false end
				if tSaved.bLocked ~= nil then tWin.bLocked = tSaved.bLocked and true or false end
				if type(tSaved.tOffsets) == "table" and #tSaved.tOffsets == 4 then
					tWin.tOffsets = { tSaved.tOffsets[1], tSaved.tOffsets[2], tSaved.tOffsets[3], tSaved.tOffsets[4] }
				end
			end
		end
	end
	-- bis 1.2.1 gab es nur eine Sperre fuer alle Fenster
	if tData.bLocked ~= nil then
		for _, tWin in ipairs(self.tSettings.tWindows) do tWin.bLocked = tData.bLocked and true or false end
	end
	-- erst die Fensterzahl angleichen: ApplyLanguage zeichnet alle Fenster neu
	if self.tWindows[1] then self:SyncWindows() end
	self:ApplyLanguage()
	if self.tWindows[1] then
		self:ApplySettings()
		self:RefreshAll()
	end
end

function NexMeter:StoreOffsets()
	for nIndex, tWindow in ipairs(self.tWindows) do
		local l, t, r, b = tWindow.wnd:GetAnchorOffsets()
		self.tSettings.tWindows[nIndex].tOffsets = { l, t, r, b }
	end
end

function NexMeter:ApplySettings()
	for nIndex, tWindow in ipairs(self.tWindows) do
		local tWin = self.tSettings.tWindows[nIndex]
		local o = tWin.tOffsets
		tWindow.wnd:SetAnchorOffsets(o[1], o[2], o[3], o[4])
		tWindow.wnd:SetStyle("Moveable", not tWin.bLocked)
		tWindow.wnd:SetStyle("Sizable", not tWin.bLocked)
		tWindow.wnd:FindChild("BtnLock"):SetBGColor(tWin.bLocked and "ffe8ecef" or "ff5a6570")
	end
end

function NexMeter:OnWindowMove(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:StoreOffsets()
end

-----------------------------------------------------------------------------------------------
-- Kampfereignisse
-----------------------------------------------------------------------------------------------

-- Laufenden Kampf holen; bStart: notfalls einen neuen beginnen.
function NexMeter:Fight(bStart)
	local nNow = Now()
	if self.tCurrent == nil then
		if not bStart then return nil end
		self.tCurrent = NewFight(nNow)
		if self.tTotal == nil then
			self.tTotal = NewFight(nNow)
			self.tTotal.nDuration = 0
		end
	end
	self.tCurrent.nLast = nNow
	return self.tCurrent
end

function NexMeter:Record(strMode, unitActor, strSpell, nAmount, bCrit, nOverheal, unitEnemy)
	for _, tFight in ipairs({ self.tCurrent, self.tTotal }) do
		local tActor = GetActor(tFight, unitActor)
		tActor[strMode] = tActor[strMode] + nAmount
		if nOverheal then tActor.overheal = tActor.overheal + nOverheal end
		AddSpell(tActor, strMode, strSpell, nAmount, bCrit, nOverheal)
		if unitEnemy ~= nil and strMode == "damage" then
			local strEnemy = UnitName(unitEnemy)
			tFight.tEnemies[strEnemy] = (tFight.tEnemies[strEnemy] or 0) + nAmount
			tActor.tByEnemy[strEnemy] = (tActor.tByEnemy[strEnemy] or 0) + nAmount
			if tFight ~= self.tTotal then tFight.tEnemyUnits[strEnemy] = unitEnemy end
		end
	end
	self.bDirty = true
end

local function DamageAmount(t)
	-- Leben + Schild + Absorbiert; der Client nennt das Feld nAbsorption (die Doku schreibt nAbsorbtion)
	return (t.nDamageAmount or 0) + (t.nShield or 0) + (t.nAbsorption or t.nAbsorbtion or 0)
end

local function IsCrit(t)
	return GameLib.CodeEnumCombatResult ~= nil and t.eCombatResult == GameLib.CodeEnumCombatResult.Critical
end

function NexMeter:OnCombatLogDamage(t)
	if type(t) ~= "table" or t.unitTarget == nil then return end
	local nAmount = DamageAmount(t)
	if nAmount <= 0 then return end

	local unitSource = Owner(t.unitCaster, t.unitCasterOwner)
	local unitVictim = Owner(t.unitTarget, t.unitTargetOwner)
	local bCrit = IsCrit(t)

	if unitSource ~= nil and unitVictim == nil then
		-- wir treffen einen Gegner
		self:Fight(true)
		self:Record("damage", unitSource, SpellName(t.splCallingSpell), nAmount, bCrit, nil, t.unitTarget)
	elseif unitVictim ~= nil and unitSource == nil then
		-- ein Gegner trifft einen von uns (Begleiter: Schaden zaehlt fuer den Besitzer)
		self:Fight(true)
		local strSpell = SpellName(t.splCallingSpell)
		if t.unitCaster ~= nil then
			strSpell = strSpell .. " (" .. UnitName(t.unitCaster) .. ")"
		end
		self:Record("taken", unitVictim, strSpell, nAmount, bCrit, nil, nil)
	end
	-- Schaden innerhalb der Gruppe (z. B. Selbstschaden) zaehlt weder als Schaden noch als erlitten
end

function NexMeter:OnCombatLogTransference(t)
	if type(t) ~= "table" then return end
	self:OnCombatLogDamage(t)
	if type(t.tHealData) == "table" then
		for _, tHeal in ipairs(t.tHealData) do
			self:RecordHeal(t, tHeal)
		end
	end
end

function NexMeter:OnCombatLogHeal(t)
	if type(t) ~= "table" then return end
	self:RecordHeal(t, t)
end

function NexMeter:RecordHeal(t, tHeal)
	local unitSource = Owner(t.unitCaster, t.unitCasterOwner)
	if unitSource == nil then return end
	local nAmount = tHeal.nHealAmount or 0
	local nOverheal = tHeal.nOverheal or 0
	if nAmount <= 0 and nOverheal <= 0 then return end
	-- Heilung beginnt keinen Kampf (sonst wuerde jedes Hochheilen nach dem Kampf einen neuen anlegen)
	if self:Fight(false) == nil then return end
	self:Record("heal", unitSource, SpellName(t.splCallingSpell), nAmount, IsCrit(tHeal), nOverheal, nil)
end

-- Lebensraub: das Ereignis nennt nur Einheit und vollen Anteil, auch bei vollem Leben. Der Server
-- schickt es vor dem neuen Lebenswert, also ist fehlendes Leben = wirksame Heilung, Rest Ueberheilung.
function NexMeter:OnCombatLogLifeSteal(t)
	if type(t) ~= "table" then return end
	local unitSource = Owner(t.unitCaster, t.unitCasterOwner)
	local nStolen = t.nHealthStolen or 0
	if unitSource == nil or nStolen <= 0 then return end
	if self:Fight(false) == nil then return end
	local nAmount = nStolen
	local okMax, nMax = pcall(t.unitCaster.GetMaxHealth, t.unitCaster)
	local okHp, nHp = pcall(t.unitCaster.GetHealth, t.unitCaster)
	if okMax and okHp and type(nMax) == "number" and type(nHp) == "number" and nMax > 0 then
		nAmount = math.min(nStolen, math.max(0, nMax - nHp))
	end
	self:Record("heal", unitSource, self.L.lifesteal, nAmount, false, nStolen - nAmount, nil)
end

-- Kampfende: niemand von uns ist mehr im Kampf und seit knIdleEnd Sekunden kam nichts mehr.
function NexMeter:AnyoneInCombat()
	local unitMe = GameLib.GetPlayerUnit()
	if unitMe ~= nil and unitMe:IsInCombat() then return true end
	local nMembers = GroupLib.GetMemberCount and GroupLib.GetMemberCount() or 0
	for nIndex = 1, nMembers do
		local unitMember = GroupLib.GetUnitForGroupMember(nIndex)
		if unitMember ~= nil and unitMember:IsInCombat() then return true end
	end
	return false
end

function NexMeter:EndFight()
	local tFight = self.tCurrent
	if tFight == nil then return end
	tFight.nEnd = tFight.nLast
	self:UpdateBoss(tFight)
	tFight.tEnemyUnits = {}   -- Einheiten nicht ueber den Kampf hinaus festhalten
	if self.tTotal then
		self.tTotal.nDuration = self.tTotal.nDuration + FightDuration(tFight, tFight.nEnd)
	end
	table.insert(self.tFights, 1, tFight)
	while #self.tFights > knHistory do table.remove(self.tFights) end
	self.tCurrent = nil
	self.bDirty = true
end

-- Der Hauptgegner eines Kampfs (meister Schaden von uns) und sein Leben, fuer das Rennen.
function NexMeter:UpdateBoss(tFight)
	local nBest = -1
	for strEnemy, nDamage in pairs(tFight.tEnemies) do
		if nDamage > nBest then nBest, tFight.strEnemy = nDamage, strEnemy end
	end
	local unitBoss = tFight.strEnemy and tFight.tEnemyUnits[tFight.strEnemy]
	if unitBoss ~= nil then
		local okMax, nMax = pcall(unitBoss.GetMaxHealth, unitBoss)
		local okHp, nHp = pcall(unitBoss.GetHealth, unitBoss)
		if okMax and type(nMax) == "number" and nMax > 0 then
			tFight.nBossMax = nMax
			if okHp and type(nHp) == "number" then tFight.nBossHealth = math.max(0, nHp) end
		end
	end
end

function NexMeter:OnTimer()
	if self.tCurrent ~= nil then self:UpdateBoss(self.tCurrent) end
	if self.tCurrent ~= nil and Now() - self.tCurrent.nLast >= knIdleEnd and not self:AnyoneInCombat() then
		self:EndFight()
	end
	-- im Kampf laufen Zeit und "pro Sekunde" weiter, also immer neu zeichnen
	if self.bDirty or self.tCurrent ~= nil then
		self.bDirty = false
		self:RefreshAll()
	else
		self:RefreshVisibility()
	end
end

function NexMeter:Reset()
	self.tFights = {}
	self.tCurrent = nil
	self.tTotal = nil
	for _, tWindow in ipairs(self.tWindows) do tWindow.strDetail = nil end
	for _, tWin in ipairs(self.tSettings.tWindows) do tWin.nSegment = 0 end
	self:RefreshAll()
end

-----------------------------------------------------------------------------------------------
-- Bedrohung
-----------------------------------------------------------------------------------------------

function NexMeter:OnTargetThreatListUpdated(...)
	local tArgs = { ... }
	local tList = {}
	for nIndex = 1, 9, 2 do
		local unit, nThreat = tArgs[nIndex], tArgs[nIndex + 1]
		if unit ~= nil and nThreat ~= nil then
			local okMe, bMe = pcall(unit.IsThePlayer, unit)
			table.insert(tList, {
				strName = UnitName(unit), strClass = ClassKey(unit), bMe = okMe and bMe or false, nThreat = nThreat,
			})
		end
	end
	table.sort(tList, function(a, b) return a.nThreat > b.nThreat end)
	local unitTarget = GameLib.GetTargetUnit()
	self.tThreat = { strTarget = unitTarget and UnitName(unitTarget) or nil, tList = tList, nTime = Now() }
	self.bDirty = true
end

function NexMeter:OnTargetUnitChanged(unitTarget)
	-- die Liste gehoert zum alten Ziel; das neue schickt der Server, sobald es kaempft
	self.tThreat = { strTarget = unitTarget and UnitName(unitTarget) or nil, tList = {}, nTime = Now() }
	self.bDirty = true
end

-----------------------------------------------------------------------------------------------
-- Anzeige
-----------------------------------------------------------------------------------------------

-- Der Kampf, den ein Fenster zeigt. nSegment: 0 = aktueller (oder zuletzt beendeter), -1 = Gesamt,
-- 1..n = abgeschlossene Kaempfe (1 = neuester).
function NexMeter:SegmentFight(nSegment)
	if nSegment == -1 then return self.tTotal end
	if nSegment == 0 then return self.tCurrent or self.tFights[1] end
	return self.tFights[nSegment]
end

function NexMeter:SegmentLabel(nSegment)
	local L = self.L
	if nSegment == -1 then return L.total end
	if nSegment == 0 then
		local tFight = self:SegmentFight(0)
		if tFight and tFight.strEnemy and self.tCurrent == nil then
			return L.current .. ": " .. tFight.strEnemy
		end
		return L.current
	end
	local tFight = self.tFights[nSegment]
	local strEnemy = tFight and tFight.strEnemy or "?"
	return string.format("%s %d: %s", L.fight, nSegment, strEnemy)
end

local function ColorFor(strClass)
	return ktClassColor[strClass or ""] or kstrDefaultColor
end

-- Zeilen fuer den Modus bauen: { strName, strColor, nValue, nFraction, strRight, strTooltip, bMe, strKey }
function NexMeter:BuildRows(nIndex)
	local L = self.L
	local tWin = self.tSettings.tWindows[nIndex]
	local tWindow = self.tWindows[nIndex]
	local strMode = tWin.strMode
	local tRows = {}

	if strMode == "threat" then
		local tList = self.tThreat.tList
		local nTop = tList[1] and tList[1].nThreat or 0
		for nRank, tEntry in ipairs(tList) do
			local nPercent = nTop > 0 and math.floor(tEntry.nThreat / nTop * 100 + 0.5) or 0
			local strPct = nPercent .. "%"
			if tEntry.bMe and nRank > 1 and tEntry.nThreat >= nTop * knThreatWarn then
				strPct = "<T TextColor=\"ffff6b5e\">" .. strPct .. "</T>"
			end
			table.insert(tRows, {
				strName = nRank .. ". " .. tEntry.strName .. (nRank == 1 and (" (" .. L.target .. ")") or ""),
				strColor = ColorFor(tEntry.strClass), nFraction = nTop > 0 and tEntry.nThreat / nTop or 0,
				strValue = Short(tEntry.nThreat), strSub = strPct, bMe = tEntry.bMe,
			})
		end
		return tRows
	end

	local tFight = self:SegmentFight(tWin.nSegment)
	if tFight == nil then return tRows end
	local nDuration = FightDuration(tFight, Now(), self.tCurrent)

	if tWindow.strDetail then
		local tActor = tFight.tActors[tWindow.strDetail]
		if tActor == nil then
			tWindow.strDetail = nil
		else
			local tSpells = {}
			local nSum = 0
			for _, tSpell in pairs(tActor.tSpells[strMode] or {}) do
				table.insert(tSpells, tSpell)
				nSum = nSum + tSpell.nTotal
			end
			table.sort(tSpells, function(a, b) return a.nTotal > b.nTotal end)
			local nTop = tSpells[1] and tSpells[1].nTotal or 0
			local strColor = ColorFor(tActor.strClass)
			for _, tSpell in ipairs(tSpells) do
				local nShare = nSum > 0 and math.floor(tSpell.nTotal / nSum * 100 + 0.5) or 0
				local nCrit = tSpell.nHits > 0 and math.floor(tSpell.nCrits / tSpell.nHits * 100 + 0.5) or 0
				local strTip = string.format("%s\n%s %d  ·  %s %d %%  ·  %s %s",
					tSpell.strName, L.hits, tSpell.nHits, L.crit, nCrit, L.max, Short(tSpell.nMax))
				if strMode == "heal" and tSpell.nOverheal > 0 then
					strTip = strTip .. string.format("\n%s %s", L.overheal, Short(tSpell.nOverheal))
				end
				table.insert(tRows, {
					strName = tSpell.strName, strColor = strColor,
					nFraction = nTop > 0 and tSpell.nTotal / nTop or 0,
					strValue = Short(tSpell.nTotal),
					strSub = string.format("%d%% · %d%% %s", nShare, nCrit, L.crit),
					strTooltip = strTip,
				})
			end
			return tRows
		end
	end

	local tActors = {}
	local nSum = 0
	for _, tActor in pairs(tFight.tActors) do
		if tActor[strMode] > 0 then
			table.insert(tActors, tActor)
			nSum = nSum + tActor[strMode]
		end
	end
	table.sort(tActors, function(a, b) return a[strMode] > b[strMode] end)
	local nTop = tActors[1] and tActors[1][strMode] or 0
	for nRank, tActor in ipairs(tActors) do
		local nValue = tActor[strMode]
		local nShare = nSum > 0 and math.floor(nValue / nSum * 100 + 0.5) or 0
		local strTip = nil
		if strMode == "heal" and tActor.overheal > 0 then
			strTip = string.format("%s\n%s %s", tActor.strName, L.overheal, Short(tActor.overheal))
		end
		table.insert(tRows, {
			strName = nRank .. ". " .. tActor.strName, strColor = ColorFor(tActor.strClass),
			nFraction = nTop > 0 and nValue / nTop or 0,
			strValue = Short(nValue),
			strSub = string.format("%s%s · %d%%", Short(nValue / nDuration), L.persec, nShare),
			strTooltip = strTip, bMe = tActor.bMe, strKey = tActor.strName,
		})
	end
	return tRows
end

function NexMeter:RefreshAll()
	for nIndex = 1, #self.tWindows do
		self:RefreshWindow(nIndex)
	end
end

-- Nur Ein-/Ausblenden pruefen (Bedrohungsfenster mit "nur im Kampf").
function NexMeter:RefreshVisibility()
	for nIndex, tWindow in ipairs(self.tWindows) do
		local bShow = self:ShouldShow(nIndex)
		if tWindow.wnd:IsShown() ~= bShow then
			self:RefreshWindow(nIndex)
		end
	end
end

function NexMeter:ShouldShow(nIndex)
	local tWin = self.tSettings.tWindows[nIndex]
	if not tWin.bShown then return false end
	if tWin.strMode == "threat" and tWin.bAutoHide then
		local unitMe = GameLib.GetPlayerUnit()
		return (unitMe ~= nil and unitMe:IsInCombat()) or #self.tThreat.tList > 0
	end
	return true
end

function NexMeter:RefreshWindow(nIndex)
	local L = self.L
	local tWindow = self.tWindows[nIndex]
	local tWin = self.tSettings.tWindows[nIndex]
	local wnd = tWindow.wnd

	local bShow = self:ShouldShow(nIndex)
	if wnd:IsShown() ~= bShow then wnd:Show(bShow, true) end
	if not bShow then return end

	local strMode = tWin.strMode
	local tRows = self:BuildRows(nIndex)

	-- Kopfzeile
	if tWindow.strDetail and strMode ~= "threat" then
		wnd:FindChild("Title"):SetText("« " .. tWindow.strDetail)
		wnd:FindChild("Segment"):SetText("· " .. L.abilities)
	else
		wnd:FindChild("Title"):SetText(L[strMode])
		if strMode == "threat" then
			wnd:FindChild("Segment"):SetText(self.tThreat.strTarget and ("· " .. self.tThreat.strTarget) or "")
		else
			wnd:FindChild("Segment"):SetText("· " .. self:SegmentLabel(tWin.nSegment))
		end
	end
	local nTitleWidth = Apollo.GetTextWidth("CRB_InterfaceMedium_BO", wnd:FindChild("Title"):GetText()) + 14
	local _, nTop, _, nBottom = wnd:FindChild("Title"):GetAnchorOffsets()
	wnd:FindChild("Title"):SetAnchorOffsets(22, nTop, 22 + nTitleWidth, nBottom)
	local _, nSegTop, nSegRight, nSegBottom = wnd:FindChild("Segment"):GetAnchorOffsets()
	wnd:FindChild("Segment"):SetAnchorOffsets(22 + nTitleWidth, nSegTop, nSegRight, nSegBottom)

	-- Grafik (Rennen bzw. Zugseil) oder klassische Liste
	local bCanGraphic = (strMode == "damage" or strMode == "threat") and tWindow.strDetail == nil
	local wndView = wnd:FindChild("BtnView")
	wndView:Show(bCanGraphic, true)
	-- der Knopf nennt die Ansicht, die gerade zu sehen ist; der Tooltip, wohin der Klick fuehrt
	local strNow, strNext = L.viewList, L.viewGraphic
	if tWin.bGraphic then strNow, strNext = strNext, strNow end
	wndView:SetText(strNow)
	wndView:SetTooltip(string.format(L.viewTip, strNow, strNext))
	local bGraphic = bCanGraphic and tWin.bGraphic
	tWindow.tCanvas.wnd:Show(bGraphic, true)
	if bGraphic then
		for nRow = 1, #tWindow.tRows do tWindow.tRows[nRow]:Show(false, true) end
		self:CanvasBegin(tWindow.tCanvas)
		if strMode == "threat" then
			self:DrawRope(tWindow, tWin)
		else
			self:DrawRace(tWindow, tWin)
		end
		self:CanvasEnd(tWindow.tCanvas)
		tRows = {}
	end

	-- Zeilen
	local wndList = wnd:FindChild("List")
	local nCapacity = math.max(0, math.floor((wndList:GetHeight() + knRowGap) / (knRowHeight + knRowGap)))
	local nShown = math.min(#tRows, nCapacity)
	for nRow = 1, nShown do
		local wndRow = tWindow.tRows[nRow]
		if wndRow == nil then
			wndRow = Apollo.LoadForm(self.xmlDoc, "BMRow", wndList, self)
			local nY = (nRow - 1) * (knRowHeight + knRowGap)
			wndRow:SetAnchorOffsets(0, nY, 0, nY + knRowHeight)
			tWindow.tRows[nRow] = wndRow
		end
		self:DrawRow(wndRow, tRows[nRow], nIndex)
	end
	for nRow = nShown + 1, #tWindow.tRows do
		tWindow.tRows[nRow]:Show(false, true)
	end

	-- Fusszeile
	local strLeft, strRight = "", ""
	if strMode == "threat" then
		local tList = self.tThreat.tList
		if #tList == 0 then
			strLeft = self.tThreat.strTarget and L.noThreat or L.noTarget
		else
			for nRank, tEntry in ipairs(tList) do
				if tEntry.bMe then
					if nRank == 1 then
						strLeft = L.youHaveAggro
					elseif tEntry.nThreat >= tList[1].nThreat * knThreatWarn then
						strLeft = string.format(L.warn, math.floor(tEntry.nThreat / tList[1].nThreat * 100 + 0.5))
					end
				end
			end
		end
		wnd:FindChild("FooterLeft"):SetTextColor(strLeft ~= "" and strLeft ~= L.youHaveAggro and #tList > 0 and "ffff6b5e" or "ff7d8893")
	else
		local tFight = self:SegmentFight(tWin.nSegment)
		if tFight == nil then
			strLeft = L.noData
		else
			strLeft = tWindow.strDetail and L.back or self:FooterSum(tFight, strMode)
			strRight = Clock(FightDuration(tFight, Now(), self.tCurrent))
		end
		wnd:FindChild("FooterLeft"):SetTextColor("ff7d8893")
	end
	wnd:FindChild("FooterLeft"):SetText(strLeft)
	wnd:FindChild("FooterRight"):SetText(strRight)
end

-----------------------------------------------------------------------------------------------
-- Zeichenflaeche: flache Rechtecke, Texte und runde Punkte, wiederverwendet je Aktualisierung.
-- Punkte behalten ihren Schluessel (Spielername) und gleiten zur neuen Stelle (OnGlideTimer).
-----------------------------------------------------------------------------------------------

function NexMeter:CanvasBegin(tCanvas)
	tCanvas.nRects, tCanvas.nTexts = 0, 0
	for _, tDot in pairs(tCanvas.tDots) do tDot.bUsed = false end
end

function NexMeter:CanvasEnd(tCanvas)
	for nAt = tCanvas.nRects + 1, #tCanvas.tRects do tCanvas.tRects[nAt]:Show(false, true) end
	for nAt = tCanvas.nTexts + 1, #tCanvas.tTexts do tCanvas.tTexts[nAt]:Show(false, true) end
	for _, tDot in pairs(tCanvas.tDots) do
		if not tDot.bUsed then tDot.wnd:Show(false, true) end
	end
end

function NexMeter:CanvasRect(tCanvas, nX, nY, nW, nH, strColor)
	tCanvas.nRects = tCanvas.nRects + 1
	local wnd = tCanvas.tRects[tCanvas.nRects]
	if wnd == nil then
		wnd = Apollo.LoadForm(self.xmlDoc, "BMRect", tCanvas.wnd, self)
		tCanvas.tRects[tCanvas.nRects] = wnd
	end
	wnd:SetAnchorOffsets(math.floor(nX), math.floor(nY), math.floor(nX + math.max(1, nW)), math.floor(nY + math.max(1, nH)))
	wnd:SetBGColor(strColor)
	wnd:Show(true, true)
	return wnd
end

-- strAlign: "left", "center" oder "right" (Textfeld nW breit)
function NexMeter:CanvasText(tCanvas, nX, nY, nW, strText, strColor, strAlign)
	tCanvas.nTexts = tCanvas.nTexts + 1
	local wnd = tCanvas.tTexts[tCanvas.nTexts]
	if wnd == nil then
		wnd = Apollo.LoadForm(self.xmlDoc, "BMText", tCanvas.wnd, self)
		tCanvas.tTexts[tCanvas.nTexts] = wnd
	end
	wnd:SetAnchorOffsets(math.floor(nX), math.floor(nY), math.floor(nX + nW), math.floor(nY + 14))
	wnd:SetAML(string.format("<P Font=\"CRB_InterfaceSmall\" Align=\"%s\" TextColor=\"%s\">%s</P>",
		strAlign == "right" and "Right" or (strAlign == "center" and "Center" or "Left"), strColor, EscapeXml(strText)))
	wnd:Show(true, true)
	return wnd
end

-- Runder Punkt mit Initialen; nX/nY = Mitte. bRing: heller Ring (die eigene Figur).
function NexMeter:CanvasDot(tCanvas, strKey, nX, nY, strColor, strLabel, bRing, strTooltip)
	local tDot = tCanvas.tDots[strKey]
	if tDot == nil then
		tDot = { wnd = Apollo.LoadForm(self.xmlDoc, "BMDot", tCanvas.wnd, self) }
		tCanvas.tDots[strKey] = tDot
	end
	tDot.bUsed = true
	tDot.nTargetX, tDot.nTargetY = nX, nY
	if tDot.nX == nil or not tDot.wnd:IsShown() then tDot.nX, tDot.nY = nX, nY end
	self:PlaceDot(tDot)
	tDot.wnd:SetBGColor("ff" .. strColor)
	tDot.wnd:FindChild("Ring"):Show(bRing == true, true)
	tDot.wnd:FindChild("Label"):SetText(strLabel)
	tDot.wnd:SetTooltip(strTooltip or "")
	tDot.wnd:Show(true, true)
end

function NexMeter:PlaceDot(tDot)
	local nHalf = knDotSize / 2
	local nX, nY = math.floor(tDot.nX - nHalf + 0.5), math.floor(tDot.nY - nHalf + 0.5)
	tDot.wnd:SetAnchorOffsets(nX, nY, nX + knDotSize, nY + knDotSize)
end

function NexMeter:OnGlideTimer()
	for _, tWindow in ipairs(self.tWindows) do
		if tWindow.tCanvas.wnd:IsShown() then
			for _, tDot in pairs(tWindow.tCanvas.tDots) do
				if tDot.bUsed and tDot.nX ~= nil then
					local nDX, nDY = tDot.nTargetX - tDot.nX, tDot.nTargetY - tDot.nY
					if math.abs(nDX) > 0.5 or math.abs(nDY) > 0.5 then
						tDot.nX, tDot.nY = tDot.nX + nDX * knGlide, tDot.nY + nDY * knGlide
						self:PlaceDot(tDot)
					end
				end
			end
		end
	end
end

-- Zwei Zeichen fuer den Punkt, UTF-8-sicher ("Ölaf" -> "ÖL").
local function Initials(strName)
	local tChars = {}
	for strChar in tostring(strName):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if strChar:match("%S") then table.insert(tChars, strChar) end
		if #tChars == 2 then break end
	end
	return (table.concat(tChars):upper())
end

-- C · Zugseil: der Spieler mit Aggro steht fest bei 100 %, alle anderen als Punkte davor.
function NexMeter:DrawRope(tWindow, tWin)
	local L = self.L
	local tCanvas = tWindow.tCanvas
	local nW = tCanvas.wnd:GetWidth()
	local nLeft, nRight = 14, nW - 14
	local function X(nFraction) return nLeft + (nRight - nLeft) * math.min(nFraction, knRopeMax) / knRopeMax end
	local nY = 14

	local tList = self.tThreat.tList
	if #tList == 0 then
		self:CanvasText(tCanvas, 4, nY - 7, nW - 8, self.tThreat.strTarget and L.noThreat or L.noTarget, "ff7d8893", "center")
		return
	end
	self:CanvasRect(tCanvas, X(knThreatWarn), nY - 10, X(knRopeMax) - X(knThreatWarn), 20, "38e05252")
	self:CanvasRect(tCanvas, nLeft, nY - 1, nRight - nLeft, 2, "ff55606b")
	self:CanvasRect(tCanvas, X(1) - 1, nY - 13, 2, 26, "ffe8ecef")
	self:CanvasText(tCanvas, nLeft - 4, nY + 13, 40, "0 %", "ff7d8893", "left")
	self:CanvasText(tCanvas, X(knThreatWarn) - 30, nY + 13, 40, string.format("%d %%", knThreatWarn * 100), "ffe78a83", "right")
	self:CanvasText(tCanvas, X(1) + 4, nY + 13, 40, L.tank, "ffcfd8de", "left")

	local nTop = tList[1].nThreat
	-- von hinten nach vorn, damit der Spieler mit Aggro oben liegt; nahe Punkte weichen nach oben aus
	local nLastX, nLastLift = nil, 0
	for nRank = #tList, 1, -1 do
		local tEntry = tList[nRank]
		local nFraction = nTop > 0 and tEntry.nThreat / nTop or 0
		local nX = X(nFraction)
		local nLift = 0
		if nLastX ~= nil and math.abs(nX - nLastX) < knDotSize - 2 then
			nLift = (nLastLift == 0) and -10 or 0
		end
		nLastX, nLastLift = nX, nLift
		local strTip = string.format(L.ropeTip, tEntry.strName, Short(tEntry.nThreat), math.floor(nFraction * 100 + 0.5))
		self:CanvasDot(tCanvas, "t:" .. tEntry.strName, nX, nY + nLift, ColorFor(tEntry.strClass), Initials(tEntry.strName), tEntry.bMe, strTip)
	end
end

-- E · Rennen gegen den Boss: die Strecke ist das Leben des Hauptgegners, jede Bahn ein Spieler.
-- Im Gesamt-Abschnitt gibt es keinen einzelnen Boss: dort zeigt die Strecke den Anteil am Gruppenschaden.
function NexMeter:DrawRace(tWindow, tWin)
	local L = self.L
	local tCanvas = tWindow.tCanvas
	local nW, nH = tCanvas.wnd:GetWidth(), tCanvas.wnd:GetHeight()
	local tFight = self:SegmentFight(tWin.nSegment)
	if tFight == nil then
		self:CanvasText(tCanvas, 4, 4, nW - 8, L.noData, "ff7d8893", "center")
		return
	end

	local bTotal = (tWin.nSegment == -1)
	local strBoss = not bTotal and tFight.strEnemy or nil
	if not bTotal and strBoss == nil then
		-- laufender Kampf, Hauptgegner noch nicht bestimmt
		local nBest = -1
		for strEnemy, nDamage in pairs(tFight.tEnemies) do
			if nDamage > nBest then nBest, strBoss = nDamage, strEnemy end
		end
	end

	-- Laeufer: Schaden gegen den Boss (bzw. gesamt) je Spieler
	local tRunners, nGroup = {}, 0
	for _, tActor in pairs(tFight.tActors) do
		local nValue = bTotal and tActor.damage or (strBoss and tActor.tByEnemy[strBoss] or 0)
		if nValue > 0 then
			table.insert(tRunners, { tActor = tActor, nValue = nValue })
			nGroup = nGroup + nValue
		end
	end
	if #tRunners == 0 then
		self:CanvasText(tCanvas, 4, 4, nW - 8, L.noEnemy, "ff7d8893", "center")
		return
	end
	table.sort(tRunners, function(a, b) return a.nValue > b.nValue end)

	-- Streckenlaenge und Ziellinie
	local nLength, nFinish, strHead
	if bTotal then
		nLength, nFinish = nGroup, nGroup
		strHead = L.raceShare
	elseif tFight.nBossMax and tFight.nBossMax > 0 then
		nLength = tFight.nBossMax
		nFinish = tFight.nBossMax - (tFight.nBossHealth or 0)
		strHead = string.format(L.raceVs, strBoss, math.floor((tFight.nBossHealth or 0) / tFight.nBossMax * 100 + 0.5))
	else
		nLength, nFinish = nGroup, nGroup
		strHead = strBoss
	end
	nLength = math.max(nLength, nGroup, 1)

	local nValueW = 40
	local nLeft, nRight = 12, nW - nValueW - 4
	local function X(nAmount) return nLeft + (nRight - nLeft) * math.min(1, nAmount / nLength) end
	self:CanvasText(tCanvas, 4, 0, nW - 8, strHead, "ff8a96a3", "left")

	local nTop = 18
	local nLanes = math.max(1, math.floor((nH - nTop) / knLaneHeight))
	local nShown = math.min(#tRunners, nLanes)
	local nFinishX = X(nFinish)
	self:CanvasRect(tCanvas, nFinishX - 1, nTop - 2, 2, nShown * knLaneHeight, "ffe8ecef")
	local nDuration = FightDuration(tFight, Now(), self.tCurrent)
	for nLane = 1, nShown do
		local tRunner = tRunners[nLane]
		local tActor = tRunner.tActor
		local nY = nTop + (nLane - 1) * knLaneHeight + knLaneHeight / 2
		local strColor = ColorFor(tActor.strClass)
		local nX = X(tRunner.nValue)
		local nPercent = math.floor(tRunner.nValue / nLength * 100 + 0.5)
		self:CanvasRect(tCanvas, nLeft, nY - 1, nRight - nLeft, 2, "ff3a434c")
		self:CanvasRect(tCanvas, nLeft, nY - 1, nX - nLeft, 2, "ff" .. strColor)
		self:CanvasText(tCanvas, nRight + 6, nY - 7, nValueW - 6, nPercent .. " %", "ffcfd8de", "right")
		local strTip = string.format(L.raceTip, tActor.strName, Short(tRunner.nValue), nPercent,
			strBoss or L.total, Short(tRunner.nValue / nDuration), L.persec)
		self:CanvasDot(tCanvas, "r:" .. tActor.strName, nX, nY, strColor, Initials(tActor.strName), tActor.bMe, strTip)
	end
end

function NexMeter:FooterSum(tFight, strMode)
	local nSum = 0
	for _, tActor in pairs(tFight.tActors) do nSum = nSum + (tActor[strMode] or 0) end
	local nDuration = FightDuration(tFight, Now(), self.tCurrent)
	return string.format("%s · %s%s", Short(nSum), Short(nSum / nDuration), self.L.persec)
end

function NexMeter:DrawRow(wndRow, tRow, nIndex)
	wndRow:Show(true, true)
	wndRow:SetData({ nIndex = nIndex, strKey = tRow.strKey })
	local nFraction = math.max(0, math.min(1, tRow.nFraction or 0))
	local wndBar = wndRow:FindChild("Bar")
	wndBar:SetAnchorPoints(0, 0, nFraction, 1)
	wndBar:SetBGColor(kstrBarAlpha .. tRow.strColor)
	wndRow:FindChild("LineTop"):Show(tRow.bMe == true, true)
	wndRow:FindChild("LineBottom"):Show(tRow.bMe == true, true)
	wndRow:FindChild("Name"):SetText(tRow.strName)
	wndRow:FindChild("Value"):SetAML(string.format(
		"<P Font=\"CRB_InterfaceSmall_O\" Align=\"Right\" TextColor=\"fff2f4f6\">%s  <T TextColor=\"ffaab4bd\">%s</T></P>",
		EscapeXml(tRow.strValue), tRow.strSub or ""))
	wndRow:SetTooltip(tRow.strTooltip or (tRow.strKey and self.L.rowTip) or "")
end

-----------------------------------------------------------------------------------------------
-- Bedienung
-----------------------------------------------------------------------------------------------

local function IsRight(eMouseButton)
	return GameLib.CodeEnumInputMouse ~= nil and eMouseButton == GameLib.CodeEnumInputMouse.Right
end

function NexMeter:OnRowClick(wndHandler, wndControl, eMouseButton)
	local tData = wndHandler:GetData()
	if type(tData) ~= "table" then return end
	local tWindow = self.tWindows[tData.nIndex]
	if IsRight(eMouseButton) then
		tWindow.strDetail = nil
	elseif tData.strKey and tWindow.strDetail == nil and self.tSettings.tWindows[tData.nIndex].strMode ~= "threat" then
		tWindow.strDetail = tData.strKey
	end
	self:RefreshWindow(tData.nIndex)
end

function NexMeter:OnViewClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local nIndex = wndHandler:GetData()
	local tWin = self.tSettings.tWindows[nIndex]
	tWin.bGraphic = not tWin.bGraphic
	self:RefreshWindow(nIndex)
end

function NexMeter:OnLockClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:ToggleLock(wndHandler:GetData())
end

-- Nur dieses eine Fenster fixieren oder loesen.
function NexMeter:ToggleLock(nIndex)
	self:StoreOffsets()
	local tWin = self.tSettings.tWindows[nIndex]
	tWin.bLocked = not tWin.bLocked
	self:ApplySettings()
end

function NexMeter:LockAll(bLocked)
	self:StoreOffsets()
	for _, tWin in ipairs(self.tSettings.tWindows) do tWin.bLocked = bLocked end
	self:ApplySettings()
end

-- Anzahl der fixierten Fenster
function NexMeter:CountLocked()
	local nLocked = 0
	for _, tWin in ipairs(self.tSettings.tWindows) do
		if tWin.bLocked then nLocked = nLocked + 1 end
	end
	return nLocked
end

function NexMeter:OnCloseClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local nIndex = wndHandler:GetData()
	self.tSettings.tWindows[nIndex].bShown = false
	self:RefreshWindow(nIndex)
end

-----------------------------------------------------------------------------------------------
-- Menue eines Fensters (drei Striche in der Kopfzeile)
-----------------------------------------------------------------------------------------------

local function Mark(bOn) return bOn and "[x]  " or "[  ]  " end

-- Eintraege: { strText, strAction, value, bHead }
function NexMeter:MenuEntries(nIndex)
	local L = self.L
	local tWin = self.tSettings.tWindows[nIndex]
	local tOut = {}
	local function Head(strText) table.insert(tOut, { strText = strText, bHead = true }) end
	local function Item(strText, strAction, value) table.insert(tOut, { strText = strText, strAction = strAction, value = value }) end

	if #self.tSettings.tWindows < knMaxWindows then
		Head(L.newWindow)
		for _, strMode in ipairs(ktModes) do Item("+  " .. L[strMode], "new", strMode) end
	end
	Head(L.thisWindow)
	if tWin.strMode == "damage" or tWin.strMode == "threat" then
		Item(Mark(not tWin.bGraphic) .. L.viewList, "view", false)
		Item(Mark(tWin.bGraphic) .. L.viewGraphic, "view", true)
	end
	if tWin.strMode == "threat" then
		Item(Mark(tWin.bAutoHide) .. L.combatOnly, "combat")
	end
	Item(Mark(tWin.bLocked) .. L.locked, "lock")
	Item(L.reportTo, "report")
	if #self.tSettings.tWindows > 1 then Item(L.removeWindow, "remove") end
	Head(L.allWindows)
	local nHidden = 0
	for _, tOther in ipairs(self.tSettings.tWindows) do
		if not tOther.bShown then nHidden = nHidden + 1 end
	end
	if nHidden > 0 then Item(string.format(L.showHidden, nHidden), "show") end
	local nLocked = self:CountLocked()
	if nLocked < #self.tSettings.tWindows then Item(L.lockAll, "lockall", true) end
	if nLocked > 0 then Item(L.unlockAll, "lockall", false) end
	Item(L.reset, "reset")
	return tOut
end

-- Auswahl am Pfeil links: Modus und Kampf. Der Rest der Kopfzeile ist nur zum Verschieben da.
function NexMeter:PickEntries(nIndex)
	local L = self.L
	local tWin = self.tSettings.tWindows[nIndex]
	local tOut = {}
	if self.tWindows[nIndex].strDetail then table.insert(tOut, { strText = L.backAll, strAction = "back" }) end
	table.insert(tOut, { strText = L.mode, bHead = true })
	for _, strMode in ipairs(ktModes) do
		table.insert(tOut, { strText = Mark(tWin.strMode == strMode) .. L[strMode], strAction = "mode", value = strMode })
	end
	if tWin.strMode == "threat" then return tOut end
	table.insert(tOut, { strText = L.whichFight, bHead = true })
	for _, nSegment in ipairs({ 0, -1 }) do
		table.insert(tOut, { strText = Mark(tWin.nSegment == nSegment) .. self:SegmentLabel(nSegment), strAction = "segment", value = nSegment })
	end
	-- den Kampf selbst merken: seine Nummer aendert sich, wenn waehrenddessen einer dazukommt
	for nFight, tFight in ipairs(self.tFights) do
		table.insert(tOut, { strText = Mark(tWin.nSegment == nFight) .. self:SegmentLabel(nFight), strAction = "segment", value = tFight })
	end
	return tOut
end

-- Chats, in die ein Bericht gehen kann: { strKey, strCommand, channel }
function NexMeter:ReportChannels()
	local tOut = {}
	local okList, tChannels = pcall(function() return ChatSystemLib.GetChannels() end)
	local function Add(strKey, strCommand, eType)
		if eType == nil or not okList or type(tChannels) ~= "table" then return end
		for _, channel in ipairs(tChannels) do
			if channel:GetType() == eType then
				table.insert(tOut, { strKey = strKey, strCommand = strCommand, channel = channel })
				return
			end
		end
	end
	if GroupLib.InGroup and GroupLib.InGroup() then
		Add("party", "/p ", ChatSystemLib.ChatChannel_Party)
		Add("instance", "/i ", ChatSystemLib.ChatChannel_Instance)
	end
	Add("guild", "/g ", ChatSystemLib.ChatChannel_Guild)
	Add("say", "/s ", ChatSystemLib.ChatChannel_Say)
	return tOut
end

function NexMeter:ReportEntries()
	local tOut = { { strText = self.L.reportHeadMenu, bHead = true } }
	for _, tChannel in ipairs(self:ReportChannels()) do
		table.insert(tOut, { strText = self.L[tChannel.strKey], strAction = "send", value = tChannel })
	end
	return tOut
end

-- strKind: "menu" (drei Striche), "pick" (Pfeil links) oder "report" (Chat waehlen)
function NexMeter:OpenMenu(nIndex, strKind)
	if self.wndMenu == nil then
		-- eigene Ebene ueber allen normalen Fenstern: der Client holt das angeklickte Meter-Fenster
		-- nach dem Klick nach vorn, ToFront allein laege sonst dahinter
		self.wndMenu = Apollo.LoadForm(self.xmlDoc, "BMMenu", "TooltipStratum", self)
		self.tMenuRows = {}
	end
	local tEntries
	if strKind == "pick" then tEntries = self:PickEntries(nIndex)
	elseif strKind == "report" then tEntries = self:ReportEntries()
	else tEntries = self:MenuEntries(nIndex) end
	local nWidth, nY = 180, 4
	for nRow, tEntry in ipairs(tEntries) do
		local wndRow = self.tMenuRows[nRow]
		if wndRow == nil then
			wndRow = Apollo.LoadForm(self.xmlDoc, "BMMenuRow", self.wndMenu, self)
			self.tMenuRows[nRow] = wndRow
		end
		wndRow:SetData(tEntry)
		wndRow:SetBGColor("00ffffff")
		local wndText = wndRow:FindChild("Text")
		wndText:SetText(tEntry.strText)
		wndText:SetTextColor(tEntry.bHead and "ff7d8893" or "ffe8ecef")
		nWidth = math.max(nWidth, Apollo.GetTextWidth("CRB_InterfaceSmall_O", tEntry.strText) + 28)
		wndRow:SetAnchorOffsets(4, nY, -4, nY + 20)
		wndRow:Show(true, true)
		nY = nY + 20
	end
	for nRow = #tEntries + 1, #self.tMenuRows do self.tMenuRows[nRow]:Show(false, true) end

	-- unter den Knopf (Pfeil: linksbuendig, sonst rechtsbuendig); reicht der Platz unten nicht, ueber das Fenster
	local nWinLeft, nTop, nRight = self.tWindows[nIndex].wnd:GetAnchorOffsets()
	local nHeight = nY + 4
	local nLeft, nMenuTop = math.max(0, strKind == "pick" and nWinLeft or nRight - nWidth), nTop + 25
	local okSize, tSize = pcall(Apollo.GetDisplaySize)
	local nScreen = okSize and type(tSize) == "table" and tonumber(tSize.nHeight) or nil
	if nScreen and nMenuTop + nHeight > nScreen then nMenuTop = math.max(0, nTop - nHeight) end
	self.wndMenu:SetAnchorOffsets(nLeft, nMenuTop, nLeft + nWidth, nMenuTop + nHeight)
	self.nMenuWindow, self.strMenuKind = nIndex, strKind
	self.wndMenu:Show(true, true)
	self.wndMenu:ToFront()
end

function NexMeter:CloseMenu()
	self.nMenuWindow = nil
	if self.wndMenu ~= nil and self.wndMenu:IsShown() then self.wndMenu:Show(false, true) end
end

-- Der Client schliesst das Menue bei einem Klick daneben, auch bei einem auf den Knopf selbst:
-- merken, wann und fuer welches Fenster, damit derselbe Klick es nicht gleich wieder oeffnet.
function NexMeter:OnMenuClosed(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	if self.nMenuWindow ~= nil then
		self.strMenuClosedFor, self.nMenuClosedAt = self.strMenuKind .. self.nMenuWindow, Now()
	end
	self.nMenuWindow = nil
end

function NexMeter:OnMenuClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:ToggleMenu(wndHandler:GetData(), "menu")
end

function NexMeter:OnPickClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:ToggleMenu(wndHandler:GetData(), "pick")
end

function NexMeter:ToggleMenu(nIndex, strKind)
	local bJustClosed = self.strMenuClosedFor == strKind .. nIndex and Now() - (self.nMenuClosedAt or 0) < 0.2
	self.strMenuClosedFor = nil
	if self.nMenuWindow == nIndex and self.strMenuKind == strKind then
		self:CloseMenu()
	elseif not bJustClosed then
		self:OpenMenu(nIndex, strKind)
	end
end

function NexMeter:OnMenuRowEnter(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local tEntry = wndHandler:GetData()
	if type(tEntry) == "table" and not tEntry.bHead then wndHandler:SetBGColor("22ffffff") end
end

function NexMeter:OnMenuRowExit(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	wndHandler:SetBGColor("00ffffff")
end

function NexMeter:OnMenuRowClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local tEntry = wndHandler:GetData()
	local nIndex = self.nMenuWindow
	if type(tEntry) ~= "table" or tEntry.bHead or nIndex == nil then return end
	self:CloseMenu()
	local tWin = self.tSettings.tWindows[nIndex]
	if tWin == nil then return end
	if tEntry.strAction == "new" then
		self:AddWindow(tEntry.value, nIndex)
	elseif tEntry.strAction == "view" then
		tWin.bGraphic = tEntry.value
		self:RefreshWindow(nIndex)
	elseif tEntry.strAction == "back" then
		self.tWindows[nIndex].strDetail = nil
		self:RefreshWindow(nIndex)
	elseif tEntry.strAction == "mode" then
		self.tWindows[nIndex].strDetail = nil
		tWin.strMode = tEntry.value
		self:RefreshWindow(nIndex)
	elseif tEntry.strAction == "segment" then
		if type(tEntry.value) == "number" then
			tWin.nSegment = tEntry.value
		else
			for nFight, tFight in ipairs(self.tFights) do
				if tFight == tEntry.value then tWin.nSegment = nFight end
			end
		end
		self:RefreshWindow(nIndex)
	elseif tEntry.strAction == "report" then
		self:OpenMenu(nIndex, "report")
	elseif tEntry.strAction == "send" then
		self:Report(knReportRows, nIndex, tEntry.value)
	elseif tEntry.strAction == "combat" then
		tWin.bAutoHide = not tWin.bAutoHide
		self:RefreshWindow(nIndex)
	elseif tEntry.strAction == "remove" then
		self:RemoveWindow(nIndex)
	elseif tEntry.strAction == "show" then
		for _, tOther in ipairs(self.tSettings.tWindows) do tOther.bShown = true end
		self:RefreshAll()
	elseif tEntry.strAction == "lock" then
		self:ToggleLock(nIndex)
	elseif tEntry.strAction == "lockall" then
		self:LockAll(tEntry.value)
	elseif tEntry.strAction == "reset" then
		self:Reset()
	end
end

-- /nm und Interface-Menue: ist Fenster 1 offen, alle ausblenden, sonst alle zeigen.
function NexMeter:OnToggle()
	local bShow = not self.tSettings.tWindows[1].bShown
	for _, tWin in ipairs(self.tSettings.tWindows) do
		tWin.bShown = bShow
	end
	self:RefreshAll()
end

-- Bericht in den Chat: genau das, was Fenster nIndex zeigt (auch Faehigkeiten eines Spielers und
-- Bedrohung). tChannel aus ReportChannels; ohne Angabe Gruppe, sonst Sagen.
function NexMeter:Report(nCount, nIndex, tChannel)
	local L = self.L
	local tWin = self.tSettings.tWindows[nIndex]
	local tRows = self:BuildRows(nIndex)
	if #tRows == 0 then
		ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "NexMeter: " .. L.noData, "")
		return
	end
	tChannel = tChannel or self:ReportChannels()[1]
	local strCommand = tChannel and tChannel.strCommand or ((GroupLib.InGroup and GroupLib.InGroup()) and "/p " or "/s ")
	local function Send(str)
		if tChannel and pcall(function() tChannel.channel:Send(str) end) then return end
		pcall(ChatSystemLib.Command, strCommand .. str)
	end
	if tWin.strMode == "threat" then
		Send(string.format(L.threatHead, L.threat, self.tThreat.strTarget or L.target))
	else
		local strWhat = L[tWin.strMode]
		local strDetail = self.tWindows[nIndex].strDetail
		if strDetail then strWhat = strWhat .. ", " .. strDetail end
		local tFight = self:SegmentFight(tWin.nSegment)
		Send(string.format(L.reportHead, strWhat, self:SegmentLabel(tWin.nSegment), Clock(FightDuration(tFight, Now(), self.tCurrent))))
	end
	for nRow = 1, math.min(nCount, #tRows) do
		local tRow = tRows[nRow]
		local strSub = (tRow.strSub or ""):gsub("<[^>]*>", "")
		Send(string.format("%s %s (%s)", tRow.strName, tRow.strValue, strSub))
	end
end

function NexMeter:OnSlashCommand(strCommand, strArgs)
	local L = self.L
	local tWords = {}
	for strWord in (strArgs or ""):gmatch("%S+") do table.insert(tWords, strWord:lower()) end
	local strCmd = tWords[1]

	if strCmd == nil then
		self:OnToggle()
	elseif strCmd == "lang" or strCmd == "sprache" or strCmd == "langue" then
		local strArg = tWords[2]
		if strArg == nil then
			local strShown = self.tSettings.strLangSetting == "auto" and ("auto → " .. self.strLang) or self.strLang
			ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, string.format(L.langNow, strShown), "")
		elseif strArg == "auto" or ktStrings[strArg] then
			self.tSettings.strLangSetting = strArg
			self:ApplyLanguage()
			local strShown = strArg == "auto" and ("auto → " .. self.strLang) or self.strLang
			ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, string.format(self.L.langNow, strShown), "")
		else
			ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, L.langUsage, "")
		end
	elseif strCmd == "reset" or strCmd == "neu" or strCmd == "nouveau" then
		self:Reset()
	elseif strCmd == "lock" or strCmd == "sperre" or strCmd == "verrou" then
		self:LockAll(self:CountLocked() < #self.tSettings.tWindows)
	elseif strCmd == "window" or strCmd == "fenster" or strCmd == "fenetre" or strCmd == "fenêtre" then
		self:AddWindow(ktModeAlias[tWords[2] or ""] or "damage", 1)
	elseif strCmd == "threat" or strCmd == "bedrohung" or strCmd == "menace" then
		-- das erste Bedrohungsfenster zeigen/verbergen; gibt es keins, eins anlegen
		local nThreat = nil
		for nIndex, tWin in ipairs(self.tSettings.tWindows) do
			if tWin.strMode == "threat" then nThreat = nIndex; break end
		end
		if nThreat == nil then
			self:AddWindow("threat", 1)
		else
			local tWin = self.tSettings.tWindows[nThreat]
			tWin.bShown = not tWin.bShown
			self:RefreshWindow(nThreat)
		end
	elseif strCmd == "report" or strCmd == "melden" or strCmd == "rapport" then
		self:Report(tonumber(tWords[2] or "") or knReportRows, 1)
	elseif (strCmd == "view" or strCmd == "ansicht" or strCmd == "vue") and tWords[2] ~= nil then
		local tWin = self.tSettings.tWindows[1]
		tWin.bGraphic = (tWords[2] == "graphic" or tWords[2] == "grafik" or tWords[2] == "graphique")
		self:RefreshWindow(1)
	elseif (strCmd == "mode" or strCmd == "modus") and ktModeAlias[tWords[2] or ""] then
		self.tSettings.tWindows[1].strMode = ktModeAlias[tWords[2]]
		self.tSettings.tWindows[1].bShown = true
		self:RefreshWindow(1)
	else
		ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, string.format(L.help, kstrVersion), "")
	end
end

local NexMeterInst = NexMeter:new()
NexMeterInst:Init()
