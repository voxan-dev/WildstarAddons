-- Nachbau des Interface-Menues (API 16) fuer den Smoke-Test: gleiche Datenhaltung (tMenuData,
-- Schluessel = angezeigter Text) und gleiche Zeichenlogik in FullListRedraw (Zeile je Eintrag per
-- LoadByName holen oder anlegen, bei Suche nicht passende Zeilen zerstoeren, nach Namen sortieren).
local InterfaceMenuList = {}
function InterfaceMenuList:new(o) o = o or {}; setmetatable(o, self); self.__index = self; return o end
function InterfaceMenuList:Init() Apollo.RegisterAddon(self) end
function InterfaceMenuList:OnLoad()
	self.xmlDoc = XmlDoc.CreateFromFile("InterfaceMenuList.xml")
	self.xmlDoc:RegisterCallback("OnDocumentReady", self)
end
function InterfaceMenuList:OnDocumentReady()
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "InterfaceMenuListForm", "FixedHudStratumLow", self)
	self.wndList = Apollo.LoadForm(self.xmlDoc, "FullListFrame", nil, self)
	Apollo.RegisterEventHandler("InterfaceMenuList_NewAddOn", "OnNewAddonListed", self)
	self.tPinnedAddons = {}
	self.tMenuData = {
		["InterfaceMenu_SystemMenu"] = { "", "Escape", "Icon_EscMenu" },
		["InterfaceMenu_Store"] = { "", "Store", "Icon_Credd" },
	}
	self:FullListRedraw()
	Event_FireGenericEvent("InterfaceMenuListHasLoaded")
end
function InterfaceMenuList:OnNewAddonListed(strKey, tParams)
	if type(strKey) ~= "string" or type(tParams) ~= "table" then return end
	strKey = string.gsub(strKey, ":", "|")
	self.tMenuData[strKey] = tParams
	self:FullListRedraw()
end
function InterfaceMenuList:FullListRedraw()
	local wndParent = self.wndList:FindChild("FullListScroll")
	local strQuery = Apollo.StringToLower(tostring(self.wndList:FindChild("SearchEditBox"):GetText()) or "")
	if strQuery == "" or not strQuery:match("[%w%s]+") then strQuery = "" end
	for strAddonName, tData in pairs(self.tMenuData) do
		local bMatch = string.find(Apollo.StringToLower(strAddonName), strQuery) ~= nil
		if strQuery == "" or bMatch then
			local wndItem = self:LoadByName("MenuListItem", wndParent, strAddonName)
			wndItem:FindChild("MenuListItemBtn"):SetText(strAddonName)
			wndItem:FindChild("MenuListItemBtn"):SetData(strAddonName)
		elseif wndParent:FindChild(strAddonName) then
			wndParent:FindChild(strAddonName):Destroy()
		end
	end
	wndParent:ArrangeChildrenVert(0, function(a, b) return a:GetName() < b:GetName() end)
end
function InterfaceMenuList:LoadByName(strForm, wndParent, strCustomName)
	local wndNew = wndParent:FindChild(strCustomName)
	if not wndNew then
		wndNew = Apollo.LoadForm(self.xmlDoc, strForm, wndParent, self)
		wndNew:SetName(strCustomName)
	end
	return wndNew
end
local inst = InterfaceMenuList:new()
inst:Init()
