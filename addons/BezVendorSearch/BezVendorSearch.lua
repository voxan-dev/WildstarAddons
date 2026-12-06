-----------------------------------------------------------------------------------------------
-- BezVendorSearch: Suchfeld für das Händlerfenster (WildStar Client 16042).
--
-- Das Standard-Addon "Vendor" bleibt unverändert. Beim Öffnen eines Händlers:
--   1. Das Händlerfenster des Vendor-Addons wird gesucht (größtes sichtbares Hauptfenster
--      in den Feldern des Addons, auch eine Ebene tiefer, z. B. tWndRefs.wndMain).
--   2. Über dem Fenster erscheint die Suchleiste.
--   3. Filtern direkt in der Händlerliste: Zeilen, deren Daten ein Händlerangebot (Tabelle mit
--      idUnique) oder ein Item sind, werden passend ein-/ausgeblendet. Gilt auch für die Reiter
--      Verkaufen/Rückkauf, sofern deren Zeilen ein Item als Daten tragen.
--   4. Rückfall, wenn keine Zeilen erkannt werden (oder /bvs list on): eigene Trefferliste neben dem Fenster
--      aus unitVendor:GetVendorItems(), mit Kaufen-Button (BuyItemFromVendor).
-- Die Feldnamen von Vendor.lua sind nicht dokumentiert; daher die Suche über Eigenschaften.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "Apollo"
require "ChatSystemLib"

local Locale = BezVendorSearchLocale
local BVS = {}

local knTick = 0.25
local knFindTimeout = 3.0        -- s: so lange nach dem Händlerfenster suchen
local knMaxDepth = 10
local knBarHeight = 84
local knInsetX = 22            -- Händlerfenster: durchsichtiger Rand links/rechts
local knOverlapY = 26          -- Händlerfenster: durchsichtiger Rand oben/unten
local knMinBarWidth = 700
local knListWidth = 400

local kcrHit = "ff5fe36b"
local kcrNone = "ffff6a6a"
local kcrWarn = "ffffd24f"
local kcrIdle = "ff9a9a9a"

local ktQualityColor = {         -- Item.CodeEnumItemQuality, Reihenfolge wie im Client
	"ff9d9d9d", "ffffffff", "ff5fe36b", "ff4fa8ff", "ffb063ff", "ffff8000", "ffff66cc",
}

-----------------------------------------------------------------------------------------------
-- Sprache
-----------------------------------------------------------------------------------------------

local tL = Locale.tStrings.en
local strLang = "en"

local function SetLanguage(str)
	if not Locale.tStrings[str] then str = "en" end
	strLang = str
	tL = Locale.tStrings[str]
end

local function T(strKey, ...)
	local str = tL[strKey] or Locale.tStrings.en[strKey] or strKey
	if select("#", ...) > 0 then return string.format(str, ...) end
	return str
end

-----------------------------------------------------------------------------------------------
-- Hilfen
-----------------------------------------------------------------------------------------------

local function Lower(str)
	str = tostring(str or "")
	if Apollo.StringToLower then
		local ok, s = pcall(Apollo.StringToLower, str)
		if ok and type(s) == "string" then return s end
	end
	return str:lower()
end

local function Words(str)
	local t = {}
	for w in Lower(str):gmatch("%S+") do table.insert(t, w) end
	return t
end

local function Call(obj, strMethod, ...)
	if obj == nil then return nil end
	local fn = obj[strMethod]
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, obj, ...)
	if ok then return a, b, c, d end
	return nil
end

local function IsWindow(v)
	if type(v) ~= "userdata" then return false end
	if Window and Window.is then
		local ok, b = pcall(Window.is, v)
		if ok then return b and true or false end
	end
	local ok = pcall(function() return v:IsShown(), v:GetChildren() end)
	return ok
end

local function IsItem(v)
	if type(v) ~= "userdata" then return false end
	local ok, id = pcall(function() return v:GetItemId() end)
	return ok and id ~= nil
end

-- Was steht in einer Zeile? -> { strText, bUsable, item } oder nil
local function RowInfo(d)
	if type(d) == "table" then
		if d.idUnique ~= nil and (d.strName or d.itemData or d.splData) then
			local item = d.itemData
			local strText = (d.strName or Call(item, "GetName") or "") .. " " ..
				(Call(item, "GetItemTypeName") or "") .. " " .. (Call(item, "GetItemCategoryName") or "")
			return { strText = Lower(strText), bUsable = d.bMeetsPrereq ~= false, item = item }
		end
		if IsItem(d.itemData) then
			local item = d.itemData
			return { strText = Lower((Call(item, "GetName") or "") .. " " .. (Call(item, "GetItemTypeName") or "") .. " " .. (Call(item, "GetItemCategoryName") or "")), bUsable = true, item = item }
		end
	elseif IsItem(d) then
		return { strText = Lower((Call(d, "GetName") or "") .. " " .. (Call(d, "GetItemTypeName") or "") .. " " .. (Call(d, "GetItemCategoryName") or "")), bUsable = true, item = d }
	end
	return nil
end

local function Matches(strText, bUsable, tWords, bUsableOnly)
	if bUsableOnly and not bUsable then return false end
	for _, w in ipairs(tWords) do
		if not strText:find(w, 1, true) then return false end
	end
	return true
end

-----------------------------------------------------------------------------------------------
-- Addon
-----------------------------------------------------------------------------------------------

function BVS:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.strLangSetting = "auto"
	o.bListAlways = false
	o.bOpen = false
	return o
end

function BVS:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function BVS:ApplyLanguageSetting()
	if self.strLangSetting == "auto" or not Locale.tStrings[self.strLangSetting] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(self.strLangSetting)
	end
end

function BVS:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("BezVendorSearch.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function BVS:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end
	self.wndBar = Apollo.LoadForm(self.xmlDoc, "SearchBar", nil, self)
	self.wndPanel = Apollo.LoadForm(self.xmlDoc, "ResultPanel", nil, self)
	self.wndBar:Show(false, true)
	self.wndPanel:Show(false, true)
	self:ApplyTexts()

	Apollo.RegisterEventHandler("InvokeVendorWindow", "OnInvokeVendorWindow", self)
	Apollo.RegisterEventHandler("VendorInvokedWindow", "OnVendorInvokedWindow", self)
	Apollo.RegisterEventHandler("VendorItemsUpdated", "OnVendorItemsUpdated", self)
	Apollo.RegisterEventHandler("BuybackItemsUpdated", "OnVendorItemsUpdated", self)
	Apollo.RegisterEventHandler("CloseVendorWindow", "OnCloseVendorWindow", self)
	Apollo.RegisterSlashCommand("bvs", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("bezvendorsearch", "OnSlashCommand", self)

	self.timer = ApolloTimer.Create(knTick, true, "OnTick", self)
end

function BVS:ApplyTexts()
	if not self.wndBar then return end
	local b = self.wndBar
	b:FindChild("Query"):SetTooltip(T("QueryTip"))
	pcall(function() b:FindChild("Query"):SetPrompt(T("Prompt")) end)
	b:FindChild("Title"):SetText(T("Title"))
	b:FindChild("ClearBtn"):SetTooltip(T("ClearTip"))
	b:FindChild("UsableBtn"):SetText(T("Usable"))
	b:FindChild("UsableBtn"):SetTooltip(T("UsableTip"))
	self.bDirty = true
end

function BVS:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		return { strLang = self.strLangSetting, bListAlways = self.bListAlways,
			bUsable = self.wndBar and self.wndBar:FindChild("UsableBtn"):IsChecked() or self.bUsable, nVersion = 1 }
	end
end

function BVS:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account or type(tData) ~= "table" then return end
	if type(tData.strLang) == "string" then self.strLangSetting = tData.strLang end
	self.bListAlways = tData.bListAlways and true or false
	self.bUsable = tData.bUsable and true or false
	self:ApplyLanguageSetting()
	self:ApplyTexts()
end

-----------------------------------------------------------------------------------------------
-- Händlerfenster finden und andocken
-----------------------------------------------------------------------------------------------

-- Alle sichtbaren Hauptfenster des Vendor-Addons (auch eine Ebene tiefer, z. B. tWndRefs).
function BVS:VendorCandidates()
	local addon = Apollo.GetAddon("Vendor")
	local tList, tSeen = {}, {}
	if type(addon) ~= "table" then return tList end
	local function consider(strKey, v)
		if tSeen[v] or not IsWindow(v) then return end
		tSeen[v] = true
		if not Call(v, "IsShown") then return end
		if Call(v, "GetParent") ~= nil then return end
		table.insert(tList, {
			wnd = v, strKey = strKey, strName = Call(v, "GetName") or "?",
			nArea = (Call(v, "GetWidth") or 0) * (Call(v, "GetHeight") or 0),
			nRows = #self:CollectRows(v),
		})
	end
	for k, v in pairs(addon) do
		if type(v) == "table" and v ~= addon then
			for k2, v2 in pairs(v) do consider(tostring(k) .. "." .. tostring(k2), v2) end
		else
			consider(tostring(k), v)
		end
	end
	return tList
end

-- Das Fenster mit den meisten erkannten Händlerzeilen, bei Gleichstand das größte.
function BVS:FindVendorWindow()
	local tBest
	for _, c in ipairs(self:VendorCandidates()) do
		if not tBest or c.nRows > tBest.nRows or (c.nRows == tBest.nRows and c.nArea > tBest.nArea) then
			tBest = c
		end
	end
	return tBest and tBest.wnd or nil
end

function BVS:Dock()
	local wndV = self.wndVendor
	local nScreenW, nScreenH = 1920, 1080
	local ok, tSize = pcall(Apollo.GetDisplaySize)
	if ok and type(tSize) == "table" then
		nScreenW = tSize.nWidth or nScreenW
		nScreenH = tSize.nHeight or nScreenH
	end
	local l, t, r, b
	if wndV then l, t, r, b = Call(wndV, "GetRect") end
	local bHaveVendor = (l and t and r and b) and true or false
	if not bHaveVendor then
		l, r = math.floor(nScreenW / 2 - 300), math.floor(nScreenW / 2 + 300)
		t, b = 140, 640
	end
	-- sichtbarer Rahmen des Händlerfensters (ohne durchsichtigen Rand)
	local fl, ft, fr, fb = l, t, r, b
	if bHaveVendor then
		fl, fr = l + knInsetX, r - knInsetX
		ft, fb = t + knOverlapY, b - knOverlapY
	end
	local nFrameW = fr - fl
	local nW = math.max(nFrameW, knMinBarWidth)
	local nX, nY
	if ft - knBarHeight >= 0 then
		-- 1. oben, bündig bzw. mittig über dem Rahmen
		nX, nY = fl + math.floor((nFrameW - nW) / 2), ft - knBarHeight
	elseif fr + knMinBarWidth <= nScreenW then
		-- 2. rechts neben dem oberen Rand
		nW = knMinBarWidth
		nX, nY = fr + 4, math.max(ft, 0)
	elseif fl - knMinBarWidth >= 0 then
		-- 3. links neben dem oberen Rand
		nW = knMinBarWidth
		nX, nY = fl - knMinBarWidth - 4, math.max(ft, 0)
	else
		-- 4. unten
		nX, nY = fl + math.floor((nFrameW - nW) / 2), math.min(fb, nScreenH - knBarHeight)
	end
	nX = math.max(0, math.min(nX, nScreenW - nW))
	local tPos = { nX, nY, nW }
	if not self.tLastPos or self.tLastPos[1] ~= tPos[1] or self.tLastPos[2] ~= tPos[2] or self.tLastPos[3] ~= tPos[3] then
		self.wndBar:Move(nX, nY, nW, knBarHeight)
		-- Liste rechts neben dem Händlerfenster bzw. unter der Leiste, falls die rechts sitzt
		local nPanelLeft, nPanelTop = fr + 4, ft
		if nX >= fr then nPanelLeft, nPanelTop = nX, nY + knBarHeight + 2 end
		if nPanelLeft + knListWidth > nScreenW then nPanelLeft = fl - knListWidth - 4 end
		if nX + nW <= fl then nPanelLeft, nPanelTop = nX + nW - knListWidth, nY + knBarHeight + 2 end
		local nH = math.max(math.min(fb - nPanelTop, nScreenH - nPanelTop), 300)
		self.wndPanel:Move(math.max(nPanelLeft, 0), nPanelTop, knListWidth, nH)
		self.tLastPos = tPos
	end
end

-----------------------------------------------------------------------------------------------
-- Ereignisse
-----------------------------------------------------------------------------------------------

function BVS:OnInvokeVendorWindow(unitVendor)
	self.unitVendor = unitVendor
	self.bOpen = true
	self.wndVendor = nil
	self.nFindUntil = (self.nClock or 0) + knFindTimeout
	self.tHidden = nil
	self.tLastPos = nil
	self.tRowState = nil
	self.wndBar:FindChild("Query"):SetText("")
	self.wndBar:FindChild("UsableBtn"):SetCheck(self.bUsable and true or false)
	self.bDirty = true
end

function BVS:OnVendorInvokedWindow()
	if self.bOpen then self.wndVendor = self:FindVendorWindow() or self.wndVendor end
end

function BVS:OnVendorItemsUpdated()
	self.bDirty = true
end

function BVS:OnCloseVendorWindow()
	self:Hide()
end

function BVS:Hide()
	if self.bOpen and self.wndBar then
		self.bUsable = self.wndBar:FindChild("UsableBtn"):IsChecked()
	end
	self.bOpen = false
	self.unitVendor = nil
	self.wndVendor = nil
	self.tRowState = nil
	self.tHidden = nil
	if self.wndBar then self.wndBar:Show(false) end
	if self.wndPanel then self.wndPanel:Show(false) end
end

function BVS:OnTick()
	self.nClock = (self.nClock or 0) + knTick
	if not self.bOpen or not self.wndBar then return end

	-- Händlerfenster suchen bzw. prüfen, ob es noch offen ist
	if self.wndVendor then
		if not Call(self.wndVendor, "IsShown") then
			self:Hide()
			return
		end
	elseif self.nFindUntil and self.nClock < self.nFindUntil then
		self.wndVendor = self:FindVendorWindow()
		if not self.wndVendor then return end
	end
	if (self.nRowsFound or 0) == 0 and self.nFindUntil and self.nClock < self.nFindUntil + 2 then
		local wndBetter = self:FindVendorWindow()
		if wndBetter and wndBetter ~= self.wndVendor then
			self.wndVendor = wndBetter
			self.tLastPos = nil
		end
	end

	self:Dock()
	-- Ohne Händlerfenster nur die Liste: ohne Rahmen-Überlappung, aber gleich sichtbar
	if not self.wndBar:IsShown() then
		self.wndBar:Show(true)
		self.wndBar:ToFront()
	end

	self:ApplyInPlace()
	-- eigene Liste nur, wenn die Händlerliste nicht erkannt wird (oder per /bvs list on)
	local bShowList = self.bListAlways or (self.nRowsFound == 0 and self:HasQuery())
	if bShowList ~= self.wndPanel:IsShown() then
		self.wndPanel:Show(bShowList)
		self.bDirty = true
	end
	if bShowList and self.bDirty then
		self:RedrawList()
	end
	self.bDirty = false
end

function BVS:HasQuery()
	return #Words(self.wndBar:FindChild("Query"):GetText()) > 0 or self.wndBar:FindChild("UsableBtn"):IsChecked()
end

function BVS:OnQueryChanged()
	self.bDirty = true
	self.tRowState = nil
	self:ApplyInPlace()
	if self.wndPanel:IsShown() then self:RedrawList() end
end

function BVS:OnClear()
	self.wndBar:FindChild("Query"):SetText("")
	self:OnQueryChanged()
end

-----------------------------------------------------------------------------------------------
-- Filtern in der Händlerliste
-----------------------------------------------------------------------------------------------

-- Zeilenfenster sammeln. Ein Fenster, das als einziges Kind in seinem Elternfenster steckt,
-- wird durch das Elternfenster ersetzt (dann verschwindet die ganze Zeile).
function BVS:CollectRows(wndRoot)
	local tRows = {}
	local function walk(wnd, nDepth)
		if nDepth > knMaxDepth then return end
		for _, c in ipairs(Call(wnd, "GetChildren") or {}) do
			local info = RowInfo(Call(c, "GetData"))
			if info then
				local wndRow = c
				local p = Call(wndRow, "GetParent")
				while p and p ~= wndRoot and #(Call(p, "GetChildren") or {}) == 1 do
					wndRow = p
					p = Call(wndRow, "GetParent")
				end
				table.insert(tRows, { wnd = wndRow, info = info })
			else
				walk(c, nDepth + 1)
			end
		end
	end
	walk(wndRoot, 0)
	return tRows
end

-- Hat dieses Addon das Fenster versteckt? Vergleich mit == (Window hat __eq): der Client liefert
-- bei jedem GetChildren() neue Lua-Objekte für dieselben Fenster, Tabellenschlüssel taugen nicht.
function BVS:HiddenIndex(wnd)
	for i, h in ipairs(self.tHidden or {}) do
		local ok, bSame = pcall(function() return h == wnd end)
		if ok and bSame then return i end
	end
	return nil
end

function BVS:ApplyInPlace()
	local wndV = self.wndVendor
	if not wndV then
		self.nRowsFound = 0
		self:UpdateCount()
		return
	end
	local tWords = Words(self.wndBar:FindChild("Query"):GetText())
	local bUsableOnly = self.wndBar:FindChild("UsableBtn"):IsChecked()
	local tRows = self:CollectRows(wndV)
	self.nRowsFound = #tRows
	local nShown, nTotal = 0, 0
	local tParents = {}
	local bChanged = false
	self.tHidden = self.tHidden or {}
	for _, r in ipairs(tRows) do
		-- nur Zeilen im sichtbaren Reiter zählen
		local bVisibleTab = Call(Call(r.wnd, "GetParent"), "IsVisible")
		local bMatch = Matches(r.info.strText, r.info.bUsable, tWords, bUsableOnly)
		local bShown = Call(r.wnd, "IsShown") and true or false
		local nHiddenIdx = self:HiddenIndex(r.wnd)
		if bVisibleTab and (bShown or nHiddenIdx) then
			nTotal = nTotal + 1
			if bMatch then nShown = nShown + 1 end
		end
		local bToggle = false
		if not bMatch and bShown then
			Call(r.wnd, "Show", false, true)
			if not nHiddenIdx then table.insert(self.tHidden, r.wnd) end
			bToggle = true
		elseif bMatch and nHiddenIdx then
			-- nur wieder zeigen, was dieses Addon versteckt hat
			Call(r.wnd, "Show", true, true)
			table.remove(self.tHidden, nHiddenIdx)
			bToggle = true
		end
		if bToggle then
			bChanged = true
			local p = Call(r.wnd, "GetParent")
			if p then tParents[p] = true end
		end
	end
	if bChanged then
		for p in pairs(tParents) do
			Call(p, "ArrangeChildrenVert", 0)
			Call(p, "SetVScrollPos", 0)
		end
	end
	self.nInPlaceShown, self.nInPlaceTotal = nShown, nTotal
	self:UpdateCount()
end

function BVS:UpdateCount()
	local wnd = self.wndBar:FindChild("Count")
	local bQuery = self:HasQuery()
	self.wndBar:FindChild("QueryGlow"):Show(bQuery)
	if (self.nRowsFound or 0) == 0 then
		wnd:SetText(self.wndVendor and T("CountNoRows") or "")
		wnd:SetTextColor(kcrWarn)
	elseif bQuery then
		local nShown = self.nInPlaceShown or 0
		wnd:SetText(T("CountInPlace", nShown, self.nInPlaceTotal or 0))
		wnd:SetTextColor(nShown > 0 and kcrHit or kcrNone)
	else
		wnd:SetText(T("CountIdle", self.nInPlaceTotal or 0))
		wnd:SetTextColor(kcrIdle)
	end
end

-----------------------------------------------------------------------------------------------
-- Eigene Trefferliste
-----------------------------------------------------------------------------------------------

local function PriceText(t)
	local p = t.tPriceInfo
	if type(p) ~= "table" or not p.nAmount1 or p.nAmount1 == 0 then return T("Free") end
	local ok, str = pcall(function()
		local m = Money.new()
		if p.eCurrencyType1 then m:SetMoneyType(p.eCurrencyType1) end
		if p.eAltType1 and m.SetAltType then m:SetAltType(p.eAltType1) end
		m:SetAmount(p.nAmount1)
		return m:GetMoneyString()
	end)
	if ok and type(str) == "string" and str ~= "" then return str end
	return tostring(p.nAmount1)
end

function BVS:RedrawList()
	local wndList = self.wndPanel:FindChild("List")
	wndList:DestroyChildren()
	local tWords = Words(self.wndBar:FindChild("Query"):GetText())
	local bUsableOnly = self.wndBar:FindChild("UsableBtn"):IsChecked()
	local strQuery = self.wndBar:FindChild("Query"):GetText()
	self.wndPanel:FindChild("Header"):SetText(#tWords > 0 and T("Header", strQuery) or T("HeaderAll"))

	local tItems = {}
	if self.unitVendor then
		local ok, t = pcall(self.unitVendor.GetVendorItems, self.unitVendor)
		if ok and type(t) == "table" then tItems = t end
	end
	local nCount = 0
	for _, t in ipairs(tItems) do
		local info = RowInfo(t)
		if info and Matches(info.strText, info.bUsable, tWords, bUsableOnly) then
			nCount = nCount + 1
			local wnd = Apollo.LoadForm(self.xmlDoc, "ResultRow", wndList, self)
			wnd:SetData(t)
			local item = t.itemData
			local strIcon = Call(item, "GetIcon")
			if strIcon then wnd:FindChild("Icon"):SetSprite(strIcon) end
			local wndName = wnd:FindChild("Name")
			wndName:SetText(t.strName or Call(item, "GetName") or "?")
			local nQuality = Call(item, "GetItemQuality")
			if nQuality and ktQualityColor[nQuality] then wndName:SetTextColor(ktQualityColor[nQuality]) end
			if not info.bUsable then wndName:SetTextColor("ffff6a6a") end
			local strPrice = PriceText(t)
			if (t.nStackSize or 1) > 1 then strPrice = (t.nStackSize .. "x · ") .. strPrice end
			if (t.nStockCount or 0) > 0 then strPrice = strPrice .. " · " .. T("Stock", t.nStockCount) end
			wnd:FindChild("Price"):SetText(strPrice)
			local wndBuy = wnd:FindChild("BuyBtn")
			local bSoldOut = (t.nStockCount == 0 and t.bFutureStock) and true or false
			wndBuy:SetText(bSoldOut and T("SoldOut") or T("Buy"))
			wndBuy:SetTooltip(T("BuyTip", t.nStackSize or 1))
			wndBuy:Enable(not bSoldOut)
		end
	end
	wndList:ArrangeChildrenVert(0)
	self.wndPanel:FindChild("Empty"):Show(nCount == 0)
	self.wndPanel:FindChild("Empty"):SetText(T("Empty"))
	if (self.nRowsFound or 0) == 0 then
		local wndCount = self.wndBar:FindChild("Count")
		wndCount:SetText(T("CountList", nCount))
		wndCount:SetTextColor(nCount > 0 and kcrHit or kcrNone)
	end
end

function BVS:OnBuy(wndHandler)
	local t = wndHandler:GetParent():GetData()
	if type(t) ~= "table" or not t.idUnique then return end
	local nTimes = (Apollo.IsShiftKeyDown and Apollo.IsShiftKeyDown()) and 5 or 1
	pcall(BuyItemFromVendor, t.idUnique, nTimes)
end

function BVS:OnItemTooltip(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local t = wndControl:GetParent():GetData()
	if type(t) ~= "table" or not t.itemData then return end
	if Tooltip and Tooltip.GetItemTooltipForm then
		pcall(Tooltip.GetItemTooltipForm, self, wndControl, t.itemData, { bPrimary = true, bSelling = false })
	end
end

-----------------------------------------------------------------------------------------------
-- Befehle
-----------------------------------------------------------------------------------------------

function BVS:Print(strText)
	local eChannel = ChatSystemLib.ChatChannel_System or ChatSystemLib.ChatChannel_Debug
	if eChannel then
		pcall(ChatSystemLib.PostOnChannel, eChannel, "[BezVendorSearch] " .. strText, "")
	else
		Print("[BezVendorSearch] " .. strText)
	end
end

-- /bvs lang de|en|fr|auto · /bvs list on|off
function BVS:OnSlashCommand(strCmd, strArgs)
	strArgs = (strArgs or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local strLangArg = strArgs:match("^lang%s*(%a*)$") or strArgs:match("^sprache%s*(%a*)$") or strArgs:match("^langue%s*(%a*)$")
	if strLangArg then
		if strLangArg == "auto" or Locale.tStrings[strLangArg] then
			self.strLangSetting = strLangArg
			self:ApplyLanguageSetting()
			self:ApplyTexts()
			self:Print(T("PrLang", strLangArg == "auto" and ("auto → " .. strLang) or strLang))
		else
			self:Print(T("PrLangUsage"))
		end
	elseif strArgs == "debug" then
		local tList = self:VendorCandidates()
		self:Print(string.format("%d candidate window(s), selected: %s", #tList, self.wndVendor and (Call(self.wndVendor, "GetName") or "?") or "none"))
		for _, c in ipairs(tList) do
			local l, t, r, b = Call(c.wnd, "GetRect")
			self:Print(string.format("  %s (%s): rect %s,%s,%s,%s · rows %d", c.strKey, c.strName, tostring(l), tostring(t), tostring(r), tostring(b), c.nRows))
		end
	elseif strArgs == "list on" or strArgs == "liste an" then
		self.bListAlways = true
		self:Print(T("PrListOn"))
	elseif strArgs == "list off" or strArgs == "liste aus" then
		self.bListAlways = false
		self:Print(T("PrListOff"))
	else
		self:Print(T("PrHelp"))
	end
end

local BVSInst = BVS:new()
BVSInst:Init()
