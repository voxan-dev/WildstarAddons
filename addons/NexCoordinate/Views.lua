-----------------------------------------------------------------------------------------------
-- NexCoordinate: Leiste im Rezeptfenster, Materialliste und Ergebnisfenster
-----------------------------------------------------------------------------------------------
local NexCoordinate = NexCoordinateClass
local Planner = NexCoordinatePlanner
local knMaxHistory = 50

local function Money(n)
	n = math.floor(n or 0)
	if n <= 0 then return "0c" end
	local ar = {}
	for _, t in ipairs({ { 1000000, "p" }, { 10000, "g" }, { 100, "s" }, { 1, "c" } }) do
		local v = math.floor(n / t[1])
		if v > 0 then ar[#ar + 1] = v .. t[2] end
		n = n % t[1]
	end
	return table.concat(ar, " ")
end

-----------------------------------------------------------------------------------------------
-- Leiste im Rezeptfenster der Berufe: Variante, Anzahl, in die Warteschlange
-----------------------------------------------------------------------------------------------

-- Grundrezept und bekannte Varianten; nil, wenn das Rezept nicht auf dem Gitter entsteht
function NexCoordinate:GetChoices(nSchematicId)
	local tInfo = nSchematicId and CraftingLib.GetSchematicInfo(nSchematicId)
	if not tInfo or tInfo.bIsAutoCraft then return nil end
	local tSkill = CraftingLib.GetTradeskillInfo(tInfo.eTradeskillId)
	if not tSkill or not tSkill.bIsCoordinateCrafting then return nil end
	local ar = { { nBaseId = nSchematicId, nGoalId = nSchematicId, strName = tInfo.strName, itemOutput = tInfo.itemOutput } }
	for _, tSub in ipairs(tInfo.tSubRecipes or {}) do
		if tSub.bIsKnown and not tSub.bIsUndiscovered then
			ar[#ar + 1] = { nBaseId = nSchematicId, nGoalId = tSub.nSchematicId, strName = self:SubName(tSub), itemOutput = tSub.itemOutput }
		end
	end
	return ar
end

function NexCoordinate:EmbedBar(nSchematicId)
	local addon = Apollo.GetAddon("TradeskillSchematics")
	local wndMain = addon and addon.wndMain
	if not wndMain or not wndMain:IsValid() then return end
	local wndParent = wndMain:FindChild("RightBottomCraftPreview")
	if not wndParent then return end
	local wndBar = wndParent:FindChild("NexCoordinateBar")
	local arChoices = self:GetChoices(nSchematicId)
	if not arChoices then
		if wndBar then wndBar:Destroy() end
		return
	end
	if not wndBar then
		wndBar = Apollo.LoadForm(self.xmlDoc, "NexCoordinateBar", wndParent, self)
		if not wndBar then return end
		wndBar:ToFront()
	end
	if not self.tBar or self.tBar.nBaseId ~= nSchematicId then
		self.tBar = { nBaseId = nSchematicId, nChoice = 1 }
	end
	self.tBar.arChoices = arChoices
	self.tBar.wnd = wndBar
	self:RefreshBar()
end

function NexCoordinate:RefreshBar()
	local tBar = self.tBar
	if not tBar or not tBar.wnd or not tBar.wnd:IsValid() then return end
	if tBar.nChoice > #tBar.arChoices then tBar.nChoice = 1 end
	local t = tBar.arChoices[tBar.nChoice]
	local wnd = tBar.wnd
	wnd:FindChild("Variant"):SetText(string.format("< %s >  %d/%d", t.strName, tBar.nChoice, #tBar.arChoices))
	wnd:FindChild("Count"):SetText(tostring(self.nCount))
	wnd:FindChild("Add"):SetText(self:L("add"))
end

function NexCoordinate:OnBarVariant()
	if not self.tBar then return end
	self.tBar.nChoice = self.tBar.nChoice % #self.tBar.arChoices + 1
	self:RefreshBar()
end

function NexCoordinate:OnBarCount(wndHandler)
	local nStep = wndHandler:GetName() == "Plus" and 1 or -1
	self.nCount = math.max(1, math.min(999, self.nCount + nStep))
	self:RefreshBar()
	self:Refresh()
end

function NexCoordinate:OnBarAdd()
	local t = self.tBar and self.tBar.arChoices[self.tBar.nChoice]
	if not t then return end
	self:Preselect(t.nBaseId)
	self.tSelected = { nBaseId = t.nBaseId, nGoalId = t.nGoalId, strName = t.strName }
	self.nCatalystId = nil
	self.arQueue[#self.arQueue + 1] = { nBaseId = t.nBaseId, nGoalId = t.nGoalId, strName = t.strName,
		nLeft = self.nCount, nTries = 0, nHits = 0 }
	self:Open()
end

-----------------------------------------------------------------------------------------------
-- Werte je Warteschlangen-Eintrag
-----------------------------------------------------------------------------------------------

-- Trefferchance des ersten Plans; neu Planen unterwegs macht es eher besser
function NexCoordinate:GetChance(tJob)
	if tJob.nGoalId == tJob.nBaseId then return 1 end
	local strKey = tJob.nBaseId .. ":" .. tJob.nGoalId
	self.tChance = self.tChance or {}
	if self.tChance[strKey] == nil then
		local tInfo = CraftingLib.GetSchematicInfo(tJob.nBaseId)
		if not tInfo then return nil end
		local tGoal, arBlockers = self:GetGoal(tJob, tInfo)
		if not tGoal then return nil end
		local nMax = tInfo.nMaxAdditives or 0
		if nMax <= 0 then nMax = 3 end
		local tPlan = Planner.Best(0, 0, tGoal, arBlockers, self:GetAdditives(tInfo), nMax, 1e12)
		self.tChance[strKey] = tPlan and tPlan.nChance or 0
	end
	return self.tChance[strKey]
end

function NexCoordinate:GetIcon(tJob)
	for _, t in ipairs(self:GetChoices(tJob.nBaseId) or {}) do
		if t.nGoalId == tJob.nGoalId then
			return t.itemOutput and t.itemOutput:GetIcon() or ""
		end
	end
	return ""
end

function NexCoordinate:GetCanMake(tJob)
	local tInfo = CraftingLib.GetSchematicInfo(tJob.nBaseId)
	local nCan
	for _, m in pairs(tInfo and tInfo.arMaterials or {}) do
		if (m.nNeeded or 0) > 0 then
			local n = math.floor(m.itemMaterial:GetBackpackCount() / m.nNeeded)
			nCan = nCan and math.min(nCan, n) or n
		end
	end
	return nCan or 0
end

-- Material fuer die ganze Warteschlange; "expect" rechnet Fehlversuche ein
function NexCoordinate:GetMaterials()
	local ar, tById = {}, {}
	for _, tJob in ipairs(self.arQueue) do
		local tInfo = CraftingLib.GetSchematicInfo(tJob.nBaseId)
		local nChance = self.bHitsOnly and self:GetChance(tJob) or 1
		if not nChance or nChance <= 0 then nChance = 1 end
		for _, m in pairs(tInfo and tInfo.arMaterials or {}) do
			if (m.nNeeded or 0) > 0 then
				local nId = m.itemMaterial:GetItemId()
				local t = tById[nId]
				if not t then
					t = { item = m.itemMaterial, nNeed = 0, nExpect = 0 }
					tById[nId] = t
					ar[#ar + 1] = t
				end
				t.nNeed = t.nNeed + m.nNeeded * tJob.nLeft
				t.nExpect = t.nExpect + m.nNeeded * math.ceil(tJob.nLeft / nChance - 0.001)
			end
		end
	end
	return ar
end

-----------------------------------------------------------------------------------------------
-- Materialliste und Ergebnisse (dasselbe Listenfenster)
-----------------------------------------------------------------------------------------------

function NexCoordinate:ListWindow(strField, nX)
	if not self[strField] then
		local wnd = Apollo.LoadForm(self.xmlDoc, "NexCoordinateListForm", nil, self)
		if not wnd then return nil end
		wnd:SetData(strField)
		if nX then wnd:Move(nX, 80, wnd:GetWidth(), wnd:GetHeight()) end
		wnd:Show(false)
		self[strField] = wnd
	end
	return self[strField]
end

function NexCoordinate:ToggleList(strField, nX)
	local wnd = self:ListWindow(strField, nX)
	if not wnd then return end
	if wnd:IsShown() then wnd:Show(false) else wnd:Invoke() self:RefreshLists() end
end

function NexCoordinate:OnMaterials() self:ToggleList("wndMaterials", 20) end
function NexCoordinate:OnResults() self:ToggleList("wndResults", 460) end
function NexCoordinate:OnListClose(wndHandler) wndHandler:GetParent():Show(false) end

function NexCoordinate:OnListClear()
	self.arResults = {}
	self:RefreshLists()
end

local function Line(self, wndList, strIcon, strName, strA, strB, strC, strColor)
	local row = Apollo.LoadForm(self.xmlDoc, "NexCoordinateLine", wndList, self)
	row:FindChild("Icon"):SetSprite(strIcon or "")
	row:FindChild("Name"):SetText(strName)
	row:FindChild("Name"):SetTextColor(strColor or "UI_TextHoloBody")
	row:FindChild("A"):SetText(strA or "")
	row:FindChild("B"):SetText(strB or "")
	row:FindChild("C"):SetText(strC or "")
end

function NexCoordinate:RefreshLists()
	local wnd = self.wndMaterials
	if wnd and wnd:IsShown() then
		local wndList = wnd:FindChild("List")
		wndList:DestroyChildren()
		for _, t in ipairs(self:GetMaterials()) do
			local nHave = t.item:GetBackpackCount()
			Line(self, wndList, t.item:GetIcon(), t.item:GetName(), tostring(nHave), tostring(t.nNeed), tostring(t.nExpect),
				nHave < t.nExpect and "UI_WindowTextRed" or nil)
		end
		wndList:ArrangeChildrenVert(0)
		wnd:FindChild("Title"):SetText(self:L("matTitle"))
		wnd:FindChild("HeadA"):SetText(self:L("have"))
		wnd:FindChild("HeadB"):SetText(self:L("need"))
		wnd:FindChild("HeadC"):SetText(self:L("expect"))
		wnd:FindChild("Footer"):SetText(self:L("expectHint"))
		wnd:FindChild("ClearBtn"):Show(false)
	end
	wnd = self.wndResults
	if wnd and wnd:IsShown() then
		local wndList = wnd:FindChild("List")
		wndList:DestroyChildren()
		local nHits, nAll, nSum = 0, 0, 0
		for _, tCraft in ipairs(self.arResults or {}) do
			local nCost = 0
			for _, a in ipairs(tCraft.arAdds) do nCost = nCost + a.nPrice end
			nAll, nSum = nAll + 1, nSum + nCost
			if tCraft.bHit then nHits = nHits + 1 end
			Line(self, wndList, tCraft.strIcon, tCraft.strName, "", "", self:L(tCraft.bHit and "resHit" or "resMiss"),
				tCraft.bHit and "UI_TextHoloBodyHighlight" or "UI_WindowTextRed")
			for i, a in ipairs(tCraft.arAdds) do
				Line(self, wndList, a.strIcon, i .. ". " .. a.strName, "", "", Money(a.nPrice))
			end
		end
		wndList:ArrangeChildrenVert(0)
		wnd:FindChild("Title"):SetText(self:L("resTitle"))
		wnd:FindChild("HeadA"):SetText("")
		wnd:FindChild("HeadB"):SetText("")
		wnd:FindChild("HeadC"):SetText("")
		wnd:FindChild("Footer"):SetText(string.format(self:L("resTotal"), nHits, nAll, Money(nSum)))
		wnd:FindChild("ClearBtn"):Show(true)
	end
end

-- neueste Herstellung oben
function NexCoordinate:AddResult(tJob, bHit)
	self.arResults = self.arResults or {}
	table.insert(self.arResults, 1, { strName = tJob.strName, strIcon = self:GetIcon(tJob), bHit = bHit, arAdds = self.arAdds or {} })
	self.arResults[knMaxHistory + 1] = nil
	self.arAdds = {}
end
