-----------------------------------------------------------------------------------------------
-- BezSuite: kleines Popup-Menue und Gruppieren fremder Eintraege im Interface-Menue.
--
-- Was der Client hergibt (geprueft gegen API 16 und die Original-Lua des Clients):
--   * Das Addons-Fenster (Esc -> Addons) gehoert zum geschuetzten Addon ProtectedAddons/Options.
--     Es laesst sich weder ersetzen noch veraendern, und die Funktionen dahinter (GetAddons,
--     SetAddonLoadCondition) fehlen im normalen Addon-Umfeld. Dort bleibt es bei einem Eintrag
--     je toc.xml; deshalb buendelt die Suite ihre Module in EINER toc.
--   * Das Interface-Menue (unten links, Addon "InterfaceMenuList") ist ein normales Addon.
--     Addons melden ihre Eintraege per Event "InterfaceMenuList_NewAddOn"; das Menue merkt sie sich
--     in tMenuData und zeichnet die Liste in FullListRedraw(). Diese Methode haengen wir um:
--     Apollo.GetAddon liefert die laufende Instanz, und eine Methode auf der Instanz verdeckt die
--     gleichnamige der Klasse (Lua sucht erst in der Tabelle, dann in der Metatabelle). Unsere
--     Fassung ruft das Original auf und entfernt danach die Zeilen, die in einer Gruppe stecken.
--     Ein Gruppeneintrag oeffnet dieses Popup mit den versteckten Eintraegen.
--     tMenuData selbst bleibt unangetastet (bis auf die Gruppeneintraege), darum funktionieren
--     Anpinnen, Tastenkuerzel und Hinweis-Zahlen wie vorher. Waehrend einer Suche im Menue wird
--     nichts versteckt, die Suche findet also weiterhin jeden Eintrag.
--   * Ersetzt ein anderes Addon das Interface-Menue (ForgeUI_Interfaces, CandyUI_InterfaceMenu
--     tun das per ReplaceAddon), gibt es nichts zum Umhaengen. Dann bleibt nur der eigene Eintrag
--     der Suite; die Optionen zeigen das an.
-----------------------------------------------------------------------------------------------

local Suite = BezSuite

local kstrGroupSuffix = " …"          -- Gruppeneintrag "ForgeUI …"; ":" waere als Fenstername verboten
local knPopupRow = 30
local knPopupChrome = 64               -- Titel + Rand des Popups

-- Vorgabe; der Spieler kann die Liste in den Optionen aendern (gespeichert je Konto)
local karDefaultGroups = {
	{ strName = "Bez",     strPrefix = "Bez" },
	{ strName = "ForgeUI", strPrefix = "ForgeUI" },
	{ strName = "CandyUI", strPrefix = "Candy" },
}

function Suite:GetGroups()
	if not self.tSettings.arGroups then
		local ar = {}
		for i, t in ipairs(karDefaultGroups) do ar[i] = { strName = t.strName, strPrefix = t.strPrefix } end
		self.tSettings.arGroups = ar
	end
	return self.tSettings.arGroups
end

function Suite:ResetGroups()
	self.tSettings.arGroups = nil
	self:GetGroups()
	self:MenuRefresh()
end

local function StartsWith(str, strPrefix)
	return strPrefix ~= "" and string.lower(string.sub(str, 1, string.len(strPrefix))) == string.lower(strPrefix)
end

-- "active": Gruppen werden gezeichnet; "off": abgeschaltet; "unavailable": Menue ersetzt/fehlt
function Suite:MenuState()
	if not self.imlHooked then return "unavailable" end
	return self.tSettings.bGroupMenu and "active" or "off"
end

-----------------------------------------------------------------------------------------------
-- Haken ins Interface-Menue
-----------------------------------------------------------------------------------------------

function Suite:MenuInstall()
	if self.imlHooked then return true end
	local ok, iml = pcall(Apollo.GetAddon, "InterfaceMenuList")
	if not ok or type(iml) ~= "table" or type(iml.FullListRedraw) ~= "function" then return false end

	local fnOriginal = iml.FullListRedraw
	iml.FullListRedraw = function(imlSelf, ...)
		if type(imlSelf.tMenuData) == "table" and imlSelf.wndList then
			local okSync, strErr = pcall(Suite.MenuSyncGroups, Suite, imlSelf)
			if not okSync then Suite:MenuFailed(imlSelf, strErr) end
		end
		local res = fnOriginal(imlSelf, ...)
		if Suite.tSettings.bGroupMenu and Suite.imlHooked and type(imlSelf.tMenuData) == "table" and imlSelf.wndList then
			local okHide, strErr = pcall(Suite.MenuHideMembers, Suite, imlSelf)
			if not okHide then Suite:MenuFailed(imlSelf, strErr) end
		end
		return res
	end
	self.imlHooked = iml

	-- Eintraege, die schon gezeichnet sind, sofort nachziehen
	if type(iml.tMenuData) == "table" and iml.wndList then iml:FullListRedraw() end
	return true
end

-- Sicherheitsnetz: geht im Haken etwas schief (anderer Client-Stand), Haken entfernen und das
-- Menue wieder ganz dem Original ueberlassen.
function Suite:MenuFailed(iml, strErr)
	iml.FullListRedraw = nil      -- jetzt greift wieder die Methode der Klasse
	self.imlHooked = nil
	self:Print(string.format(self.L.menuFailed, tostring(strErr)))
end

-- Welche Eintraege gehoeren in welche Gruppe? Nur Gruppen mit mindestens zwei Eintraegen zaehlen.
function Suite:MenuGroupMembers(iml)
	local arGroups = self:GetGroups()
	local tGroupKeys = {}
	for _, tGroup in ipairs(arGroups) do tGroupKeys[tGroup.strName .. kstrGroupSuffix] = true end

	local tMembers = {}
	for strKey in pairs(iml.tMenuData) do
		if not tGroupKeys[strKey] and strKey ~= self.L.suite then
			for nIndex, tGroup in ipairs(arGroups) do
				if StartsWith(strKey, tGroup.strPrefix or "") then
					tMembers[nIndex] = tMembers[nIndex] or {}
					table.insert(tMembers[nIndex], strKey)
					break
				end
			end
		end
	end
	for nIndex, arKeys in pairs(tMembers) do
		if #arKeys < 2 then tMembers[nIndex] = nil else table.sort(arKeys) end
	end
	return tMembers
end

-- Gruppeneintraege in tMenuData anlegen oder entfernen (vor dem Zeichnen durch das Original).
function Suite:MenuSyncGroups(iml)
	local tWanted = {}
	if self.tSettings.bGroupMenu then
		for nIndex in pairs(self:MenuGroupMembers(iml)) do
			local tGroup = self:GetGroups()[nIndex]
			local strEvent = "BezSuite_MenuGroup" .. nIndex
			local strFn = "OnMenuGroup" .. nIndex
			if not self[strFn] then
				self[strFn] = function(suite) suite:OpenGroup(nIndex) end
				Apollo.RegisterEventHandler(strEvent, strFn, self)
			end
			tWanted[tGroup.strName .. kstrGroupSuffix] = strEvent
		end
	end
	local wndParent = iml.wndList:FindChild("FullListScroll")
	self.tMenuGroupKeys = self.tMenuGroupKeys or {}
	for strKey in pairs(self.tMenuGroupKeys) do
		if not tWanted[strKey] then
			iml.tMenuData[strKey] = nil
			self.tMenuGroupKeys[strKey] = nil
			local wnd = wndParent and wndParent:FindChild(strKey)
			if wnd then wnd:Destroy() end
		end
	end
	for strKey, strEvent in pairs(tWanted) do
		iml.tMenuData[strKey] = { strEvent, "", "" }
		self.tMenuGroupKeys[strKey] = true
	end
end

-- Nach dem Zeichnen: Zeilen der Gruppenmitglieder entfernen (nicht waehrend einer Suche).
function Suite:MenuHideMembers(iml)
	local wndSearch = iml.wndList:FindChild("SearchEditBox")
	if wndSearch and tostring(wndSearch:GetText() or "") ~= "" then return end
	local wndParent = iml.wndList:FindChild("FullListScroll")
	if not wndParent then return end
	local bChanged = false
	for _, arKeys in pairs(self:MenuGroupMembers(iml)) do
		for _, strKey in ipairs(arKeys) do
			local wnd = wndParent:FindChild(strKey)
			if wnd and wnd:GetParent() == wndParent then
				wnd:Destroy()
				bChanged = true
			end
		end
	end
	if bChanged then
		wndParent:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop, function(a, b) return a:GetName() < b:GetName() end)
	end
end

-- nach Aenderungen in den Optionen
function Suite:MenuRefresh()
	local iml = self.imlHooked
	if iml and type(iml.tMenuData) == "table" and iml.wndList then iml:FullListRedraw() end
	if self.RefreshOptions then self:RefreshOptions() end
end

function Suite:OpenGroup(nIndex)
	local iml = self.imlHooked
	local tGroup = self:GetGroups()[nIndex]
	if not iml or not tGroup then return end
	local arItems = {}
	for _, strKey in ipairs(self:MenuGroupMembers(iml)[nIndex] or {}) do
		local tData = iml.tMenuData[strKey]
		table.insert(arItems, { strText = strKey, strIcon = tData[3] or "", fn = function()
			-- wie das Original bei einem Klick in der Liste
			if type(tData[1]) == "string" and tData[1] ~= "" then
				Event_FireGenericEvent(tData[1])
			else
				InvokeOptionsScreen()
			end
		end })
	end
	if iml.wndList and iml.wndList:IsShown() then iml.wndList:Close() end
	self:OpenPopup(tGroup.strName, arItems)
end

-----------------------------------------------------------------------------------------------
-- Popup an der Maus: Titel + eine Zeile je Eintrag
-----------------------------------------------------------------------------------------------

function Suite:OpenPopup(strTitle, arItems)
	if not self.xmlDoc then return end
	if self.wndPopup and self.wndPopup:IsValid() then self.wndPopup:Destroy() end
	local wnd = Apollo.LoadForm(self.xmlDoc, "BSPopup", nil, self)
	self.wndPopup = wnd
	self.arPopupItems = arItems
	wnd:FindChild("Title"):SetText(strTitle)
	local wndList = wnd:FindChild("List")
	for nIndex, tItem in ipairs(arItems) do
		local wndRow = Apollo.LoadForm(self.xmlDoc, "BSPopupRow", wndList, self)
		local wndBtn = wndRow:FindChild("Btn")
		wndBtn:SetText(tItem.strText)
		wndBtn:SetData(nIndex)
		local wndIcon = wndRow:FindChild("Icon")
		if tItem.strIcon ~= "" then
			wndIcon:SetSprite(tItem.strIcon)
		else
			wndIcon:SetText(string.sub(tItem.strText, 1, 1))
		end
	end
	wndList:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop)

	local nWidth = wnd:GetWidth()
	local nHeight = knPopupChrome + #arItems * knPopupRow
	local tMouse = Apollo.GetMouse() or { x = 100, y = 400 }
	local nX = math.max(0, tMouse.x - 20)
	local nY = math.max(0, tMouse.y - nHeight + 10)
	wnd:Move(nX, nY, nWidth, nHeight)
	wnd:Invoke()
end

function Suite:OnPopupRowClick(wndHandler, wndControl)
	local tItem = self.arPopupItems and self.arPopupItems[wndHandler:GetData()]
	if self.wndPopup and self.wndPopup:IsValid() then self.wndPopup:Close() end
	if tItem then tItem.fn() end
end

function Suite:OnPopupClosed(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	if self.wndPopup and self.wndPopup:IsValid() then self.wndPopup:Destroy() end
	self.wndPopup = nil
end
