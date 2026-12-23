-----------------------------------------------------------------------------------------------
-- NexSuite-Modul "ItemAdd" (frueher das Einzel-Addon NexItemAdd 1.0.0)
--
-- Befehle von Datacube (https://datacube.nexus, "/c item add <ID> [Anzahl]") in ein Feld einfuegen,
-- "Lesen" zeigt die Items als Liste, "Holen" schickt den Befehl fuer ein Item, "Alle holen" fuer alle.
-- Nur fuer GM-Konten auf Bezgelor (der Server prueft die Rechte).
--
-- Befehlsweg: ChatSystemLib.Command("/c item add ...") verarbeitet die Zeile wie eine Eingabe im Chat.
-- Falls das auf einem Client nicht geht: "/bia bang" schaltet auf "!item add ..." im Sagen-Kanal um.
--
-- Was sich beim Umzug in die Suite geaendert hat (Muster fuer weitere Module):
--   * statt eigener Klasse + Apollo.RegisterAddon: NexSuite:NewModule(...)
--   * Fenster und Timer entstehen in OnEnable ueber self:LoadForm / self:CreateTimer;
--     beim Ausschalten raeumt der Kern sie weg
--   * Slash-Befehle stehen in arSlash, der Kern leitet sie an OnSlash weiter
--   * OnSave/OnRestore wie vorher; der Kern legt die Daten unter dem Modulnamen ab
--   * strLegacyAddon: solange das alte NexItemAdd installiert ist, bleibt das Modul aus
-----------------------------------------------------------------------------------------------
require "Window"
require "ChatSystemLib"
require "Item"

local TICK = 0.6              -- Sekunden zwischen zwei Befehlen bei "Alle holen"
local MAX_ITEMS = 100         -- mehr nimmt "Lesen" nicht auf

-- Farben der Qualitaetsstufen 1-7 (Inferior .. Artifact)
local QUALITY = { "ff9d9d9d", "ffffffff", "ff00e632", "ff0098ff", "ffa335ee", "ffff8000", "ffff3399" }

local ktStrings = {
	en = {
		title = "Get items", hint = "Paste commands from Datacube (Ctrl+V), then \"Read\".",
		read = "Read", readTip = "Read item IDs from the text", all = "Get all", allTip = "Get all items not fetched yet, one after another",
		clear = "Clear", clearTip = "Clear field and list", get = "Get", got = "Got", getTip = "Get this item",
		unknown = "Unknown item", none = "No items read.", status = "%d items, %d fetched. Way: %s",
		noSay = "Say channel not found.", bang = "Commands now go as %s.",
	},
	de = {
		title = "Items holen", hint = "Befehle von Datacube einfügen (Strg+V), dann „Lesen“.",
		read = "Lesen", readTip = "Item-IDs aus dem Text lesen", all = "Alle holen", allTip = "Alle noch nicht geholten Items nacheinander holen",
		clear = "Leeren", clearTip = "Feld und Liste leeren", get = "Holen", got = "Geholt", getTip = "Dieses Item holen",
		unknown = "Unbekanntes Item", none = "Keine Items gelesen.", status = "%d Items, %d geholt. Weg: %s",
		noSay = "Sagen-Kanal nicht gefunden.", bang = "Befehle gehen jetzt als %s.",
	},
	fr = {
		title = "Obtenir des objets", hint = "Collez les commandes de Datacube (Ctrl+V), puis « Lire ».",
		read = "Lire", readTip = "Lire les ID d'objets dans le texte", all = "Tout obtenir", allTip = "Obtenir tous les objets pas encore obtenus, l'un après l'autre",
		clear = "Effacer", clearTip = "Vider le champ et la liste", get = "Obtenir", got = "Obtenu", getTip = "Obtenir cet objet",
		unknown = "Objet inconnu", none = "Aucun objet lu.", status = "%d objets, %d obtenus. Méthode : %s",
		noSay = "Canal Dire introuvable.", bang = "Les commandes passent désormais par %s.",
	},
}

local M = NexSuite:NewModule("ItemAdd", {
	tTitle = { de = "Items holen", en = "Get items", fr = "Obtenir des objets" },
	tDesc = {
		de = "Datacube-Befehle (/c item add) einfügen und die Items per Klick holen. Nur GM-Konten. /bia",
		en = "Paste Datacube commands (/c item add) and fetch the items with a click. GM accounts only. /bia",
		fr = "Collez des commandes Datacube (/c item add) et obtenez les objets d'un clic. Comptes MJ uniquement. /bia",
	},
	bDefaultEnabled = true,
	strXml = "Modules/ItemAdd.xml",
	arSlash = { "bia", "itemadd" },
	tMenu = { de = "Items holen", en = "Get items", fr = "Obtenir des objets" },
	strLegacyAddon = "NexItemAdd",
})

function M:OnInitialize()
	self.L = ktStrings[NexSuite.strLang] or ktStrings.en
	self.tItems = {}      -- { {id, count, done} }
	self.bBang = false    -- true: "!item add" im Sagen-Kanal statt "/c item add"
	self.nQueue = 0
end

-- feste Texte des Fensters (auch beim Sprachwechsel)
function M:LabelWindow()
	local L = self.L
	self.wndMain:FindChild("Title"):SetText(L.title)
	self.wndMain:FindChild("Hint"):SetText(L.hint)
	self.wndMain:FindChild("BtnRead"):SetText(L.read)
	self.wndMain:FindChild("BtnRead"):SetTooltip(L.readTip)
	self.wndMain:FindChild("BtnAll"):SetText(L.all)
	self.wndMain:FindChild("BtnAll"):SetTooltip(L.allTip)
	self.wndMain:FindChild("BtnClear"):SetText(L.clear)
	self.wndMain:FindChild("BtnClear"):SetTooltip(L.clearTip)
end

-- Der Kern meldet einen Sprachwechsel der Suite.
function M:OnLanguage(strLang)
	self.L = ktStrings[strLang] or ktStrings.en
	if self.wndMain then
		self:LabelWindow()
		self:Redraw()
	end
end

function M:GetStrings() return ktStrings end

function M:OnEnable()
	self.wndMain = self:LoadForm("ItemAddForm")
	self:LabelWindow()
	self:Redraw()
	self.wndMain:Show(false, true)
	self.timer = self:CreateTimer(TICK, true, "OnTick")
	self.timer:Stop()
	self.nQueue = 0
end

function M:OnDisable()
	self.wndMain = nil    -- das Fenster zerstoert der Kern
	self.timer = nil
end

-- ---- Speichern (Konto): nur der Befehlsweg. Gleiches Format wie im alten NexItemAdd,
-- darum braucht es kein ImportLegacy. ----
function M:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	return { bBang = self.bBang }
end

function M:OnRestore(eLevel, t)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account or type(t) ~= "table" then return end
	self.bBang = t.bBang == true
end

-- ---- Slash-Befehl und Menue ----
function M:OnSlash(strCmd, strArg)
	local arg = string.lower(strArg or "")
	if arg == "bang" then
		self.bBang = not self.bBang
		self:Print(string.format(self.L.bang, self.bBang and "\"!item add\"" or "\"/c item add\""))
		return
	end
	self:Toggle()
end

function M:OnMenu()
	self:Toggle()
end

function M:Toggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then self.wndMain:Close() else self.wndMain:Invoke() end
end

function M:OnClose()
	self.wndMain:Close()
end

-- ---- Text lesen ----
-- nimmt "/c item add 123 [5]", "!item add 123", und Zeilen, die nur aus einer Zahl bestehen
local function Parse(str)
	local out, seen = {}, {}
	local function add(id, count)
		id = tonumber(id)
		if not id or id <= 0 or seen[id] or #out >= MAX_ITEMS then return end
		seen[id] = true
		out[#out + 1] = { id = id, count = math.max(1, math.min(tonumber(count) or 1, 999)), done = false }
	end
	for line in string.gmatch((str or "") .. "\n", "([^\r\n]*)[\r\n]") do
		local id, count = string.match(line, "[Ii]tem%s+add%s+(%d+)%s*(%d*)")
		if id then
			add(id, count ~= "" and count or nil)
		else
			local bare = string.match(line, "^%s*(%d+)%s*$")
			if bare then add(bare) end
		end
	end
	return out
end
M.Parse = Parse   -- fuer den Smoke-Test

function M:OnRead()
	self.tItems = Parse(self.wndMain:FindChild("Input"):GetText())
	self:StopQueue()
	self:Redraw()
end

function M:OnClear()
	self:StopQueue()
	self.tItems = {}
	self.wndMain:FindChild("Input"):SetText("")
	self:Redraw()
end

-- ---- Liste ----
function M:Redraw()
	local L = self.L
	local wndList = self.wndMain:FindChild("List")
	wndList:DestroyChildren()
	for i, t in ipairs(self.tItems) do
		local wnd = self:LoadForm("ItemAddRow", wndList)
		local item = Item.GetDataFromId(t.id)
		local name = item and item:GetName() or L.unknown
		local label = name .. "  (#" .. t.id .. (t.count > 1 and (", " .. t.count .. "x") or "") .. ")"
		wnd:FindChild("Name"):SetText(label)
		if item then
			wnd:FindChild("Icon"):SetSprite(item:GetIcon())
			local q = item:GetItemQuality()
			wnd:FindChild("Name"):SetTextColor(QUALITY[q] or "UI_TextHoloBody")
			wnd:FindChild("Icon"):SetData(item)
		else
			wnd:FindChild("Name"):SetTextColor("ff808080")
		end
		local btn = wnd:FindChild("BtnGet")
		btn:SetData(i)
		btn:SetText(t.done and L.got or L.get)
		btn:SetTooltip(L.getTip)
	end
	wndList:ArrangeChildrenVert(0)
	local nDone = 0
	for _, t in ipairs(self.tItems) do if t.done then nDone = nDone + 1 end end
	self.wndMain:FindChild("Status"):SetText(#self.tItems == 0 and L.none
		or string.format(L.status, #self.tItems, nDone, self.bBang and "!item add" or "/c item add"))
end

-- ---- Befehl schicken ----
function M:Send(t)
	local line = "item add " .. t.id .. (t.count > 1 and (" " .. t.count) or "")
	if self.bBang then
		for _, ch in ipairs(ChatSystemLib.GetChannels()) do
			if ch:GetType() == ChatSystemLib.ChatChannel_Say then
				ch:Send("!" .. line)
				t.done = true
				return
			end
		end
		self:Print(self.L.noSay)
	else
		ChatSystemLib.Command("/c " .. line)
		t.done = true
	end
end

function M:OnGetOne(wndHandler)
	local t = self.tItems[wndHandler:GetData()]
	if not t then return end
	self:Send(t)
	self:Redraw()
end

function M:OnGetAll()
	self.nQueue = 1
	self.timer:Start()
	self:OnTick()
end

function M:StopQueue()
	self.nQueue = 0
	if self.timer then self.timer:Stop() end
end

function M:OnTick()
	if self.nQueue <= 0 then return self:StopQueue() end
	while self.tItems[self.nQueue] and self.tItems[self.nQueue].done do self.nQueue = self.nQueue + 1 end
	local t = self.tItems[self.nQueue]
	if not t then
		self:StopQueue()
		self:Redraw()
		return
	end
	self:Send(t)
	self.nQueue = self.nQueue + 1
	self:Redraw()
end
