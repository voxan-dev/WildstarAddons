-----------------------------------------------------------------------------------------------
-- NexPlates: Namensplaketten im Stil von Plater, die dauerhaft stehen bleiben.
--
-- Ablauf:
--   1. UnitCreated / UnitDestroyed führen eine Liste aller Einheiten in Sichtweite (tUnits).
--   2. Zehnmal je Sekunde (OnTick) wird entschieden, wer eine Plakette bekommt, und alles
--      Langsame gelesen: Name, Farbe, Debuffs, Bedrohung, Interrupt Armor.
--   3. Jedes Bild (OnFrame) werden nur Leben, Schild und Zauber gelesen, damit Balken weich laufen.
-- Gelesen wird in eine Tabelle s ("Zustand"), gezeichnet wird in Draw.lua.
--
-- Datenquellen (API 16):
--   * Debuffs: Unit:GetBuffs().arHarmful / .arBeneficial mit splEffect, nCount, fTimeRemaining
--     (Sekunden) und unitCaster.
--   * Interrupt Armor: GetInterruptArmorValue / GetInterruptArmorMax, Maximum -1 = immun.
--   * Bedrohung: Event TargetThreatListUpdated(unit1, n1, ... unit5, n5). Der Server schickt die
--     Liste nur für das eigene Ziel. Bei allen anderen Gegnern ist nur bekannt, wen sie angreifen
--     (GetTarget), deshalb gibt es dort Farben, aber keine Prozente.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "GroupLib"
require "Unit"
require "Spell"
require "ChatSystemLib"

local Locale, Config, Draw = NexPlatesLocale, NexPlatesConfig, NexPlatesDraw
local NexPlates = {}
for strName, fn in pairs(NexPlatesOptions) do NexPlates[strName] = fn end   -- Optionsfenster

local kstrVersion = "1.0.2"
local kstrDefaultProfile = "Default"
local knPoolLimit = 80
local max, min = math.max, math.min

local ktNever = { Collectible = true, PinataLoot = true }          -- bekommen nie eine Plakette
local ktPets = { Pet = true, ["Esper Pet"] = true }

local ktClassColor = {
	[GameLib.CodeEnumClass.Warrior] = "FFE05252", [GameLib.CodeEnumClass.Engineer] = "FFF08A2C",
	[GameLib.CodeEnumClass.Esper] = "FF4F8BF5", [GameLib.CodeEnumClass.Medic] = "FF3DD68C",
	[GameLib.CodeEnumClass.Stalker] = "FFA66CFF", [GameLib.CodeEnumClass.Spellslinger] = "FFF5D547",
}
local ktMarkers = {
	"Icon_Windows_UI_CRB_Marker_Bomb", "Icon_Windows_UI_CRB_Marker_Ghost", "Icon_Windows_UI_CRB_Marker_Mask",
	"Icon_Windows_UI_CRB_Marker_Octopus", "Icon_Windows_UI_CRB_Marker_Pig", "Icon_Windows_UI_CRB_Marker_Chicken",
	"Icon_Windows_UI_CRB_Marker_Toaster", "Icon_Windows_UI_CRB_Marker_UFO",
}

function NexPlates:Init()
	self.tUnits, self.tPlates, self.tPool = {}, {}, {}
	self.nConfig = 1
	self:LoadAccount(nil)
	Apollo.RegisterAddon(self, true, "NexPlates", {})
end

function NexPlates:L(strKey, ...)
	return Locale.Get(self.strLang or "en", strKey, ...)
end

-- ---- Profile und Speichern ----------------------------------------------------------------
-- Konto: alle Profile und die Sprache. Charakter: welches Profil er benutzt.
function NexPlates:LoadAccount(tSaved)
	tSaved = type(tSaved) == "table" and tSaved or {}
	local t = { strLang = "auto", strLast = kstrDefaultProfile, tProfiles = {} }
	if tSaved.strLang == "auto" or Locale.tStrings[tSaved.strLang or ""] then t.strLang = tSaved.strLang end
	if type(tSaved.tProfiles) == "table" then
		for strName, tProfile in pairs(tSaved.tProfiles) do
			-- Bis 1.0.1 war "voll zeigen" der Standard für verdeckte Gegner. Damit standen Plaketten über
			-- Gegnern, die man gar nicht sieht.
			if (tonumber(tSaved.nVersion) or 1) < 2 and type(tProfile) == "table" and tProfile.strOccluded == "show" then tProfile.strOccluded = nil end
			if type(strName) == "string" then t.tProfiles[strName] = Config.Complete(tProfile) end
		end
	end
	if not t.tProfiles[kstrDefaultProfile] then t.tProfiles[kstrDefaultProfile] = Config.Complete(nil) end
	if t.tProfiles[tSaved.strLast or ""] then t.strLast = tSaved.strLast end
	self.tAccount = t
	self.strLang = t.strLang == "auto" and Locale.Detect() or t.strLang
	self:ResolveProfile()
end

-- Konto- und Charakterdaten kommen einzeln und in beliebiger Reihenfolge.
function NexPlates:ResolveProfile()
	local str = self.strCharProfile
	if not str or not self.tAccount.tProfiles[str] then str = self.tAccount.strLast end
	self.strProfile = str
	self.cfg = self.tAccount.tProfiles[str]
	self:ConfigChanged()
end

function NexPlates:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		return { nVersion = 2, strLang = self.tAccount.strLang, strLast = self.strProfile, tProfiles = self.tAccount.tProfiles }
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		return { strProfile = self.strProfile }
	end
end

function NexPlates:OnRestore(eLevel, tData)
	if type(tData) ~= "table" then return end
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		self:LoadAccount(tData)
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		self.strCharProfile = type(tData.strProfile) == "string" and tData.strProfile or nil
		self:ResolveProfile()
	end
	if self.wndOptions then self:RelabelOptions() end
end

function NexPlates:SetProfile(strName)
	if not self.tAccount.tProfiles[strName] then return false end
	self.strCharProfile = strName
	self:ResolveProfile()
	return true
end

-- Neues Profil als Kopie des aktuellen. Liefert false und einen Textschlüssel, wenn es nicht geht.
function NexPlates:AddProfile(strName)
	strName = (strName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if strName == "" or #strName > 40 then return false, "PrProfileName" end
	if self.tAccount.tProfiles[strName] then return false, "PrProfileExists" end
	self.tAccount.tProfiles[strName] = Config.Complete(self.cfg)
	self:SetProfile(strName)
	return true
end

function NexPlates:DeleteProfile(strName)
	if strName == kstrDefaultProfile or not self.tAccount.tProfiles[strName] then return false end
	self.tAccount.tProfiles[strName] = nil
	if self.tAccount.strLast == strName then self.tAccount.strLast = kstrDefaultProfile end
	if self.strProfile == strName then self:SetProfile(kstrDefaultProfile) end
	return true
end

-- Nach jeder Änderung: alle Plaketten bauen sich beim nächsten Takt neu auf.
function NexPlates:ConfigChanged()
	self.nConfig = self.nConfig + 1
	-- Der Client rechnet Verdeckung nur aus, wenn diese Variable an ist.
	if self.timer and self.cfg.strOccluded ~= "show" then Apollo.SetConsoleVariable("ui.occludeNameplatePositions", true) end
end

-- ---- Start --------------------------------------------------------------------------------
function NexPlates:OnLoad()
	-- Einheiten sofort mitschreiben, auch wenn das Layout noch lädt.
	Apollo.RegisterEventHandler("UnitCreated", "OnUnitCreated", self)
	Apollo.RegisterEventHandler("UnitDestroyed", "OnUnitDestroyed", self)
	self.xmlDoc = XmlDoc.CreateFromFile("NexPlates.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexPlates:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end
	if self.tAccount.strLang == "auto" then self.strLang = Locale.Detect() end   -- beim Laden oft noch unbekannt
	Apollo.RegisterSlashCommand("np", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("nexplates", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("NexPlates_Toggle", "ToggleOptions", self)
	Apollo.RegisterEventHandler("NextFrame", "OnFrame", self)
	Apollo.RegisterEventHandler("TargetUnitChanged", "OnTargetChanged", self)
	Apollo.RegisterEventHandler("TargetThreatListUpdated", "OnThreatList", self)
	for _, strEvent in ipairs({ "QuestObjectiveUpdated", "QuestStateChanged", "ChallengeActivate", "ChallengeCompleted",
		"ChallengeAbandon", "PublicEventObjectiveUpdate", "PublicEventUnitUpdate", "PlayerPathMissionUpdate",
		"ContractObjectiveUpdated", "ContractStateChanged" }) do
		Apollo.RegisterEventHandler(strEvent, "OnRewardsChanged", self)
	end
	self.timer = ApolloTimer.Create(0.1, true, "OnTick", self)
	self:ConfigChanged()
	self:OnInterfaceMenuListHasLoaded()
end

function NexPlates:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexPlates", { "NexPlates_Toggle", "", "" })
end

function NexPlates:OnConfigure()
	self:ToggleOptions()
end

-- ---- Einheiten ----------------------------------------------------------------------------
function NexPlates:OnUnitCreated(unit)
	if unit == nil or not unit:IsValid() or ktNever[unit:GetType()] then return end
	self.tUnits[unit:GetId()] = unit
end

function NexPlates:OnUnitDestroyed(unit)
	local id = unit:GetId()
	self.tUnits[id] = nil
	self:Release(id)
end

function NexPlates:Acquire(id, unit)
	local p = table.remove(self.tPool)
	if p == nil or not p.wnd:IsValid() then
		local wnd = Apollo.LoadForm(self.xmlDoc, "NexP_Plate", "InWorldHudStratum", self)
		p = Draw.Build(self.xmlDoc, wnd, self)
		p.wndRewards = p.w.Quest:FindChild("Rewards")
	end
	Draw.Reset(p)
	p.id, p.unit, p.unitAnchor = id, unit, unit
	p.s = { strMode = "off" }
	p.bShown, p.bRewards = false, true
	p.w.Hit:SetData(id)
	p.wnd:SetUnit(unit, 1)      -- 1 = Punkt über dem Kopf
	self.tPlates[id] = p
	return p
end

function NexPlates:Release(id)
	local p = self.tPlates[id]
	if not p then return end
	self.tPlates[id] = nil
	p.wnd:Show(false, true)
	p.wnd:SetUnit(nil)
	p.unit, p.unitAnchor, p.s = nil, nil, nil
	if #self.tPool < knPoolLimit then self.tPool[#self.tPool + 1] = p else p.wnd:Destroy() end
end

-- Zu welcher Gruppe von Einstellungen gehört die Einheit?
function NexPlates:Category(unit, player, eDisposition)
	if unit:IsThePlayer() then return "strOwn" end
	local strType = unit:GetType()
	if ktPets[strType] and eDisposition == Unit.CodeEnumDisposition.Friendly then return "strPet" end
	if strType == "Player" and unit:IsInYourGroup() then return "strGroup" end
	if eDisposition == Unit.CodeEnumDisposition.Hostile then return "strHostile" end
	if eDisposition == Unit.CodeEnumDisposition.Neutral then return "strNeutral" end
	return strType == "Player" and "strPlayer" or "strNpc"
end

local function DistanceSq(a, b)
	local p, q = a:GetPosition(), b:GetPosition()
	if not p or not q then return nil end
	local x, y, z = p.x - q.x, p.y - q.y, p.z - q.z
	return x * x + y * y + z * z
end

-- "full", "name" oder "off". Das eigene Ziel hat immer eine Plakette.
function NexPlates:ModeFor(unit, player, bTarget, eDisposition)
	local cfg = self.cfg
	if not bTarget and not unit:ShouldShowNamePlate() then return "off" end
	local strMode = cfg[self:Category(unit, player, eDisposition)]
	if bTarget and not unit:IsThePlayer() then strMode = "full" end
	if strMode == "off" then return "off" end
	if not bTarget then
		if unit:IsDead() then return "off" end
		local nDist = DistanceSq(unit, player)
		if not nDist or nDist > cfg.nRange * cfg.nRange then return "off" end
	end
	-- Schilder, Briefkästen usw. haben kein Leben: nur der Name.
	if strMode == "full" and (unit:GetType() == "Simple" or unit:GetHealth() == nil) then return "name" end
	return strMode
end

-- ---- Bedrohung ----------------------------------------------------------------------------
function NexPlates:OnThreatList(...)
	local target = GameLib.GetTargetUnit()
	self.tThreat = nil
	if not target then return end
	local tList = {}
	for i = 1, select("#", ...), 2 do
		local unit, n = select(i, ...)
		if unit == nil then break end
		if (n or 0) > 0 then tList[#tList + 1] = { id = unit:GetId(), n = n } end
	end
	if #tList > 0 then self.tThreat = { idTarget = target:GetId(), tList = tList } end
end

function NexPlates:IsTank()
	local str = self.cfg.strRole
	if str ~= "auto" then return str == "tank" end
	local tMe = GroupLib.InGroup() and GroupLib.GetGroupMember(1) or nil   -- 1 = man selbst
	return tMe ~= nil and tMe.bTank == true
end

-- Liefert Stufe ("cSafe", "cWarn", "cDanger", nil = nicht im Kampf) und Prozent (nur eigenes Ziel).
-- Schaden/Heilung: Prozent bis zur Aggro. Tank: Prozent, die der Nächste schon erreicht hat.
function NexPlates:ThreatFor(unit, player)
	local victim = unit:GetTarget()
	if victim == nil or not unit:IsInCombat() then return nil end
	local idMe = player:GetId()
	local bMe = victim:GetId() == idMe
	local bTank = self:IsTank()
	local nPct
	local t = self.tThreat
	if t and t.idTarget == unit:GetId() then
		local nMine, nOther, nHolder = 0, 0, nil
		for _, e in ipairs(t.tList) do
			if e.id == idMe then nMine = e.n else nOther = max(nOther, e.n) end
			if e.id == victim:GetId() then nHolder = e.n end
		end
		if bTank and bMe then
			nPct = nMine > 0 and nOther / nMine * 100 or nil
		else
			nPct = bMe and 100 or nMine / (nHolder or max(nOther, 1)) * 100
		end
		if nPct then nPct = min(999, math.floor(nPct + 0.5)) end
	end
	local bNear = nPct ~= nil and nPct >= self.cfg.nThreatWarn
	if bTank then
		if not bMe then return "cDanger", nPct end
		return bNear and "cWarn" or "cSafe", nPct
	end
	if bMe then return "cDanger", nPct end
	return bNear and "cWarn" or "cSafe", nPct
end

-- ---- Zustand lesen ------------------------------------------------------------------------
local function ReadHealth(s, unit)
	s.hp, s.hpMax = unit:GetHealth() or 0, unit:GetMaxHealth() or 0
	s.sh, s.shMax = unit:GetShieldCapacity() or 0, unit:GetShieldCapacityMax() or 0
	s.abMax = unit:GetAbsorptionMax() or 0
	s.ab = s.abMax > 0 and (unit:GetAbsorptionValue() or 0) or 0   -- der Wert bleibt sonst nach dem Buff stehen
end

function NexPlates:ReadCast(s, unit)
	-- Verwundbar (Moment of Opportunity) geht vor: Restzeit in Sekunden, die Leiste läuft leer.
	local nVuln = unit:GetCCStateTimeRemaining(Unit.CodeEnumCCState.Vulnerability) or 0
	if nVuln > 0 then
		s.nVulnMax = max(s.nVulnMax or 0, nVuln)
		s.cast = s.tCast or {}
		s.tCast = s.cast
		s.cast.strName, s.cast.strColor, s.cast.bDrain = self:L("Vulnerable"), "cVulnerable", true
		s.cast.nDuration, s.cast.nElapsed = s.nVulnMax * 1000, (s.nVulnMax - nVuln) * 1000
		s.bVulnerable = true
		return
	end
	s.nVulnMax, s.bVulnerable = nil, false
	local nDuration = unit:ShouldShowCastBar() and unit:GetCastDuration() or 0   -- Millisekunden
	if nDuration <= 0 then s.cast = nil; return end
	local c = s.tCast or {}
	s.tCast, s.cast = c, c
	c.nDuration, c.nElapsed, c.bDrain = nDuration, min(nDuration, unit:GetCastElapsed() or 0), false
	c.strName = unit:GetCastName() or ""
	local eType = unit:GetCastBarType()
	if s.iaMax == -1 then c.strColor = "cLocked"
	elseif eType == Unit.CodeEnumCastBarType.Telegraph_Backlash then c.strColor = "cCastBreak"
	elseif eType == Unit.CodeEnumCastBarType.Telegraph_Evade then c.strColor = "cCastEvade"
	else c.strColor = "cCast" end
end

local function AddAuras(tOut, tList, player, bBuff, bOnlyMine)
	for _, buff in ipairs(tList or {}) do
		local spl = buff.splEffect
		local strIcon = spl and spl:GetIcon() or ""
		if strIcon ~= "" then
			local caster = buff.unitCaster
			local bMine = caster ~= nil and (caster == player or (caster.GetUnitOwner ~= nil and caster:GetUnitOwner() == player))
			if bMine or not bOnlyMine then
				tOut[#tOut + 1] = {
					strIcon = strIcon, nCount = buff.nCount or 1, nTime = buff.fTimeRemaining or 0, bBuff = bBuff, bMine = bMine,
					bDispel = spl:GetClass() == (bBuff and Spell.CodeEnumSpellClass.BuffDispellable or Spell.CodeEnumSpellClass.DebuffDispellable),
					nOrder = #tOut + 1,
				}
			end
		end
	end
end

-- Eigene Debuffs zuerst, dann fremde, dann Buffs. Sonst bleibt die Reihenfolge des Clients.
local function AuraBefore(a, b)
	if a.bBuff ~= b.bBuff then return b.bBuff end
	if a.bMine ~= b.bMine then return a.bMine end
	return a.nOrder < b.nOrder
end

function NexPlates:ReadAuras(s, unit, player)
	local cfg, tOut = self.cfg, {}
	if cfg.bDebuffs or cfg.bBuffs then
		local tBuffs = unit:GetBuffs() or {}
		if cfg.bDebuffs then AddAuras(tOut, tBuffs.arHarmful, player, false, cfg.strAuraFilter == "mine") end
		if cfg.bBuffs then AddAuras(tOut, tBuffs.arBeneficial, player, true, false) end
		table.sort(tOut, AuraBefore)
	end
	s.auras = tOut
end

function NexPlates:ReadSlow(s, unit, player, bTarget, eDisposition, bInGroup)
	local cfg = self.cfg
	local strType = unit:GetType()
	s.bTarget, s.bDead, s.bCombat = bTarget, unit:IsDead(), unit:IsInCombat()
	s.strName, s.nLevel = unit:GetName() or "", unit:GetLevel()
	s.strGuild = unit:GetAffiliationName()

	-- Grundfarbe: Klasse bei Spielern, sonst Gesinnung; von anderen markierte Gegner grau
	local strColor = cfg.cFriendly
	if eDisposition == Unit.CodeEnumDisposition.Hostile then strColor = cfg.cHostile
	elseif eDisposition == Unit.CodeEnumDisposition.Neutral then strColor = cfg.cNeutral end
	s.strNameColor = strColor
	if strType == "Player" and cfg.bClassColors then
		strColor = ktClassColor[unit:GetClassId()] or strColor
		if eDisposition == Unit.CodeEnumDisposition.Friendly then s.strNameColor = strColor end
	elseif strType ~= "Player" and unit:IsTagged() and not unit:IsTaggedByMe() and not unit:IsSoftKill() then
		strColor = cfg.cTagged
		s.strNameColor = strColor
	end
	s.strBarColor, s.strEdgeColor = strColor, nil

	local nMarker = unit:GetTargetMarker() or 0
	s.strMarker = ktMarkers[nMarker]
	if s.strMode ~= "full" then return end

	s.ia, s.iaMax = unit:GetInterruptArmorValue() or 0, unit:GetInterruptArmorMax() or 0

	s.nThreat = nil
	if cfg.strThreat ~= "off" and eDisposition ~= Unit.CodeEnumDisposition.Friendly and (bInGroup or cfg.bThreatSolo) then
		local strLevel, nPct = self:ThreatFor(unit, player)
		if strLevel then
			s.nThreat, s.strThreatColor = nPct, cfg[strLevel]
			if cfg.strThreat == "bar" then s.strBarColor = cfg[strLevel] else s.strEdgeColor = cfg[strLevel] end
		end
	end
	if s.bVulnerable then s.strBarColor = cfg.cVulnerable end
	self:ReadAuras(s, unit, player)
end

-- ---- Takte --------------------------------------------------------------------------------
function NexPlates:UpdateUnit(id, unit, player, target, bInGroup)
	if not unit:IsValid() then
		self.tUnits[id] = nil
		self:Release(id)
		return
	end
	local cfg = self.cfg
	local bTarget = target ~= nil and unit == target
	local eDisposition = unit:GetDispositionTo(player)
	local strMode = self:ModeFor(unit, player, bTarget, eDisposition)
	if strMode == "off" then self:Release(id); return end
	local p = self.tPlates[id] or self:Acquire(id, unit)

	-- Beritten hängt die Plakette am Reittier, sonst steckt sie im Kopf.
	local unitAnchor = unit:IsMounted() and unit:GetUnitMount() or unit
	if p.unitAnchor ~= unitAnchor then p.unitAnchor = unitAnchor; p.wnd:SetUnit(unitAnchor, 1) end

	local bVisible = p.wnd:IsOnScreen()
	local bOccluded = cfg.strOccluded ~= "show" and p.wnd:IsOccluded()
	if bOccluded and cfg.strOccluded == "hide" and not bTarget then bVisible = false end
	if not bVisible then
		if p.bShown then p.bShown = false; p.wnd:Show(false, true) end
		return
	end

	local s = p.s
	s.strMode = strMode
	if s.hp == nil or strMode ~= "full" then ReadHealth(s, unit) end
	self:ReadSlow(s, unit, player, bTarget, eDisposition, bInGroup)

	if p.nConfig ~= self.nConfig then
		p.nConfig = self.nConfig
		p.bRewards = true
		Draw.SetClickable(p, cfg.bClickable)
	end
	Draw.SetScale(p, cfg.nScale * (bTarget and cfg.nTargetScale or 100) / 10000, cfg.nOffsetY)
	local nAlpha = (target ~= nil and not bTarget) and cfg.nOtherAlpha / 100 or 1
	if bOccluded and not bTarget then nAlpha = nAlpha * 0.4 end
	if p.nAlpha ~= nAlpha then p.nAlpha = nAlpha; p.body:SetOpacity(nAlpha) end
	if p.bRewards then p.bRewards = false; self:DrawRewards(p) end
	Draw.Slow(p, cfg, s)
	if not p.bShown then
		p.bShown = true
		self:UpdateFast(p, 0)
		p.wnd:Show(true, true)
	end
	if bTarget and not p.bFront then p.wnd:ToFront() end
	p.bFront = bTarget
end

function NexPlates:OnTick()
	local player = GameLib.GetPlayerUnit()
	if player == nil or not player:IsValid() then return end
	local target = GameLib.GetTargetUnit()
	local bInGroup = GroupLib.InGroup() or GroupLib.InRaid()
	for id, unit in pairs(self.tUnits) do self:UpdateUnit(id, unit, player, target, bInGroup) end
end

function NexPlates:UpdateFast(p, nDelta)
	local s = p.s
	if s.strMode ~= "full" then return end
	ReadHealth(s, p.unit)
	self:ReadCast(s, p.unit)
	Draw.Fast(p, self.cfg, s, nDelta)
end

function NexPlates:OnFrame()
	local nNow = GameLib.GetGameTime()
	local nDelta = max(0, min(0.2, nNow - (self.nLastFrame or nNow)))
	self.nLastFrame = nNow
	for _, p in pairs(self.tPlates) do
		if p.bShown and p.unit:IsValid() then self:UpdateFast(p, nDelta) end
	end
	if self.UpdatePreview then self:UpdatePreview(nDelta) end
end

function NexPlates:OnTargetChanged(unit)
	-- Die Liste gehört zum alten Ziel. Für das neue schickt der Server gleich eine eigene.
	if self.tThreat and (unit == nil or unit:GetId() ~= self.tThreat.idTarget) then self.tThreat = nil end
	self:OnTick()
end

-- ---- Quest- und Belohnungssymbole (Hilfsaddon des Clients) --------------------------------
function NexPlates:OnRewardsChanged()
	for _, p in pairs(self.tPlates) do p.bRewards = true end
end

-- RewardIcons macht das übergebene Fenster je nach Zahl der Symbole breiter, und zwar symmetrisch um
-- seinen Ankerpunkt. Deshalb bekommt es ein eigenes Fenster (Rewards), das mittig in Quest hängt;
-- Draw.lua stellt dann nur noch Quest in der gemeldeten Breite an den Balken.
function NexPlates:DrawRewards(p)
	p.s.nQuest = 0
	if not self.cfg.bQuestIcons or RewardIcons == nil or RewardIcons.GetUnitRewardIconsForm == nil then return end
	local wnd = p.wndRewards
	RewardIcons.GetUnitRewardIconsForm(wnd, p.unit, { bVert = false })
	if next(wnd:GetChildren()) ~= nil and wnd:IsShown() then
		local l, _, r = wnd:GetAnchorOffsets()
		p.s.nQuest = r - l
	end
end

function NexPlates:OnPlateClick(wndHandler, wndControl, eMouseButton)
	if eMouseButton ~= GameLib.CodeEnumInputMouse.Left then return end
	local unit = self.tUnits[wndControl:GetData() or 0]
	if unit and unit:IsValid() then GameLib.SetTargetUnit(unit) end
end

-- ---- Befehle ------------------------------------------------------------------------------
function NexPlates:Print(str)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "NexPlates: " .. str, "")
end

function NexPlates:SetLanguage(str)
	self.tAccount.strLang = str
	self.strLang = str == "auto" and Locale.Detect() or str
	if self.wndOptions then self:RelabelOptions() end
end

function NexPlates:OnSlashCommand(_, strArg)
	strArg = (strArg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local strCmd, strRest = strArg:match("^(%S*)%s*(.-)$")
	strCmd = strCmd:lower()
	if strCmd == "" then
		self:ToggleOptions()
	elseif strCmd == "lang" then
		strRest = strRest:lower()
		if strRest ~= "" then
			if strRest ~= "auto" and not Locale.tStrings[strRest] then self:Print(self:L("PrLangUsage")); return end
			self:SetLanguage(strRest)
		end
		self:Print(self:L("PrLang", self.tAccount.strLang == "auto" and ("auto (" .. self.strLang .. ")") or self.strLang))
	elseif strCmd == "profile" then
		if strRest ~= "" and not self:SetProfile(strRest) then self:Print(self:L("PrNoProfile", strRest)); return end
		if self.wndOptions then self:RelabelOptions() end
		self:Print(self:L("PrProfile", self.strProfile))
	elseif strCmd == "info" then
		self:PrintInfo()
	elseif strCmd == "reset" then
		self:ResetProfile()
		self:Print(self:L("PrReset", self.strProfile))
	else
		self:Print(self:L("PrHelp"))
	end
end

-- Für Fehlermeldungen: was der Client über die sichtbaren Plaketten im Umkreis von 40 m weiß.
function NexPlates:PrintInfo()
	local player = GameLib.GetPlayerUnit()
	if not player then return end
	self:Print(kstrVersion .. ", " .. self.strProfile .. ", strOccluded=" .. self.cfg.strOccluded)
	for id, p in pairs(self.tPlates) do
		local nDist, t = DistanceSq(p.unit, player), p.unit:GetPosition()
		if p.bShown and nDist and nDist < 1600 then
			self:Print(string.format("%s id=%d type=%s dist=%.1f pos=%.1f/%.1f/%.1f stand=%s occluded=%s/%s", p.unit:GetName() or "?", id,
				tostring((p.unit:GetType())), math.sqrt(nDist), t.x, t.y, t.z, tostring((p.unit:GetStandState())),
				tostring((p.wnd:IsOccluded())), tostring((p.unit:IsOccluded()))))
		end
	end
end

function NexPlates:ResetProfile()
	self.tAccount.tProfiles[self.strProfile] = Config.Complete(nil)
	self:ResolveProfile()
	if self.wndOptions then self:RelabelOptions() end
end

NexPlates.kstrVersion = kstrVersion
NexPlates.kstrDefaultProfile = kstrDefaultProfile
NexPlates:Init()
