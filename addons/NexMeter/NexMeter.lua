-----------------------------------------------------------------------------------------------
-- NexMeter: Schaden, Heilung, erlittener Schaden und Bedrohung als flache Balken.
--
-- Zwei Fenster mit demselben Aufbau. Fenster 1 zeigt Schaden/Heilung/Erlitten, Fenster 2 die
-- Bedrohung auf dem eigenen Ziel. Die Modi lassen sich in beiden Fenstern frei wechseln
-- (Klick auf den Titel).
--
-- Datenquellen (API 16, docs/community/lua-api/api.json im Bezgelor-Repo):
--   * CombatLogDamage / ...MultiHit / ...DamageShields / ...Reflect / ...Transference / ...Heal /
--     ...MultiHeal: Schaden = Leben + Schild + Absorbiert (wie die Kampflog-Seite auf Datacube),
--     Ueberschaden zaehlt nicht. Heilung = nHealAmount, Ueberheilung extra.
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

local kstrVersion = "1.0.0"
local knSaveVersion = 1
local knHistory = 10          -- so viele abgeschlossene Kaempfe bleiben gespeichert (nur im Speicher)
local knRowHeight = 19
local knRowGap = 2
local knIdleEnd = 2.0         -- Sekunden ohne Kampfereignis und ohne Kampfstatus -> Kampf vorbei
local knThreatWarn = 0.9      -- ab diesem Anteil vom Aggro-Halter wird der eigene Wert rot
local knMinWidth, knMinHeight = 180, 70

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
		reset = "Reset all fights", lock = "Lock / unlock position and size", close = "Hide (/nm to show again)",
		titleTip = "Click: next mode, right-click: previous mode",
		segTip = "Click: next fight, right-click: previous fight",
		rowTip = "Click: abilities, right-click: back", back = "Right-click: back",
		abilities = "abilities", crit = "crit", hits = "hits", max = "max", overheal = "overheal",
		persec = "/s", target = "target",
		help = "NexMeter %s: /nm (show/hide), /nm reset, /nm lock, /nm threat, /nm report [n], /nm mode damage|heal|taken|threat",
		reportHead = "NexMeter %s - %s (%s):",
		menu = "NexMeter",
	},
	de = {
		damage = "Schaden", heal = "Heilung", taken = "Erlittener Schaden", threat = "Bedrohung",
		current = "Aktueller Kampf", total = "Gesamt", fight = "Kampf", ago = "her",
		noData = "Noch keine Daten", noThreat = "Ziel hat keine Bedrohungsliste", noTarget = "Kein Ziel",
		youHaveAggro = "Du hast die Aggro", warn = "Achtung: %d %% der Aggro",
		reset = "Alle Kämpfe löschen", lock = "Position und Größe fixieren / lösen", close = "Ausblenden (/nm zeigt es wieder)",
		titleTip = "Klick: nächster Modus, Rechtsklick: vorheriger Modus",
		segTip = "Klick: nächster Kampf, Rechtsklick: vorheriger Kampf",
		rowTip = "Klick: Fähigkeiten, Rechtsklick: zurück", back = "Rechtsklick: zurück",
		abilities = "Fähigkeiten", crit = "Krit", hits = "Treffer", max = "max", overheal = "Überheilung",
		persec = "/s", target = "Ziel",
		help = "NexMeter %s: /nm (zeigen/verbergen), /nm reset, /nm lock, /nm threat, /nm melden [n], /nm modus schaden|heilung|erlitten|bedrohung",
		reportHead = "NexMeter %s - %s (%s):",
		menu = "NexMeter",
	},
}

local ktModeAlias = {
	damage = "damage", schaden = "damage", dmg = "damage",
	heal = "heal", heilung = "heal", heals = "heal",
	taken = "taken", erlitten = "taken",
	threat = "threat", bedrohung = "threat", aggro = "threat",
}

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 or nId == 3 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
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
	return { nStart = nNow, nEnd = nil, nLast = nNow, tActors = {}, tEnemies = {}, strEnemy = nil }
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
			tSpells = { damage = {}, heal = {}, taken = {} },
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
		bLocked = false,
		tWindows = {
			{ strMode = "damage", nSegment = 0, bShown = true, tOffsets = { 40, 300, 340, 440 } },
			{ strMode = "threat", nSegment = 0, bShown = true, bAutoHide = true, tOffsets = { 40, 450, 340, 560 } },
		},
	}
	return o
end

function NexMeter:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function NexMeter:OnLoad()
	self.L = ktStrings[DetectLanguage()] or ktStrings.en
	self.xmlDoc = XmlDoc.CreateFromFile("NexMeter.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexMeter:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end

	for nIndex = 1, 2 do
		self:CreateWindow(nIndex)
	end

	Apollo.RegisterEventHandler("CombatLogDamage", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogMultiHit", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogDamageShields", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogMultiHitShields", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogReflect", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("CombatLogTransference", "OnCombatLogTransference", self)
	Apollo.RegisterEventHandler("CombatLogHeal", "OnCombatLogHeal", self)
	Apollo.RegisterEventHandler("CombatLogMultiHeal", "OnCombatLogHeal", self)
	Apollo.RegisterEventHandler("TargetThreatListUpdated", "OnTargetThreatListUpdated", self)
	Apollo.RegisterEventHandler("TargetUnitChanged", "OnTargetUnitChanged", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("NexMeter_Toggle", "OnToggle", self)

	Apollo.RegisterSlashCommand("nm", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("nexmeter", "OnSlashCommand", self)

	self.timer = ApolloTimer.Create(0.5, true, "OnTimer", self)
	self:ApplySettings()
	self:RefreshAll()
end

function NexMeter:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.L.menu, { "NexMeter_Toggle", "", "" })
end

function NexMeter:CreateWindow(nIndex)
	local wnd = Apollo.LoadForm(self.xmlDoc, "BMWindow", nil, self)
	wnd:SetData(nIndex)
	wnd:SetSizingMinimum(knMinWidth, knMinHeight)
	for _, strChild in ipairs({ "Title", "Segment", "BtnReset", "BtnLock", "BtnClose", "List" }) do
		wnd:FindChild(strChild):SetData(nIndex)
	end
	wnd:FindChild("Title"):SetTooltip(self.L.titleTip)
	wnd:FindChild("Segment"):SetTooltip(self.L.segTip)
	wnd:FindChild("BtnReset"):SetText(self.L == ktStrings.de and "Neu" or "New")
	wnd:FindChild("BtnReset"):SetTooltip(self.L.reset)
	wnd:FindChild("BtnLock"):SetTooltip(self.L.lock)
	wnd:FindChild("BtnClose"):SetTooltip(self.L.close)
	self.tWindows[nIndex] = { wnd = wnd, tRows = {}, strDetail = nil }
end

-----------------------------------------------------------------------------------------------
-- Speichern (Charakter: Fensterlage, Modus, Sperre)
-----------------------------------------------------------------------------------------------

function NexMeter:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	self:StoreOffsets()
	local tOut = { nVersion = knSaveVersion, bLocked = self.tSettings.bLocked, tWindows = {} }
	for nIndex, tWin in ipairs(self.tSettings.tWindows) do
		tOut.tWindows[nIndex] = {
			strMode = tWin.strMode, bShown = tWin.bShown, bAutoHide = tWin.bAutoHide,
			tOffsets = { tWin.tOffsets[1], tWin.tOffsets[2], tWin.tOffsets[3], tWin.tOffsets[4] },
		}
	end
	return tOut
end

function NexMeter:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character or type(tData) ~= "table" then return end
	self.tSettings.bLocked = tData.bLocked and true or false
	if type(tData.tWindows) == "table" then
		for nIndex, tSaved in ipairs(tData.tWindows) do
			local tWin = self.tSettings.tWindows[nIndex]
			if tWin and type(tSaved) == "table" then
				if ktModeAlias[tSaved.strMode or ""] then tWin.strMode = ktModeAlias[tSaved.strMode] end
				if tSaved.bShown ~= nil then tWin.bShown = tSaved.bShown and true or false end
				if tSaved.bAutoHide ~= nil then tWin.bAutoHide = tSaved.bAutoHide and true or false end
				if type(tSaved.tOffsets) == "table" and #tSaved.tOffsets == 4 then
					tWin.tOffsets = { tSaved.tOffsets[1], tSaved.tOffsets[2], tSaved.tOffsets[3], tSaved.tOffsets[4] }
				end
			end
		end
	end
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
		tWindow.wnd:SetStyle("Moveable", not self.tSettings.bLocked)
		tWindow.wnd:SetStyle("Sizable", not self.tSettings.bLocked)
		tWindow.wnd:FindChild("BtnLock"):SetBGColor(self.tSettings.bLocked and "ffe8ecef" or "ff5a6570")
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
	local nBest = -1
	for strEnemy, nDamage in pairs(tFight.tEnemies) do
		if nDamage > nBest then nBest, tFight.strEnemy = nDamage, strEnemy end
	end
	if self.tTotal then
		self.tTotal.nDuration = self.tTotal.nDuration + FightDuration(tFight, tFight.nEnd)
	end
	table.insert(self.tFights, 1, tFight)
	while #self.tFights > knHistory do table.remove(self.tFights) end
	self.tCurrent = nil
	self.bDirty = true
end

function NexMeter:OnTimer()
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
	wnd:Show(bShow, true)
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
	wnd:FindChild("Title"):SetAnchorOffsets(8, nTop, 8 + nTitleWidth, nBottom)
	local _, nSegTop, nSegRight, nSegBottom = wnd:FindChild("Segment"):GetAnchorOffsets()
	wnd:FindChild("Segment"):SetAnchorOffsets(8 + nTitleWidth, nSegTop, nSegRight, nSegBottom)
	wnd:FindChild("BtnReset"):Show(strMode ~= "threat")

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

local function CycleMode(strMode, nStep)
	local nAt = 1
	for nIndex, strEntry in ipairs(ktModes) do
		if strEntry == strMode then nAt = nIndex end
	end
	return ktModes[(nAt - 1 + nStep) % #ktModes + 1]
end

function NexMeter:OnTitleClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local nIndex = wndHandler:GetData()
	local tWindow = self.tWindows[nIndex]
	if tWindow.strDetail then
		tWindow.strDetail = nil
	else
		local tWin = self.tSettings.tWindows[nIndex]
		tWin.strMode = CycleMode(tWin.strMode, IsRight(eMouseButton) and -1 or 1)
	end
	self:RefreshWindow(nIndex)
end

function NexMeter:OnSegmentClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local nIndex = wndHandler:GetData()
	local tWin = self.tSettings.tWindows[nIndex]
	if tWin.strMode == "threat" then return end
	-- Reihenfolge: Aktuell (0), Gesamt (-1), Kampf 1..n
	local tOrder = { 0, -1 }
	for nFight = 1, #self.tFights do table.insert(tOrder, nFight) end
	local nAt = 1
	for nPos, nSeg in ipairs(tOrder) do
		if nSeg == tWin.nSegment then nAt = nPos end
	end
	local nStep = IsRight(eMouseButton) and -1 or 1
	tWin.nSegment = tOrder[(nAt - 1 + nStep) % #tOrder + 1]
	self:RefreshWindow(nIndex)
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

function NexMeter:OnResetClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:Reset()
end

function NexMeter:OnLockClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:StoreOffsets()
	self.tSettings.bLocked = not self.tSettings.bLocked
	self:ApplySettings()
end

function NexMeter:OnCloseClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local nIndex = wndHandler:GetData()
	self.tSettings.tWindows[nIndex].bShown = false
	self:RefreshWindow(nIndex)
end

-- /nm und Interface-Menue: ist das Meter-Fenster offen, beide ausblenden, sonst beide zeigen.
function NexMeter:OnToggle()
	local bShow = not self.tSettings.tWindows[1].bShown
	for _, tWin in ipairs(self.tSettings.tWindows) do
		tWin.bShown = bShow
	end
	self:RefreshAll()
end

-- Bericht in den Gruppenchat: das, was Fenster 1 gerade zeigt (oder sein Modus, falls Bedrohung).
function NexMeter:Report(nCount)
	local L = self.L
	local tWin = self.tSettings.tWindows[1]
	if tWin.strMode == "threat" then return end
	local tFight = self:SegmentFight(tWin.nSegment)
	if tFight == nil then return end
	local tSaveDetail = self.tWindows[1].strDetail
	self.tWindows[1].strDetail = nil
	local tRows = self:BuildRows(1)
	self.tWindows[1].strDetail = tSaveDetail
	local strChannel = (GroupLib.InGroup and GroupLib.InGroup()) and "/p " or "/s "
	local function Send(str)
		pcall(ChatSystemLib.Command, strChannel .. str)
	end
	Send(string.format(L.reportHead, L[tWin.strMode], self:SegmentLabel(tWin.nSegment), Clock(FightDuration(tFight, Now(), self.tCurrent))))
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
	elseif strCmd == "reset" or strCmd == "neu" then
		self:Reset()
	elseif strCmd == "lock" or strCmd == "sperre" then
		self:StoreOffsets()
		self.tSettings.bLocked = not self.tSettings.bLocked
		self:ApplySettings()
	elseif strCmd == "threat" or strCmd == "bedrohung" then
		local tWin = self.tSettings.tWindows[2]
		tWin.bShown = not tWin.bShown
		self:RefreshWindow(2)
	elseif strCmd == "report" or strCmd == "melden" then
		self:Report(tonumber(tWords[2] or "") or 5)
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
