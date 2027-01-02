-----------------------------------------------------------------------------------------------
-- NexCoordinate: fertigt Koordinatenrezepte (Kochen, Technologie, Architektur) in Serie.
--
-- Du waehlst Rezept oder Variante, Anzahl und optional einen Katalysator, legst das in die
-- Warteschlange und drueckst Start. Das Addon beginnt den Handwerksvorgang, waehlt Zutat fuer
-- Zutat (Planner.lua), stellt fertig und macht mit dem naechsten weiter.
--
-- Zutaten kosten Geld (beim Fertigstellen), Materialien gehen schon beim Start weg.
--
-- Befehle: /nco (Fenster), /nco start, /nco stop, /nco lang [auto|de|en|fr]
-----------------------------------------------------------------------------------------------

require "Window"
require "Apollo"
require "GameLib"
require "ChatSystemLib"
require "CraftingLib"

local kstrVersion = "1.2.0"
local knTick = 0.25          -- Takt der Ablaufsteuerung
local knPause = 1.0          -- Pause zwischen zwei Herstellungen
local knTimeout = 8          -- so lange warten wir auf eine Antwort vom Server
local knMaxCount = 999

local Planner = NexCoordinatePlanner

local ktStrings = {
	en = {
		matTitle = "Materials", have = "Have", need = "Need", expect = "Expected", expectHint = "Expected: including misses, from the hit chance.",
		resTitle = "Craft results", resHit = "Hit", resMiss = "Miss", resTotal = "Hits %d/%d, additives %s",
		btnMat = "Materials", btnRes = "Results", colChance = "%", colCan = "Can", colLeft = "Left",
		add = "Add to queue", start = "Start", stop = "Stop", queue = "Queue (%d)",
		hits = "Count only hits (repeat misses)", selectRecipe = "Pick a recipe on the left",
		noSkill = "No coordinate tradeskill learned (cooking, technologist, architect).",
		catalyst = "Catalyst: %s", none = "none", materials = "Per craft: %s",
		lang = "Language: %s", auto = "Auto",
		idle = "Ready.", empty = "The queue is empty.", stopped = "Stopped. A started craft stays open and is picked up by Start.",
		done = "Queue finished.",
		starting = "Starting %s ...", adding = "%s: additive %s (chance %d%%)", completing = "Completing %s ...",
		hit = "%s: hit", miss = "%s: missed (got the base item or another variant)",
		station = "You are not at a crafting station.", mounted = "Dismount first.",
		bags = "Your bags are full.", other = "Another craft is open. Finish or abandon it first.",
		noStart = "The server did not start the craft (materials missing?).",
		noAdd = "The additive was not accepted (not enough money?).",
		noComplete = "The craft was not completed (bags full? too far from the station?).",
		interrupted = "Crafting was interrupted.", unknownRecipe = "This recipe is no longer known.",
		help = "NexCoordinate %s: /nco (window), /nco start, /nco stop, /nco lang [auto|de|en|fr]",
		menuTip = "Coordinate crafting in series",
	},
	de = {
		matTitle = "Material", have = "Habe", need = "Brauche", expect = "Erwartet", expectHint = "Erwartet: mit den Fehlversuchen nach Trefferchance.",
		resTitle = "Ergebnisse", resHit = "Treffer", resMiss = "Daneben", resTotal = "Treffer %d/%d, Zutaten %s",
		btnMat = "Material", btnRes = "Ergebnisse", colChance = "%", colCan = "Geht", colLeft = "Rest",
		add = "In die Schlange", start = "Start", stop = "Stopp", queue = "Warteschlange (%d)",
		hits = "Nur Treffer zählen (Fehlversuche wiederholen)", selectRecipe = "Links ein Rezept wählen",
		noSkill = "Kein Koordinaten-Beruf gelernt (Kochen, Technologie, Architektur).",
		catalyst = "Katalysator: %s", none = "keiner", materials = "Je Herstellung: %s",
		lang = "Sprache: %s", auto = "Auto",
		idle = "Bereit.", empty = "Die Warteschlange ist leer.", stopped = "Angehalten. Eine begonnene Herstellung bleibt offen, Start macht dort weiter.",
		done = "Warteschlange fertig.",
		starting = "Starte %s ...", adding = "%s: Zutat %s (Chance %d%%)", completing = "Stelle %s fertig ...",
		hit = "%s: getroffen", miss = "%s: daneben (Grundrezept oder andere Variante)",
		station = "Du bist an keiner Werkbank.", mounted = "Erst absteigen.",
		bags = "Deine Taschen sind voll.", other = "Eine andere Herstellung ist offen. Erst beenden oder abbrechen.",
		noStart = "Der Server hat die Herstellung nicht begonnen (Material fehlt?).",
		noAdd = "Die Zutat wurde nicht angenommen (zu wenig Geld?).",
		noComplete = "Nicht fertiggestellt (Taschen voll? zu weit von der Werkbank?).",
		interrupted = "Die Herstellung wurde unterbrochen.", unknownRecipe = "Dieses Rezept ist nicht mehr bekannt.",
		help = "NexCoordinate %s: /nco (Fenster), /nco start, /nco stop, /nco lang [auto|de|en|fr]",
		menuTip = "Koordinatenrezepte in Serie fertigen",
	},
	fr = {
		matTitle = "Matériaux", have = "Stock", need = "Requis", expect = "Prévu", expectHint = "Prévu : ratés compris, selon la chance.",
		resTitle = "Résultats", resHit = "Réussi", resMiss = "Raté", resTotal = "Réussites %d/%d, additifs %s",
		btnMat = "Matériaux", btnRes = "Résultats", colChance = "%", colCan = "Pos.", colLeft = "Reste",
		add = "Ajouter à la file", start = "Démarrer", stop = "Arrêter", queue = "File (%d)",
		hits = "Compter seulement les réussites", selectRecipe = "Choisissez une recette à gauche",
		noSkill = "Aucun métier à coordonnées appris (cuisine, technologie, architecture).",
		catalyst = "Catalyseur : %s", none = "aucun", materials = "Par fabrication : %s",
		lang = "Langue : %s", auto = "Auto",
		idle = "Prêt.", empty = "La file est vide.", stopped = "Arrêté. Une fabrication commencée reste ouverte, Démarrer la reprend.",
		done = "File terminée.",
		starting = "Lancement de %s ...", adding = "%s : additif %s (chance %d%%)", completing = "Finition de %s ...",
		hit = "%s : réussi", miss = "%s : raté (objet de base ou autre variante)",
		station = "Vous n'êtes pas près d'un établi.", mounted = "Descendez d'abord de votre monture.",
		bags = "Vos sacs sont pleins.", other = "Une autre fabrication est ouverte. Terminez-la ou abandonnez-la.",
		noStart = "Le serveur n'a pas lancé la fabrication (matériaux manquants ?).",
		noAdd = "L'additif n'a pas été accepté (pas assez d'argent ?).",
		noComplete = "Fabrication non terminée (sacs pleins ? trop loin de l'établi ?).",
		interrupted = "La fabrication a été interrompue.", unknownRecipe = "Cette recette n'est plus connue.",
		help = "NexCoordinate %s : /nco (fenêtre), /nco start, /nco stop, /nco lang [auto|de|en|fr]",
		menuTip = "Fabrication à coordonnées en série",
	},
}
local ktLangNames = { de = "Deutsch", en = "English", fr = "Français" }
local karLangCycle = { "auto", "de", "en", "fr" }

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 3 then return "fr" elseif nId == 1 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
end

local NexCoordinate = {}

_G.NexCoordinateClass = NexCoordinate

function NexCoordinate:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.arQueue = {}       -- { nBaseId, nGoalId, strName, nLeft, nCatalystId, nTries, nHits }
	o.bHitsOnly = true
	o.nCount = 1
	o.strLangSetting = "auto"
	o.strLang = "en"
	return o
end

function NexCoordinate:Init()
	Apollo.RegisterAddon(self, true, "NexCoordinate", {})
end

function NexCoordinate:L(strKey)
	local t = ktStrings[self.strLang] or ktStrings.en
	return t[strKey] or ktStrings.en[strKey] or strKey
end

function NexCoordinate:ApplyLanguageSetting()
	self.strLang = ktStrings[self.strLangSetting] and self.strLangSetting or DetectLanguage()
end

function NexCoordinate:Print(str)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, str, "NexCoordinate")
end

function NexCoordinate:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexCoordinate.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexCoordinate:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end
	Apollo.RegisterSlashCommand("nco", "OnSlash", self)
	Apollo.RegisterSlashCommand("nexcoordinate", "OnSlash", self)
	Apollo.RegisterEventHandler("GenericEvent_StartCraftingGrid", "OnCarbineGrid", self)
	Apollo.RegisterEventHandler("CraftingInterrupted", "OnInterrupted", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnMenuReady", self)
	Apollo.RegisterEventHandler("NexCoordinate_Toggle", "Toggle", self)
	self:OnMenuReady()
	self.timer = ApolloTimer.Create(knTick, true, "OnTick", self)
	self.timer:Stop()
	self.watch = ApolloTimer.Create(0.5, true, "Embed", self)
end

-----------------------------------------------------------------------------------------------
-- Knopf in den Standardfenstern. Carbine baut sie bei jedem Oeffnen neu, darum nachschauen.
-----------------------------------------------------------------------------------------------

function NexCoordinate:AttachButton(wndParent, strSource)
	if not wndParent or wndParent:FindChild("NexCoordinateButton") then return end
	local wnd = Apollo.LoadForm(self.xmlDoc, "NexCoordinateButton", wndParent, self)
	if wnd then wnd:FindChild("Open"):SetData(strSource) end
end

-- Das in der Berufeliste angeklickte Rezept
local function ListSchematic()
	local addon = Apollo.GetAddon("TradeskillSchematics")
	local wndRight = addon and addon.wndMain and addon.wndMain:IsValid() and addon.wndMain:FindChild("RightSide")
	local tData = wndRight and wndRight:GetData()
	return tData and tData.nSchematicId
end

function NexCoordinate:Embed()
	self:AttachButton(Apollo.FindWindowByName("TradeskillContainerForm"), "list")
	self:EmbedBar(ListSchematic())
	local grid = Apollo.GetAddon("CraftingGrid")
	if grid and grid.wndMain and grid.wndMain:IsValid() then
		self:AttachButton(grid.wndMain:FindChild("CraftingGridForm"), "grid")
	end
end

function NexCoordinate:Preselect(nSchematicId)
	local tInfo = nSchematicId and CraftingLib.GetSchematicInfo(nSchematicId)
	if self.strState or not tInfo then return end
	self.eTradeskill = tInfo.eTradeskillId    -- Refresh faellt zurueck, wenn es kein Gitterberuf ist
	self.tSelected = nil
	for _, t in ipairs(self:GetTradeskills()) do
		if t.eId == tInfo.eTradeskillId then
			self.tSelected = { nBaseId = nSchematicId, nGoalId = nSchematicId, strName = tInfo.strName }
		end
	end
end

function NexCoordinate:OnEmbedButton(wndHandler)
	local nId
	if wndHandler:GetData() == "grid" then nId = self.nGridSchematic else nId = ListSchematic() end
	self:Preselect(nId)
	self:Open()
end

function NexCoordinate:OnMenuReady()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexCoordinate",
		{ "NexCoordinate_Toggle", "", "IconSprites:Icon_Achievement_UI_Tradeskills_Cooking" })
end

function NexCoordinate:OnConfigure() self:Open() end

function NexCoordinate:OnSlash(_, strArg)
	local strCmd, strRest = string.match(strArg or "", "^%s*(%S*)%s*(%S*)")
	strCmd = string.lower(strCmd or "")
	if strCmd == "" then
		self:Toggle()
	elseif strCmd == "start" then
		self:Start()
	elseif strCmd == "stop" then
		self:Stop("stopped")
	elseif strCmd == "lang" then
		strRest = string.lower(strRest or "")
		if strRest == "auto" or ktStrings[strRest] then self:SetLanguage(strRest)
		else self:Print(string.format(self:L("help"), kstrVersion)) end
	else
		self:Print(string.format(self:L("help"), kstrVersion))
	end
end

function NexCoordinate:SetLanguage(strSetting)
	self.strLangSetting = strSetting
	self:ApplyLanguageSetting()
	self:Refresh()
end

-----------------------------------------------------------------------------------------------
-- Speichern (je Charakter: Berufe und Rezepte sind je Charakter)
-----------------------------------------------------------------------------------------------

function NexCoordinate:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	local t = { nVersion = 1, arQueue = self.arQueue, bHitsOnly = self.bHitsOnly, strLang = self.strLangSetting }
	if self.wnd then
		local l, top = self.wnd:GetPos()
		t.tPos = { l, top }
	else
		t.tPos = self.tPos
	end
	return t
end

function NexCoordinate:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character or type(tData) ~= "table" then return end
	if type(tData.arQueue) == "table" then self.arQueue = tData.arQueue end
	if tData.bHitsOnly ~= nil then self.bHitsOnly = tData.bHitsOnly == true end
	if tData.strLang == "auto" or ktStrings[tData.strLang or ""] then
		self.strLangSetting = tData.strLang
		self:ApplyLanguageSetting()
	end
	self.tPos = tData.tPos
end

-----------------------------------------------------------------------------------------------
-- Rezepte
-----------------------------------------------------------------------------------------------

function NexCoordinate:GetTradeskills()
	local ar = {}
	for _, t in ipairs(CraftingLib.GetKnownTradeskills() or {}) do
		local tInfo = CraftingLib.GetTradeskillInfo(t.eId)
		if tInfo and tInfo.bIsCoordinateCrafting then
			ar[#ar + 1] = { eId = t.eId, strName = tInfo.strName or t.strName }
		end
	end
	return ar
end

-- Grundrezepte und ihre bekannten Varianten, flach als Liste
function NexCoordinate:GetRecipes(eTradeskill)
	local ar = {}
	for _, t in ipairs(CraftingLib.GetSchematicList(eTradeskill, nil, nil, false) or {}) do
		local tInfo = CraftingLib.GetSchematicInfo(t.nSchematicId)
		if tInfo and not tInfo.bIsAutoCraft and (tInfo.nParentSchematicId or 0) == 0 then
			ar[#ar + 1] = { nBaseId = t.nSchematicId, nGoalId = t.nSchematicId, strName = tInfo.strName, eTier = tInfo.eTier or 0 }
		end
	end
	table.sort(ar, function(a, b)
		if a.eTier ~= b.eTier then return a.eTier < b.eTier end
		return a.strName < b.strName
	end)
	local arFlat = {}
	for _, tBase in ipairs(ar) do
		arFlat[#arFlat + 1] = tBase
		for _, tSub in ipairs(CraftingLib.GetSchematicInfo(tBase.nBaseId).tSubRecipes or {}) do
			if tSub.bIsKnown and not tSub.bIsUndiscovered then
				arFlat[#arFlat + 1] = { nBaseId = tBase.nBaseId, nGoalId = tSub.nSchematicId, strName = self:SubName(tSub), bSub = true }
			end
		end
	end
	return arFlat
end

function NexCoordinate:SubName(tSub)
	if tSub.strName then return tSub.strName end
	return tSub.itemOutput and tSub.itemOutput:GetName() or tostring(tSub.nSchematicId)
end

-- Ziel-Kreis und die Kreise, die Vorrang haben. Jedes Mal frisch gelesen.
function NexCoordinate:GetGoal(tJob, tInfo)
	local arSubs = {}
	for _, tSub in ipairs(tInfo.tSubRecipes or {}) do
		if tSub.bIsKnown and not tSub.bIsUndiscovered then arSubs[#arSubs + 1] = tSub end
	end
	table.sort(arSubs, function(a, b) return a.nSchematicId < b.nSchematicId end)
	local arBlockers = {}
	for _, tSub in ipairs(arSubs) do
		local t = { x = tSub.fVectorX, y = tSub.fVectorY, r = tSub.fRadius }
		if tSub.nSchematicId == tJob.nGoalId then return t, arBlockers end
		arBlockers[#arBlockers + 1] = t
	end
	return nil, arBlockers
end

-----------------------------------------------------------------------------------------------
-- Zutaten und Katalysatoren
-----------------------------------------------------------------------------------------------

function NexCoordinate:GetAdditives(tInfo)
	local ar = {}
	for _, item in pairs(CraftingLib.GetAvailableAdditives(tInfo.eTradeskillId, tInfo.nSchematicId) or {}) do
		local tAdd = item:GetAdditiveInfo()
		if tAdd and (tAdd.fVectorX ~= 0 or tAdd.fVectorY ~= 0) then
			local money = item:GetBuyPrice()
			ar[#ar + 1] = { x = tAdd.fVectorX, y = tAdd.fVectorY, r = tAdd.fRadius or 0,
				nPrice = money and money:GetAmount() or 0, item = item }
		end
	end
	return ar
end

-- nur globale Katalysatoren, die man besitzt
function NexCoordinate:GetCatalysts(eTradeskill, nSchematicId)
	local ar = {}
	for _, t in pairs(CraftingLib.GetAvailableCatalysts(eTradeskill, nSchematicId) or {}) do
		local item = t.itemCatalyst
		if item and item:GetGlobalCatalystInfo() then
			ar[#ar + 1] = { nId = item:GetItemId(), item = item, nCount = t.nCount }
		end
	end
	table.sort(ar, function(a, b) return a.nId < b.nId end)
	return ar
end

function NexCoordinate:FindCatalyst(tJob, tInfo)
	if not tJob.nCatalystId then return nil end
	for _, t in ipairs(self:GetCatalysts(tInfo.eTradeskillId, tJob.nBaseId)) do
		if t.nId == tJob.nCatalystId then return t.item end
	end
	return nil
end

-----------------------------------------------------------------------------------------------
-- Ablauf (Zustandsautomat, alle knTick Sekunden ein Schritt)
--
-- "next" -> "starting" -> "plan" <-> "adding" -> "completing" -> "pause" -> "next"
-----------------------------------------------------------------------------------------------

function NexCoordinate:Start()
	if self.strState then return end
	self:Open()    -- nie unsichtbar arbeiten
	if #self.arQueue == 0 then return self:SetStatus(self:L("empty")) end
	self.strState = "next"
	self.timer:Start()
	self:Refresh()
end

function NexCoordinate:Stop(strKey)
	self.strState = nil
	if self.timer then self.timer:Stop() end
	if strKey then
		self:SetStatus(self:L(strKey))
		self:Print(self:L(strKey))
	end
	self:Refresh()
end

function NexCoordinate:OnInterrupted()
	if self.strState == "completing" or self.strState == "adding" then self:Stop("interrupted") end
end

local function CurrentCraft()
	local t = CraftingLib.GetCurrentCraft()
	if t and t.nSchematicId and t.nSchematicId ~= 0 then return t end
	return nil
end

function NexCoordinate:Wait(strState)
	self.strState = strState
	self.nWaited = 0
end

function NexCoordinate:TimedOut()
	self.nWaited = (self.nWaited or 0) + knTick
	return self.nWaited >= knTimeout
end

function NexCoordinate:OnTick()
	if not self.strState then return end
	local tJob = self.arQueue[1]
	if not tJob then
		self:Stop("done")
		return
	end
	local fn = self["Step_" .. self.strState]
	fn(self, tJob, CurrentCraft())
end

function NexCoordinate:Step_next(tJob, tCraft)
	local tInfo = CraftingLib.GetSchematicInfo(tJob.nBaseId)
	if not tInfo then return self:Stop("unknownRecipe") end
	if not CraftingLib.IsAtCraftingStation() then return self:Stop("station") end
	if tCraft then
		if tCraft.nSchematicId ~= tJob.nBaseId then return self:Stop("other") end
		self.strState = "plan"    -- begonnene Herstellung weiterfuehren
		return
	end
	self.nSpent, self.arAdds = 0, {}
	local unit = GameLib.GetPlayerUnit()
	if unit and unit:IsMounted() then return self:Stop("mounted") end
	if unit and unit:IsCasting() then return end
	if GameLib.GetEmptyInventorySlots() == 0 then return self:Stop("bags") end
	self:SetStatus(string.format(self:L("starting"), tJob.strName))
	CraftingLib.CraftItem(tJob.nBaseId, self:FindCatalyst(tJob, tInfo))
	self:Wait("starting")
end

function NexCoordinate:Step_starting(tJob, tCraft)
	if tCraft and tCraft.nSchematicId == tJob.nBaseId then
		self.strState = "plan"
	elseif self:TimedOut() then
		self:Stop("noStart")
	end
end

function NexCoordinate:Step_plan(tJob, tCraft)
	if not tCraft then return self:Stop("interrupted") end
	local tInfo = CraftingLib.GetSchematicInfo(tJob.nBaseId)
	local x, y = tCraft.fVectorX or 0, tCraft.fVectorY or 0
	local tGoal, arBlockers = self:GetGoal(tJob, tInfo)
	local bHit
	if tJob.nGoalId == tJob.nBaseId then
		bHit = true
		for _, t in ipairs(arBlockers) do
			if Planner.Inside(x, y, t) then bHit = false end
		end
	else
		if not tGoal then return self:Stop("unknownRecipe") end
		bHit = Planner.Inside(x, y, tGoal, arBlockers)
	end
	-- der Client sagt selbst, auf welcher Variante der Cursor liegt
	local nSub = tCraft.nSubSchematicId or 0
	if nSub ~= 0 then bHit = nSub == tJob.nGoalId end

	if not bHit and tJob.nGoalId ~= tJob.nBaseId then
		local nMax = tInfo.nMaxAdditives or 0
		if nMax <= 0 then nMax = 3 end
		local nUsed = tCraft.nAdditiveCount or 0
		-- Zutaten werden erst beim Fertigstellen bezahlt: die schon gewaehlten abziehen
		local money = GameLib.GetPlayerCurrency()
		local nBudget = (money and money:GetAmount() or 0) - (self.nSpent or 0)
		local tPlan = Planner.Best(x, y, tGoal, arBlockers, self:GetAdditives(tInfo), nMax - nUsed, nBudget)
		if tPlan then
			self.nAdditives = nUsed
			self.nSpent = (self.nSpent or 0) + tPlan.tFirst.nPrice
			self:SetStatus(string.format(self:L("adding"), tJob.strName, tPlan.tFirst.item:GetName(), math.floor(tPlan.nChance * 100 + 0.5)))
			self.arAdds = self.arAdds or {}
			self.arAdds[#self.arAdds + 1] = { strName = tPlan.tFirst.item:GetName(), strIcon = tPlan.tFirst.item:GetIcon(), nPrice = tPlan.tFirst.nPrice }
			CraftingLib.AddAdditive(tPlan.tFirst.item)
			return self:Wait("adding")
		end
	end

	-- fertigstellen: getroffen, keine Plaetze mehr oder nichts hilft
	self.bHit = bHit
	self:SetStatus(string.format(self:L("completing"), tJob.strName))
	CraftingLib.CompleteCraft()
	self:Wait("completing")
end

function NexCoordinate:Step_adding(tJob, tCraft)
	if not tCraft then return self:Stop("interrupted") end
	if (tCraft.nAdditiveCount or 0) > self.nAdditives then
		self.strState = "plan"
	elseif self:TimedOut() then
		self:Stop("noAdd")
	end
end

function NexCoordinate:Step_completing(tJob, tCraft)
	if tCraft then
		if self:TimedOut() then self:Stop("noComplete") end
		return
	end
	self.nSpent = 0
	tJob.nTries = (tJob.nTries or 0) + 1
	if self.bHit then
		tJob.nHits = (tJob.nHits or 0) + 1
		self:Print(string.format(self:L("hit"), tJob.strName))
	else
		self:Print(string.format(self:L("miss"), tJob.strName))
	end
	self:AddResult(tJob, self.bHit)
	if self.bHit or not self.bHitsOnly then tJob.nLeft = tJob.nLeft - 1 end
	if tJob.nLeft <= 0 then table.remove(self.arQueue, 1) end
	self:Refresh()
	if #self.arQueue == 0 then return self:Stop("done") end
	self:Wait("pause")
end

function NexCoordinate:Step_pause()
	self.nWaited = self.nWaited + knTick
	if self.nWaited >= knPause then self.strState = "next" end
end

-----------------------------------------------------------------------------------------------
-- Fenster
-----------------------------------------------------------------------------------------------

function NexCoordinate:Toggle()
	if self.wnd and self.wnd:IsShown() then self.wnd:Close() else self:Open() end
end

function NexCoordinate:Open()
	if not self.wnd then
		self.wnd = Apollo.LoadForm(self.xmlDoc, "NexCoordinateForm", nil, self)
		if not self.wnd then return end
		if self.tPos then
			self.wnd:Move(self.tPos[1], self.tPos[2], self.wnd:GetWidth(), self.wnd:GetHeight())
		end
	end
	self.tChance = nil
	self.wnd:Invoke()
	self:Refresh()
end

function NexCoordinate:OnClose() self.wnd:Close() end

-- Fenster zu heisst: aufhoeren. Sonst wuerde unsichtbar weiter Geld ausgegeben.
function NexCoordinate:OnWindowClosed()
	if self.strState then self:Stop("stopped") end
end

-- Oeffnet der Spieler das normale Gitter-Fenster, merken wir uns das Rezept
function NexCoordinate:OnCarbineGrid(nSchematicId)
	self.nGridSchematic = nSchematicId
	if not self.wnd or not self.wnd:IsShown() then return end
	self:Preselect(nSchematicId)
	self:Refresh()
end

function NexCoordinate:SetStatus(str)
	self.strStatus = str
	if self.wnd then self.wnd:FindChild("Status"):SetText(str) end
end

function NexCoordinate:Refresh()
	self:RefreshLists()
	local wnd = self.wnd
	if not wnd or not wnd:IsShown() then return end

	local arSkills = self:GetTradeskills()
	local bKnown = false
	for _, t in ipairs(arSkills) do
		if t.eId == self.eTradeskill then bKnown = true end
	end
	if not bKnown then self.eTradeskill = arSkills[1] and arSkills[1].eId end
	for i = 1, 3 do
		local btn = wnd:FindChild("Trade" .. i)
		local t = arSkills[i]
		btn:Show(t ~= nil)
		if t then
			btn:SetText((t.eId == self.eTradeskill and "> " or "") .. t.strName)
			btn:SetData(t.eId)
		end
	end

	local wndRecipes = wnd:FindChild("Recipes")
	local nScroll = wndRecipes:GetVScrollPos()
	wndRecipes:DestroyChildren()
	for _, t in ipairs(self.eTradeskill and self:GetRecipes(self.eTradeskill) or {}) do
		local row = Apollo.LoadForm(self.xmlDoc, "NexCoordinateRecipeRow", wndRecipes, self)
		local bSel = self.tSelected and self.tSelected.nGoalId == t.nGoalId
		local wndName = row:FindChild("Name")
		wndName:SetText((t.bSub and "      " or "") .. (bSel and "> " or "") .. t.strName)
		wndName:SetTextColor(bSel and "UI_TextHoloTitle" or (t.bSub and "UI_TextHoloBodyHighlight" or "UI_TextHoloBody"))
		row:FindChild("Pick"):SetData(t)
	end
	wndRecipes:ArrangeChildrenVert(0)
	wndRecipes:SetVScrollPos(nScroll)

	self:RefreshDetails(arSkills)
	self:RefreshQueue()
end

function NexCoordinate:RefreshDetails(arSkills)
	local wnd = self.wnd
	local t = self.tSelected
	local tInfo = t and CraftingLib.GetSchematicInfo(t.nBaseId)
	local strMaterials = ""
	if tInfo then
		local ar = {}
		for _, m in pairs(tInfo.arMaterials or {}) do
			if (m.nNeeded or 0) > 0 then
				ar[#ar + 1] = (m.nNeeded * self.nCount) .. "x " .. m.itemMaterial:GetName()
			end
		end
		strMaterials = string.format(self:L("materials"), table.concat(ar, ", "))
	end
	wnd:FindChild("Selected"):SetText(t and t.strName or (#arSkills == 0 and self:L("noSkill") or self:L("selectRecipe")))
	wnd:FindChild("Materials"):SetText(strMaterials)
	wnd:FindChild("Count"):SetText(tostring(self.nCount))
	local strCatalyst = self:L("none")
	if tInfo and self.nCatalystId then
		for _, c in ipairs(self:GetCatalysts(tInfo.eTradeskillId, t.nBaseId)) do
			if c.nId == self.nCatalystId then strCatalyst = c.item:GetName() .. " (" .. c.nCount .. ")" end
		end
	end
	wnd:FindChild("CatalystBtn"):SetText(string.format(self:L("catalyst"), strCatalyst))
	wnd:FindChild("AddBtn"):SetText(self:L("add"))
	wnd:FindChild("AddBtn"):Enable(t ~= nil)
end

function NexCoordinate:RefreshQueue()
	local wnd = self.wnd
	local wndQueue = wnd:FindChild("Queue")
	wndQueue:DestroyChildren()
	for i, t in ipairs(self.arQueue) do
		local row = Apollo.LoadForm(self.xmlDoc, "NexCoordinateQueueRow", wndQueue, self)
		row:FindChild("Icon"):SetSprite(self:GetIcon(t))
		local strStats = (t.nTries or 0) > 0 and ("  (" .. (t.nHits or 0) .. "/" .. t.nTries .. ")") or ""
		row:FindChild("Name"):SetText(t.strName .. strStats)
		local nChance = self:GetChance(t)
		row:FindChild("Chance"):SetText(nChance and (math.floor(nChance * 100 + 0.5) .. "%") or "?")
		local nCan = self:GetCanMake(t)
		row:FindChild("Can"):SetText(tostring(nCan))
		row:FindChild("Can"):SetTextColor(nCan >= t.nLeft and "UI_TextHoloBodyHighlight" or "UI_WindowTextRed")
		row:FindChild("Left"):SetText(tostring(t.nLeft))
		row:FindChild("Up"):SetData(i)
		row:FindChild("Remove"):SetData(i)
	end
	wndQueue:ArrangeChildrenVert(0)
	wnd:FindChild("QueueLabel"):SetText(string.format(self:L("queue"), #self.arQueue))
	for _, str in ipairs({ "colChance", "colCan", "colLeft" }) do wnd:FindChild(str):SetText(self:L(str)) end
	wnd:FindChild("MaterialsBtn"):SetText(self:L("btnMat"))
	wnd:FindChild("ResultsBtn"):SetText(self:L("btnRes"))
	wnd:FindChild("HitsLabel"):SetText(self:L("hits"))
	wnd:FindChild("HitsCheck"):SetCheck(self.bHitsOnly)
	wnd:FindChild("StartBtn"):SetText(self:L(self.strState and "stop" or "start"))
	local strSetting = self.strLangSetting
	local strName = strSetting == "auto" and (self:L("auto") .. " (" .. ktLangNames[self.strLang] .. ")") or ktLangNames[strSetting]
	wnd:FindChild("LangBtn"):SetText(string.format(self:L("lang"), strName))
	wnd:FindChild("Status"):SetText(self.strStatus or self:L("idle"))
end

function NexCoordinate:OnTradeskill(wndHandler)
	self.eTradeskill = wndHandler:GetData()
	self:Refresh()
end

function NexCoordinate:OnPickRecipe(wndHandler)
	self.tSelected = wndHandler:GetData()
	self.nCatalystId = nil
	self:Refresh()
end

function NexCoordinate:OnCount(wndHandler)
	local nStep = ({ Minus10 = -10, Minus1 = -1, Plus1 = 1, Plus10 = 10 })[wndHandler:GetName()]
	self.nCount = math.max(1, math.min(knMaxCount, self.nCount + nStep))
	self:Refresh()
end

function NexCoordinate:OnCatalyst()
	local t = self.tSelected
	if not t then return end
	local tInfo = CraftingLib.GetSchematicInfo(t.nBaseId)
	local ar = self:GetCatalysts(tInfo.eTradeskillId, t.nBaseId)
	local nNext = 1
	for i, c in ipairs(ar) do
		if c.nId == self.nCatalystId then nNext = i + 1 end
	end
	self.nCatalystId = ar[nNext] and ar[nNext].nId or nil
	self:Refresh()
end

function NexCoordinate:OnAdd()
	local t = self.tSelected
	if not t then return end
	self.arQueue[#self.arQueue + 1] = { nBaseId = t.nBaseId, nGoalId = t.nGoalId, strName = t.strName,
		nLeft = self.nCount, nCatalystId = self.nCatalystId, nTries = 0, nHits = 0 }
	self:Refresh()
end

-- Waehrend des Ablaufs bleibt der erste Eintrag, wo er ist: seine Herstellung laeuft gerade
function NexCoordinate:OnQueueUp(wndHandler)
	local i = wndHandler:GetData()
	if i <= 1 or (self.strState and i == 2) then return end
	self.arQueue[i - 1], self.arQueue[i] = self.arQueue[i], self.arQueue[i - 1]
	self:Refresh()
end

function NexCoordinate:OnQueueRemove(wndHandler)
	local i = wndHandler:GetData()
	if self.strState and i == 1 then self:Stop("stopped") end
	table.remove(self.arQueue, i)
	self:Refresh()
end

function NexCoordinate:OnHitsCheck(wndHandler)
	self.bHitsOnly = wndHandler:IsChecked()
end

function NexCoordinate:OnStart()
	if self.strState then self:Stop("stopped") else self:Start() end
end

function NexCoordinate:OnLang()
	local nNext = 1
	for i, str in ipairs(karLangCycle) do
		if str == self.strLangSetting then nNext = i % #karLangCycle + 1 end
	end
	self:SetLanguage(karLangCycle[nNext])
end

local NexCoordinateInst = NexCoordinate:new()
NexCoordinateInst:Init()
_G.NexCoordinateInstance = NexCoordinateInst
