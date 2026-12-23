-----------------------------------------------------------------------------------------------
-- NexSuite: Optionsfenster (/ns, Esc -> Konfigurieren -> NexSuite, Suite-Menue -> Optionen)
--   oben:  ein Haken je Modul, mit Beschreibung und Zustand (an / aus / altes Addon installiert)
--   unten: Gruppieren im Interface-Menue an/aus und die Gruppenliste (Name + Praefix)
-- Alles wirkt sofort, ohne /reloadui.
-----------------------------------------------------------------------------------------------

local Suite = NexSuite

local ktStatusColor = {
	on = "ff3dd68c", off = "UI_TextHoloBody", legacy = "ffffb347", error = "ffff5c5c",
}

-- Feste Texte des Optionsfensters setzen (auch beim Sprachwechsel).
function Suite:LabelOptions()
	local wnd = self.wndOptions
	if not (wnd and wnd:IsValid()) then return end
	local L = self.L
	wnd:FindChild("HeadModules"):SetText(L.optModules)
	wnd:FindChild("HeadMenu"):SetText(L.optMenu)
	wnd:FindChild("GroupCheck"):SetText(L.optGroup)
	wnd:FindChild("GroupCheck"):SetTooltip(L.optGroupTip)
	wnd:FindChild("LabelName"):SetText(L.groupName)
	wnd:FindChild("LabelPrefix"):SetText(L.groupPrefix)
	wnd:FindChild("BtnAddGroup"):SetText(L.groupAdd)
	wnd:FindChild("BtnResetGroups"):SetText(L.groupReset)
	wnd:FindChild("BtnLang"):SetText(L.lang .. ": " .. self:LangName(self.tSettings.strLangSetting))
	wnd:FindChild("BtnLang"):SetTooltip(L.langTip)
	wnd:FindChild("Footer"):SetText(string.format(L.footer, self.kstrVersion))
end

-- Nach einem Sprachwechsel: Fenster neu beschriften und Listen neu aufbauen.
function Suite:RelabelOptions()
	local wnd = self.wndOptions
	if not (wnd and wnd:IsValid()) then return end
	self:LabelOptions()
	self:RefreshOptions(true)
end

function Suite:ToggleOptions(bShow)
	if not self.xmlDoc then return end
	if not (self.wndOptions and self.wndOptions:IsValid()) then
		local wnd = Apollo.LoadForm(self.xmlDoc, "BSOptions", nil, self)
		self.wndOptions = wnd
		self:LabelOptions()
		wnd:Show(false, true)
	end
	if bShow == nil then bShow = not self.wndOptions:IsShown() end
	if bShow then
		self:RefreshOptions(true)
		self.wndOptions:Invoke()
	else
		self.wndOptions:Close()
	end
end

function Suite:OnOptionsClose()
	if self.wndOptions and self.wndOptions:IsValid() then self.wndOptions:Close() end
end

-- bRebuild: auch die Gruppenliste neu aufbauen (nicht waehrend der Spieler darin tippt)
function Suite:RefreshOptions(bRebuild)
	local wnd = self.wndOptions
	if not (wnd and wnd:IsValid()) then return end
	if not bRebuild and not wnd:IsShown() then return end

	local wndList = wnd:FindChild("ModuleList")
	wndList:DestroyChildren()
	for _, strName in ipairs(self.arOrder) do
		local mod = self.tModules[strName]
		local wndRow = Apollo.LoadForm(self.xmlDoc, "BSModuleRow", wndList, self)
		local wndCheck = wndRow:FindChild("Check")
		wndCheck:SetText(self:Text(mod.tTitle))
		wndCheck:SetCheck(self:WantsEnabled(mod))
		wndCheck:SetData(strName)
		wndRow:FindChild("Desc"):SetText(self:Text(mod.tDesc))
		local strStatus = self:Status(mod)
		local strText = ({ on = self.L.stOn, off = self.L.stOff, legacy = self.L.stLegacy, error = self.L.stError })[strStatus]
		local wndStatus = wndRow:FindChild("Status")
		wndStatus:SetText(strText)
		wndStatus:SetTextColor(ktStatusColor[strStatus])
		if strStatus == "error" then wndStatus:SetTooltip(mod.strError or "") end
	end
	wndList:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop)

	local strState = self:MenuState()
	local wndGroupCheck = wnd:FindChild("GroupCheck")
	wndGroupCheck:SetCheck(self.tSettings.bGroupMenu)
	wndGroupCheck:Enable(strState ~= "unavailable")
	wnd:FindChild("MenuStatus"):SetText(({ active = self.L.menuActive, off = self.L.menuOff, unavailable = self.L.menuUnavailable })[strState])

	if bRebuild then self:RebuildGroupRows() end
	self:UpdateGroupCounts()
end

function Suite:RebuildGroupRows()
	local wndList = self.wndOptions:FindChild("GroupList")
	wndList:DestroyChildren()
	for nIndex, tGroup in ipairs(self:GetGroups()) do
		local wndRow = Apollo.LoadForm(self.xmlDoc, "BSGroupRow", wndList, self)
		wndRow:SetData(nIndex)
		wndRow:FindChild("Name"):SetText(tGroup.strName or "")
		wndRow:FindChild("Prefix"):SetText(tGroup.strPrefix or "")
		wndRow:FindChild("BtnDelete"):SetTooltip(self.L.groupDelete)
	end
	wndList:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop)
end

-- Anzahl passender Eintraege je Gruppe (auch Gruppen mit nur einem Eintrag)
function Suite:UpdateGroupCounts()
	local iml = self.imlHooked
	local tCount = {}
	local arGroups = self:GetGroups()
	if iml and type(iml.tMenuData) == "table" then
		local tGroupKeys = self.tMenuGroupKeys or {}
		for strKey in pairs(iml.tMenuData) do
			if not tGroupKeys[strKey] and strKey ~= self.L.suite then
				for nIndex, tGroup in ipairs(arGroups) do
					local strPrefix = tGroup.strPrefix or ""
					if strPrefix ~= "" and string.lower(string.sub(strKey, 1, string.len(strPrefix))) == string.lower(strPrefix) then
						tCount[nIndex] = (tCount[nIndex] or 0) + 1
						break
					end
				end
			end
		end
	end
	for _, wndRow in ipairs(self.wndOptions:FindChild("GroupList"):GetChildren()) do
		local nIndex = wndRow:GetData()
		wndRow:FindChild("Count"):SetText(iml and string.format(self.L.groupCount, tCount[nIndex] or 0) or "")
	end
end

-----------------------------------------------------------------------------------------------
-- Ereignisse aus dem Fenster
-----------------------------------------------------------------------------------------------

function Suite:OnModuleCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:SetModuleEnabled(wndHandler:GetData(), true)
end

function Suite:OnModuleUncheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:SetModuleEnabled(wndHandler:GetData(), false)
end

-- Knopf "Sprache": auto -> de -> en -> fr -> auto
function Suite:OnLangClick()
	local arOrder = { "auto", "de", "en", "fr" }
	local nIndex = 1
	for i, str in ipairs(arOrder) do if str == self.tSettings.strLangSetting then nIndex = i end end
	self:SetLanguageSetting(arOrder[nIndex % #arOrder + 1])
end

function Suite:OnGroupMenuCheck(wndHandler, wndControl)
	self.tSettings.bGroupMenu = true
	self:MenuRefresh()
end

function Suite:OnGroupMenuUncheck(wndHandler, wndControl)
	self.tSettings.bGroupMenu = false
	self:MenuRefresh()
end

function Suite:GroupOfRow(wndControl)
	local wndRow = wndControl:GetParent()
	return self:GetGroups()[wndRow and wndRow:GetData() or 0]
end

function Suite:OnGroupNameChanged(wndHandler, wndControl, strText)
	local tGroup = self:GroupOfRow(wndControl)
	if not tGroup then return end
	tGroup.strName = string.gsub(strText or wndControl:GetText() or "", ":", "")
	self:MenuRefresh()
end

function Suite:OnGroupPrefixChanged(wndHandler, wndControl, strText)
	local tGroup = self:GroupOfRow(wndControl)
	if not tGroup then return end
	tGroup.strPrefix = strText or wndControl:GetText() or ""
	self:MenuRefresh()
end

function Suite:OnGroupDelete(wndHandler, wndControl)
	local wndRow = wndControl:GetParent()
	local nIndex = wndRow and wndRow:GetData()
	if not nIndex then return end
	table.remove(self:GetGroups(), nIndex)
	self:MenuRefresh()
	self:RebuildGroupRows()
	self:UpdateGroupCounts()
end

function Suite:OnGroupAdd()
	table.insert(self:GetGroups(), { strName = "", strPrefix = "" })
	self:RebuildGroupRows()
	self:UpdateGroupCounts()
end

function Suite:OnGroupReset()
	self:ResetGroups()
	self:RebuildGroupRows()
	self:UpdateGroupCounts()
end
