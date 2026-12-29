-- Nachgebauter Client und Server fuer den Test ohne Spiel. Gitterregeln wie in Bezgelor
-- (Zutat: Vektor plus Zufallspunkt im Radius; erste Variante in Tabellenreihenfolge gewinnt).
TIMERS, EVENTS, FORMS, CHAT = {}, {}, {}, {}
ADDONS, WINDOWS = {}, {}
MONEY, STATION, CURRENT, CRAFTS, ADDED = 100000000, true, nil, {}, 0

local function Window(name)
	local w = { name = name, children = {}, shown = false, text = "", data = nil, checked = false }
	function w:FindChild(n)
		if n == "NexCoordinateButton" or n == "NexCoordinateBar" then return self.children[n] end
		if not self.children[n] then self.children[n] = Window(n) end
		return self.children[n]
	end
	function w:GetName() return self.name end
	function w:IsValid() return true end
	function w:SetSprite(s) assert(type(s) == "string") end
	function w:ToFront() end
	function w:GetParent() return self.parent end
	function w:Destroy() if self.parent then self.parent.children[self.name] = nil end end
	function w:Show(b) self.shown = b end
	function w:IsShown() return self.shown end
	function w:Invoke() self.shown = true end
	function w:Close() self.shown = false if self.owner then self.owner:OnWindowClosed() end end
	function w:SetText(s) self.text = tostring(s) end
	function w:SetData(d) self.data = d end
	function w:GetData() return self.data end
	function w:SetCheck(b) self.checked = b end
	function w:IsChecked() return self.checked end
	function w:Enable() end
	function w:SetTextColor() end
	function w:ArrangeChildrenVert() end
	function w:GetVScrollPos() return 0 end
	function w:SetVScrollPos() end
	function w:DestroyChildren() self.rows = {} end
	function w:GetPos() return 0, 0 end
	function w:GetWidth() return 800 end
	function w:GetHeight() return 580 end
	function w:Move() end
	return w
end

Apollo = {
	RegisterAddon = function(a) ADDON = a end,
	GetAddon = function(n) return ADDONS[n] end,
	FindWindowByName = function(n) return WINDOWS[n] end,
	RegisterSlashCommand = function() end,
	RegisterEventHandler = function(ev, fn, obj) EVENTS[ev] = { fn = fn, obj = obj } end,
	GetConsoleVariable = function() return 2 end,
	GetString = function() return "" end,
	LoadForm = function(_, form, parent, owner)
		local w = Window(form)
		if form == "NexCoordinateForm" then w.owner = owner end
		if type(parent) == "table" then parent.rows = parent.rows or {} parent.rows[#parent.rows + 1] = w end
		if form == "NexCoordinateButton" or form == "NexCoordinateBar" then parent.children[form] = w w.parent = parent end
		return w
	end,
}
XmlDoc = { CreateFromFile = function()
	return { IsLoaded = function() return true end, RegisterCallback = function(_, fn, obj) DOC = { fn = fn, obj = obj } end }
end }
ApolloTimer = { Create = function() return { Start = function() end, Stop = function() end } end }
Event_FireGenericEvent = function() end
ChatSystemLib = { ChatChannel_System = 1, PostOnChannel = function(_, s) CHAT[#CHAT + 1] = s end }
GameLib = {
	CodeEnumAddonSaveLevel = { Account = 1, Character = 2 },
	GetPlayerUnit = function() return { IsMounted = function() return false end, IsCasting = function() return false end } end,
	GetEmptyInventorySlots = function() return 10 end,
	GetPlayerCurrency = function() return { GetAmount = function() return MONEY end } end,
}

-- Daten: ein Beruf, ein Grundrezept mit zwei Varianten
local function Item(id, name, add, price)
	return { GetIcon = function() return "icon" end, GetBackpackCount = function() return 10 end, GetName = function() return name end, GetItemId = function() return id end,
		GetAdditiveInfo = function() return add end,
		GetBuyPrice = function() return { GetAmount = function() return price or 0 end } end,
		GetGlobalCatalystInfo = function() return nil end }
end
ADDITIVES = {}
for i, v in ipairs({ { 0, 1, .4 }, { 1, 0, .4 }, { 0, -1, .4 }, { -1, 0, .4 }, { 0, 0.5, .15 }, { 0.5, 0, .15 }, { 0, -0.5, .15 }, { -0.5, 0, .15 } }) do
	ADDITIVES[i] = Item(100 + i, "Zutat" .. i, { fVectorX = v[1], fVectorY = v[2], fRadius = v[3] }, 100)
end
local function Sub(id, x, y, r)
	return { nSchematicId = id, strName = "Variante" .. id, fVectorX = x, fVectorY = y, fRadius = r, bIsKnown = true, bIsUndiscovered = false }
end
SCHEMATICS = {
	[10] = { nSchematicId = 10, strName = "Grundrezept", eTradeskillId = 2, eTier = 1, nMaxAdditives = 3, nParentSchematicId = 0,
		arMaterials = { { nNeeded = 2, itemMaterial = Item(1, "Mehl") } }, tSubRecipes = { Sub(11, 1.5, 0.5, 0.35), Sub(12, -1, -1, 0.35) } },
}
local function CraftOf(id)
	return { nSchematicId = id, fVectorX = 0, fVectorY = 0, nAdditiveCount = 0, nSubSchematicId = 0, price = 0 }
end
CraftingLib = {
	GetKnownTradeskills = function() return { { eId = 2, strName = "Kochen" } } end,
	GetTradeskillInfo = function() return { strName = "Kochen", bIsCoordinateCrafting = true } end,
	GetSchematicList = function() return { { nSchematicId = 10 } } end,
	GetSchematicInfo = function(id) return SCHEMATICS[id] end,
	GetCurrentCraft = function() return CURRENT end,
	IsAtCraftingStation = function() return STATION end,
	GetAvailableAdditives = function() return ADDITIVES end,
	GetAvailableCatalysts = function() return {} end,
	CraftItem = function(id) assert(CURRENT == nil) CURRENT = CraftOf(id) end,
	AddAdditive = function(item)
		local a = item:GetAdditiveInfo()
		assert(CURRENT.nAdditiveCount < SCHEMATICS[CURRENT.nSchematicId].nMaxAdditives, "zu viele Zutaten")
		local r, w = a.fRadius * math.sqrt(math.random()), 2 * math.pi * math.random()
		CURRENT.fVectorX = CURRENT.fVectorX + a.fVectorX + r * math.cos(w)
		CURRENT.fVectorY = CURRENT.fVectorY + a.fVectorY + r * math.sin(w)
		CURRENT.nAdditiveCount = CURRENT.nAdditiveCount + 1
		CURRENT.price = CURRENT.price + item:GetBuyPrice():GetAmount()
		ADDED = ADDED + 1
	end,
	CompleteCraft = function()
		local made = CURRENT.nSchematicId
		for _, s in ipairs(SCHEMATICS[made].tSubRecipes) do
			if math.sqrt((CURRENT.fVectorX - s.fVectorX) ^ 2 + (CURRENT.fVectorY - s.fVectorY) ^ 2) <= s.fRadius then
				made = s.nSchematicId break
			end
		end
		CRAFTS[#CRAFTS + 1] = made
		MONEY = MONEY - CURRENT.price
		CURRENT = nil
	end,
}
package.loaded.Window, package.loaded.Apollo, package.loaded.GameLib, package.loaded.ChatSystemLib, package.loaded.CraftingLib = true, true, true, true, true
