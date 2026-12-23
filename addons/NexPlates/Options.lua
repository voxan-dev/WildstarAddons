-----------------------------------------------------------------------------------------------
-- NexPlates: Optionsfenster mit Live-Vorschau.
-- Die Zeilen entstehen aus Config.tTabs. Die Vorschau ist eine echte Plakette aus Draw.lua, die
-- statt einer Einheit einen kleinen nachgespielten Kampf bekommt.
-----------------------------------------------------------------------------------------------

require "Apollo"
require "AbilityBook"

NexPlatesOptions = {}
local Options = NexPlatesOptions
local Locale, Config, Draw = NexPlatesLocale, NexPlatesConfig, NexPlatesDraw

-- Schriften, die für Plaketten taugen. Angeboten werden nur die, die der Client kennt.
local ktFonts = { "Nameplates", "CRB_Pixel_O", "CRB_InterfaceTiny_BB", "CRB_Interface9_BO", "CRB_Interface10_BO", "CRB_Interface11_BO",
	"CRB_Interface12_BO", "CRB_InterfaceSmall_O", "CRB_InterfaceSmall_BO", "CRB_InterfaceMedium_O", "CRB_InterfaceMedium_BO",
	"CRB_InterfaceLarge_BO", "CRB_HeaderTiny", "CRB_HeaderSmall" }
local ktLangOrder = { "auto", "de", "en", "fr" }
local ktRowForm = { check = "NexP_RowCheck", slider = "NexP_RowSlider", choice = "NexP_RowChoice", font = "NexP_RowChoice", color = "NexP_RowColor" }

function Options:FontList()
	if self.tFontList then return self.tFontList end
	local tKnown, tOut = {}, {}
	for _, font in pairs(Apollo.GetGameFonts() or {}) do tKnown[font.name] = true end
	for _, str in ipairs(ktFonts) do if tKnown[str] then tOut[#tOut + 1] = str end end
	if #tOut == 0 then tOut = { "Nameplates", "CRB_Pixel_O" } end
	self.tFontList = tOut
	return tOut
end

function Options:ToggleOptions()
	if self.wndOptions == nil then
		self.wndOptions = Apollo.LoadForm(self.xmlDoc, "NexP_Options", nil, self)
		self.strTab = "General"
		self.tPreview = Draw.Build(self.xmlDoc, self.wndOptions:FindChild("PreviewPlate"), self)
		self.wndOptions:Show(false, true)
	end
	if self.wndOptions:IsShown() then
		self.wndOptions:Close()
	else
		self:RelabelOptions()
		self.wndOptions:Invoke()
	end
end

function Options:OnCloseOptions()
	self.wndOptions:Close()
end

-- ---- Aufbau -------------------------------------------------------------------------------
function Options:RelabelOptions()
	local w = self.wndOptions
	w:FindChild("Title"):SetText("NexPlates")
	w:FindChild("ProfileLabel"):SetText(self:L("ProfileNow", self.strProfile))
	w:FindChild("PreviewLabel"):SetText(self:L("Preview"))
	local str = self.tAccount.strLang
	w:FindChild("LangButton"):SetText(self:L("LangLabel", str == "auto" and self:L("LangAuto") or str:upper()))
	local wndTabs = w:FindChild("Tabs")
	wndTabs:DestroyChildren()
	for _, tab in ipairs(Config.tTabs) do
		local btn = Apollo.LoadForm(self.xmlDoc, "NexP_Tab", wndTabs, self)
		btn:SetData(tab.key)
		btn:SetText(self:L("Tab" .. tab.key))
		btn:SetCheck(tab.key == self.strTab)
	end
	wndTabs:ArrangeChildrenVert(0)
	self:FillRows()
end

-- strPicker: unter dieser Farbe klappt der Farbwähler auf.
function Options:FillRows(strPicker)
	local wndList = self.wndOptions:FindChild("List")
	wndList:DestroyChildren()
	self.tRows, self.wndPicker = {}, nil
	if self.strTab == "Profiles" then self:FillProfiles(wndList) end
	for _, tab in ipairs(Config.tTabs) do
		if tab.key == self.strTab then
			for _, row in ipairs(tab.rows) do
				self:AddRow(wndList, row)
				if row.key == strPicker then self:AddPicker(wndList, strPicker) end
			end
		end
	end
	wndList:ArrangeChildrenVert(0)
	if self.wndPicker then wndList:EnsureChildVisible(self.wndPicker) else wndList:SetVScrollPos(0) end
end

function Options:AddPicker(wndList, strKey)
	self.wndPicker = Apollo.LoadForm(self.xmlDoc, "NexP_RowPicker", wndList, self)
	self.wndPicker:SetData(strKey)
	self.bRefreshing = true
	self.wndPicker:FindChild("Picker"):SetColor(ApolloColor.new(self.cfg[strKey]))
	self.bRefreshing = false
end

function Options:AddRow(wndList, row)
	local wnd = Apollo.LoadForm(self.xmlDoc, ktRowForm[row.kind], wndList, self)
	wnd:SetData(row.key)
	self.tRows[row.key] = wnd
	local strTip = Locale.Has("tip_" .. row.key) and self:L("tip_" .. row.key) or nil
	if row.kind == "check" then
		wnd:FindChild("Check"):SetText(self:L(row.key))
		wnd:FindChild("Check"):SetData(row.key)
	else
		wnd:FindChild("Label"):SetText(self:L(row.key))
		if row.kind == "slider" then
			wnd:FindChild("Slider"):SetData(row.key)
			wnd:FindChild("Slider"):SetMinMax(row.min, row.max, row.step)
		elseif row.kind == "color" then
			for _, str in ipairs({ "Edit", "Reset" }) do wnd:FindChild(str):SetData(row.key) end
			wnd:FindChild("Edit"):SetText(self:L("ColorEdit"))
			wnd:FindChild("Reset"):SetText(self:L("ColorReset"))
		else
			for _, str in ipairs({ "Prev", "Next" }) do wnd:FindChild(str):SetData(row.key) end
		end
	end
	if strTip then wnd:FindChild(row.kind == "check" and "Check" or "Label"):SetTooltip(strTip) end
	self:RefreshRow(row.key)
end

function Options:RefreshRow(strKey)
	local wnd, row, v = self.tRows[strKey], Config.tByKey[strKey], self.cfg[strKey]
	if not wnd then return end
	self.bRefreshing = true      -- Regler melden auch Änderungen, die von hier kommen
	if row.kind == "check" then
		wnd:FindChild("Check"):SetCheck(v)
	elseif row.kind == "slider" then
		wnd:FindChild("Slider"):SetValue(v)
		wnd:FindChild("Value"):SetText(string.format("%d", v))
	elseif row.kind == "choice" then
		wnd:FindChild("Value"):SetText(self:L("v_" .. v))
	elseif row.kind == "font" then
		wnd:FindChild("Value"):SetFont(v)
		wnd:FindChild("Value"):SetText((v:gsub("^CRB_", "")))
	elseif row.kind == "color" then
		wnd:FindChild("Swatch"):SetBGColor(v)
	end
	self.bRefreshing = false
end

function Options:SetOption(strKey, v)
	local row = Config.tByKey[strKey]
	self.cfg[strKey] = Config.Clean(row, v)
	-- Der Client rechnet Verdeckung nur aus, wenn diese Variable an ist.
	if strKey == "strOccluded" and self.cfg[strKey] ~= "show" then Apollo.SetConsoleVariable("ui.occludeNameplatePositions", true) end
	self:ConfigChanged()
	self:RefreshRow(strKey)
end

-- ---- Bedienung ----------------------------------------------------------------------------
function Options:OnTab(wndHandler, wndControl)
	self.strTab = wndControl:GetData()
	self:FillRows()
end

function Options:OnRowCheck(wndHandler, wndControl)
	if self.bRefreshing then return end
	self:SetOption(wndControl:GetData(), wndControl:IsChecked())
end

function Options:OnRowSlider(wndHandler, wndControl, fValue)
	if self.bRefreshing then return end
	self:SetOption(wndControl:GetData(), math.floor((fValue or wndControl:GetValue()) + 0.5))
end

function Options:StepChoice(strKey, nDir)
	local row = Config.tByKey[strKey]
	local tValues = row.kind == "font" and self:FontList() or row.values
	local nIdx = 1
	for i, v in ipairs(tValues) do if v == self.cfg[strKey] then nIdx = i end end
	self:SetOption(strKey, tValues[(nIdx - 1 + nDir) % #tValues + 1])
end

function Options:OnRowPrev(wndHandler, wndControl) self:StepChoice(wndControl:GetData(), -1) end
function Options:OnRowNext(wndHandler, wndControl) self:StepChoice(wndControl:GetData(), 1) end

-- Ein zweiter Klick auf dieselbe Farbe schließt den Farbwähler wieder.
function Options:OnRowColorEdit(wndHandler, wndControl)
	local strKey = wndControl:GetData()
	local bOpen = self.wndPicker ~= nil and self.wndPicker:GetData() == strKey
	self:FillRows(not bOpen and strKey or nil)
end

-- Der Client meldet die Farbe als Farbobjekt oder Text; heraus kommt immer AARRGGBB.
function Options.ColorToHex(cr, strOld)
	if type(cr) == "string" then
		local str = cr:gsub("^#", ""):upper()
		if #str == 6 then str = strOld:sub(1, 2) .. str end
		return str
	end
	local t = cr
	local ok, tConverted = pcall(function() return cr:ToTable() end)
	if ok and type(tConverted) == "table" then t = tConverted end
	local bOk, r, g, b = pcall(function() return t.r, t.g, t.b end)
	if not bOk or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return strOld end
	local function Byte(n) return math.floor(math.max(0, math.min(1, n)) * 255 + 0.5) end
	return strOld:sub(1, 2) .. string.format("%02X%02X%02X", Byte(r), Byte(g), Byte(b))
end

function Options:OnRowColor(wndHandler, wndControl, crNew)
	if self.bRefreshing or not self.wndPicker then return end
	local strKey = self.wndPicker:GetData()
	self:SetOption(strKey, Options.ColorToHex(crNew, self.cfg[strKey]))
end

function Options:OnRowColorReset(wndHandler, wndControl)
	local strKey = wndControl:GetData()
	self:SetOption(strKey, Config.tByKey[strKey].default)
end

function Options:OnLangToggle()
	local nIdx = 1
	for i, str in ipairs(ktLangOrder) do if str == self.tAccount.strLang then nIdx = i end end
	self:SetLanguage(ktLangOrder[nIdx % #ktLangOrder + 1])
end

-- ---- Profile ------------------------------------------------------------------------------
function Options:AddHeader(wndList, strKey)
	Apollo.LoadForm(self.xmlDoc, "NexP_RowHeader", wndList, self):SetText(self:L(strKey))
end

function Options:FillProfiles(wndList)
	self:AddHeader(wndList, "HdProfiles")
	local tNames = {}
	for strName in pairs(self.tAccount.tProfiles) do tNames[#tNames + 1] = strName end
	table.sort(tNames)
	for _, strName in ipairs(tNames) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "NexP_RowProfile", wndList, self)
		local bNow = strName == self.strProfile
		wnd:FindChild("Label"):SetText(strName)
		wnd:FindChild("Label"):SetTextColor(bNow and "FF65E6EF" or "FFD3E8F0")
		for _, str in ipairs({ "Use", "Delete" }) do wnd:FindChild(str):SetData(strName) end
		wnd:FindChild("Use"):SetText(self:L(bNow and "ProfileActive" or "ProfileUse"))
		wnd:FindChild("Use"):Enable(not bNow)
		wnd:FindChild("Delete"):SetText(self:L("ProfileDelete"))
		wnd:FindChild("Delete"):Enable(strName ~= self.kstrDefaultProfile)
	end
	self:AddHeader(wndList, "HdNew")
	local wndNew = Apollo.LoadForm(self.xmlDoc, "NexP_RowNew", wndList, self)
	wndNew:FindChild("Add"):SetText(self:L("ProfileAdd"))
	self.wndNewName = wndNew:FindChild("Name")
	self:AddHeader(wndList, "HdPresets")
	for _, strPreset in ipairs(Config.tPresetOrder) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "NexP_RowPreset", wndList, self)
		wnd:FindChild("Label"):SetText(self:L("p_" .. strPreset))
		wnd:FindChild("Apply"):SetText(self:L("PresetApply"))
		wnd:FindChild("Apply"):SetData(strPreset)
	end
end

function Options:OnProfileUse(wndHandler, wndControl)
	self:SetProfile(wndControl:GetData())
	self:RelabelOptions()
end

function Options:OnProfileDelete(wndHandler, wndControl)
	self:DeleteProfile(wndControl:GetData())
	self:RelabelOptions()
end

function Options:OnProfileAdd()
	local bOk, strError = self:AddProfile(self.wndNewName:GetText())
	if not bOk then self:Print(self:L(strError)); return end
	self:RelabelOptions()
end

function Options:OnPresetApply(wndHandler, wndControl)
	Config.ApplyPreset(self.cfg, wndControl:GetData())
	self:ConfigChanged()
	self:RelabelOptions()
end

-- ---- Vorschau -----------------------------------------------------------------------------
-- Ein Durchlauf dauert 12 s: Zauber mit Interrupt Armor, Bruch, Verwundbarkeit, Bedrohung steigt.
local ktPreviewAuras = {
	{ nCount = 3, nStart = 12, bMine = true },
	{ nCount = 1, nStart = 7, bMine = true },
	{ nCount = 1, nStart = 9 },
	{ nCount = 5, nStart = 4, bDispel = true },
}

-- Als Symbole dienen Fähigkeiten der eigenen Klasse, notfalls die Zielmarkierungen des Clients.
function Options:PreviewIcons()
	if self.tIcons then return self.tIcons end
	local tIcons = {}
	for _, tAbility in ipairs(AbilityBook.GetAbilitiesList() or {}) do
		local tTier = tAbility.tTiers and tAbility.tTiers[1]
		local strIcon = tTier and tTier.splObject and tTier.splObject:GetIcon() or ""
		if strIcon ~= "" and #tIcons < 5 then tIcons[#tIcons + 1] = strIcon end
	end
	for _, str in ipairs({ "Bomb", "Ghost", "Mask", "Octopus", "UFO" }) do
		if #tIcons < 5 then tIcons[#tIcons + 1] = "Icon_Windows_UI_CRB_Marker_" .. str end
	end
	self.tIcons = tIcons
	return tIcons
end

function Options.PreviewState(cfg, t, s, tIcons, strVulnerable, strSpell)
	t = t % 12
	s.strMode, s.bTarget, s.bCombat, s.bDead = "full", true, true, false
	s.strName, s.nLevel, s.strGuild = "Wrathbone", 50, "Protogames"
	s.strNameColor = cfg.cHostile
	s.hpMax, s.shMax, s.abMax, s.ab = 480000, 60000, 0, 0
	s.hp = s.hpMax * (1 - 0.07 * math.floor(t / 1.2))
	s.sh = math.max(0, s.shMax * (1 - t / 6))
	s.iaMax = 3
	s.ia = t < 2 and 3 or (t < 3.5 and 2 or (t < 5 and 1 or (t < 9 and 0 or 3)))
	s.cast, s.bVulnerable = nil, false
	if t < 5 then
		s.cast = { strName = strSpell, nDuration = 6000, nElapsed = t * 1000, strColor = "cCastBreak" }
	elseif t < 8 then
		s.cast = { strName = strVulnerable, nDuration = 3000, nElapsed = (t - 5) * 1000, strColor = "cVulnerable", bDrain = true }
		s.bVulnerable = true
	end
	s.strBarColor, s.strEdgeColor, s.nThreat = cfg.cHostile, nil, nil
	if cfg.strThreat ~= "off" then
		s.nThreat = math.floor(35 + t * 5.5)
		local strLevel = s.nThreat >= cfg.nThreatWarn and "cWarn" or "cSafe"
		s.strThreatColor = cfg[strLevel]
		if cfg.strThreat == "bar" then s.strBarColor = cfg[strLevel] else s.strEdgeColor = cfg[strLevel] end
	end
	if s.bVulnerable then s.strBarColor = cfg.cVulnerable end
	s.auras = {}
	if cfg.bDebuffs then
		for i, a in ipairs(ktPreviewAuras) do
			local nLeft = a.nStart - t
			if nLeft > 0 and (a.bMine or cfg.strAuraFilter == "all") then
				s.auras[#s.auras + 1] = { strIcon = tIcons[i], nCount = a.nCount, nTime = nLeft, bMine = a.bMine or false, bDispel = a.bDispel or false, bBuff = false }
			end
		end
	end
	if cfg.bBuffs then s.auras[#s.auras + 1] = { strIcon = tIcons[5], nCount = 1, nTime = 0, bBuff = true } end
	return s
end

function Options:UpdatePreview(nDelta)
	local p = self.tPreview
	if not p or not self.wndOptions:IsShown() then return end
	self.nPreview = (self.nPreview or 0) + nDelta
	self.tPreviewState = Options.PreviewState(self.cfg, self.nPreview, self.tPreviewState or {}, self:PreviewIcons(), self:L("Vulnerable"), self:L("PreviewSpell"))
	p.nConfig = self.nConfig
	Draw.Slow(p, self.cfg, self.tPreviewState)
	Draw.Fast(p, self.cfg, self.tPreviewState, nDelta)
end
