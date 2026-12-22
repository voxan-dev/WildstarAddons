-----------------------------------------------------------------------------------------------
-- AdminHelper 1.2.0 (bis 1.1.0 "BezAdmin")
-- Kommandobruecke fuer GMs auf Bezgelor: God Mode, Ziel-Schaden in Stufen, Schnellbefehle,
-- gemerkte Teleport-Ziele, gespeicherte Positionen (Locs), Items holen, Gebiete/Instanzen.
-- Texte auf Deutsch, Englisch und Franzoesisch (Locale.lua, Sprache wie beim Client erkannt).
--
-- Alles laeuft ueber die normalen Bezgelor-Befehle; der Server prueft die Rechte:
--   God Mode      /c death god on|off        (world.death_rules)
--   Schaden       /c script damage <Prozent> (world.scripts)
--   Teleport      /c teleport coordinates <x> <y> <z> [Welt] (characters.teleport)
--   Gebiete       /c teleport transmat <Name>  (benanntes Transmat-Terminal, z. B. Thayd)
--   Instanzen     /c instance enter <WeltID> [veteran]  (Expedition/Dungeon/Abenteuer/Raid)
--   Items         /c item add <ID> [Anzahl]  (characters.modify_items)
--
-- Befehlsweg wie BezItemAdd: ChatSystemLib.Command("/c ...") verarbeitet die Zeile wie eine
-- Eingabe im Chat. Falls das auf einem Client nicht geht, schaltet "Weg" (oder /ah bang) auf
-- "!..." im Sagen-Kanal um (Bezgelor nimmt Befehle mit "!" auch im Chat an).
--
-- /adminhelper oder /ah oeffnet das Fenster. /ah loc merkt die aktuelle Position.
-----------------------------------------------------------------------------------------------
require "Window"
require "ChatSystemLib"
require "GameLib"
require "Item"

local L = AdminHelperLocale.L

local AdminHelper = {}

local VERSION = "1.2.0"
local TICK = 0.6          -- Sekunden zwischen zwei Befehlen bei "Alle holen"
local MAX_ITEMS = 100     -- mehr nimmt "Lesen" nicht auf
local MAX_TELE = 60
local MAX_LOCS = 50

-- Farben (ARGB)
local C = {
	mag = "ffff3ea5", cya = "ff27e0ff", lim = "ff9dff3a", ora = "ffffa024",
	red = "ffff3b3b", yel = "ffffe14a", vio = "ffa66bff", grey = "ff777788",
}

-- Farben der Qualitaetsstufen 1-7 (Inferior .. Artifact)
local QUALITY = { "ff9d9d9d", "ffffffff", "ff00e632", "ff0098ff", "ffa335ee", "ffff8000", "ffff3399" }

-- Seiten: Reiter-Name -> Seite
local PAGES = {
	{ tab = "TabAdmin", page = "PageAdmin" },
	{ tab = "TabTele",  page = "PageTele" },
	{ tab = "TabLoc",   page = "PageLoc" },
	{ tab = "TabItem",  page = "PageItem" },
	{ tab = "TabZones", page = "PageZones" },
}

-- Schnellbefehle (nur Befehle, die es in Bezgelor gibt; Text ohne "/c"); label/tip per Locale-Key,
-- weil BuildQuick() bei jedem Reiter-Aufbau neu uebersetzt werden koennte (Sprache steht aber
-- schon beim Laden fest, siehe AdminHelperLocale).
local QUICK = {
	{ labelKey = "Quick_Revive_L",      tipKey = "Quick_Revive_T",      cmd = "death revive",        color = C.lim },
	{ labelKey = "Quick_Interrupt_L",   tipKey = "Quick_Interrupt_T",   cmd = "script interrupt",    color = C.yel },
	{ labelKey = "Quick_Pinata_L",      tipKey = "Quick_Pinata_T",      cmd = "loot pinata kill",    color = C.red },
	{ labelKey = "Quick_Where_L",       tipKey = "Quick_Where_T",       cmd = "script where",        color = C.cya },
	{ labelKey = "Quick_Level50_L",     tipKey = "Quick_Level50_T",     cmd = "character level 50",  color = C.vio },
	{ labelKey = "Quick_Platin_L",      tipKey = "Quick_Platin_T",      cmd = "currency character add credits 1000000", color = C.ora },
	{ labelKey = "Quick_Dismount_L",    tipKey = "Quick_Dismount_T",    cmd = "mount dismount",      color = C.mag },
	{ labelKey = "Quick_LeaveInst_L",   tipKey = "Quick_LeaveInst_T",   cmd = "instance leave",      color = C.cya },
	{ labelKey = "Quick_DeathStatus_L", tipKey = "Quick_DeathStatus_T", cmd = "death status",        color = C.grey },
}

-- Hauptstaedte/Gebiete: Schnellzugriff auf echte, im Spiel benannte Transmat-Terminals
-- (BindPoint.tbl, 62 Zeilen; der Server sucht den Namen selbst, auch als Praefix/Teilstring).
-- Thayd, Gallow und Skywatch stehen so in apps/bezgelor_world/test/services/bind_point_test.exs
-- (voxan-dev/bezgelor); Illium (Dominion-Hauptstadt) ist nicht im Repo belegt, aber ein
-- falscher Name schlaegt nur harmlos fehl ("No Transmat Terminal called ...").
local ZONES = {
	{ labelKey = "Zone_Thayd_L",     tipKey = "Zone_Thayd_T",     name = "Thayd" },
	{ labelKey = "Zone_Illium_L",    tipKey = "Zone_Illium_T",    name = "Illium" },
	{ labelKey = "Zone_Gallow_L",    tipKey = "Zone_Gallow_T",    name = "Gallow" },
	{ labelKey = "Zone_Skywatch_L",  tipKey = "Zone_Skywatch_T",  name = "Skywatch" },
}

-- Instanzen: Expeditionen, Dungeons, Abenteuer, Raids mit ihrer Welt-ID, aus
-- voxan-dev/bezgelor apps/bezgelor_data/priv/data/instances/*.json (world_id je Datei).
-- Betreten wie ein Spieler: `/c instance enter <WeltID> [veteran]` setzt am Eingang ab
-- (apps/bezgelor_world/lib/bezgelor_world/instances/commands.ex) – keine geratenen Koordinaten.
-- kindKey -> Locale (Kind_Expedition usw.); name bleibt der offizielle Name unuebersetzt
-- (wie Instanzen auch sonst ueberall im Projekt genannt werden).
local INSTANCES = {
	{ kindKey = "Kind_Expedition", name = "Infestation",                       world = 1232 },
	{ kindKey = "Kind_Expedition", name = "Outpost M-13",                      world = 1319 },
	{ kindKey = "Kind_Expedition", name = "Rage Logic",                        world = 1627 },
	{ kindKey = "Kind_Expedition", name = "Space Madness",                     world = 2149 },
	{ kindKey = "Kind_Expedition", name = "The Gauntlet",                      world = 2183 },
	{ kindKey = "Kind_Expedition", name = "Deep Space Exploration",             world = 2188 },
	{ kindKey = "Kind_Expedition", name = "Protostar's SuperMall-in-the-Sky",  world = 3094 },
	{ kindKey = "Kind_Expedition", name = "They Came from Fragment Zero!",     world = 3180 },
	{ kindKey = "Kind_Expedition", name = "Evil from the Ether",               world = 3404 },
	{ kindKey = "Kind_Dungeon", name = "Stormtalon's Lair",                    world = 382 },
	{ kindKey = "Kind_Dungeon", name = "Sanctuary of the Swordmaiden",         world = 1271 },
	{ kindKey = "Kind_Dungeon", name = "Skullcano",                            world = 1263 },
	{ kindKey = "Kind_Dungeon", name = "Ruins of Kel Voreth",                  world = 1336 },
	{ kindKey = "Kind_Dungeon", name = "Protogames Academy",                   world = 3173 },
	{ kindKey = "Kind_Dungeon", name = "Ultimate Protogames",                  world = 2980 },
	{ kindKey = "Kind_Adventure", name = "The Malgrave Trail",                 world = 1181 },
	{ kindKey = "Kind_Adventure", name = "The Hycrest Insurrection",           world = 1149 },
	{ kindKey = "Kind_Adventure", name = "Crimelords of Whitevale",            world = 1323 },
	{ kindKey = "Kind_Adventure", name = "The Siege of Tempest Refuge",        world = 1233 },
	{ kindKey = "Kind_Adventure", name = "War of the Wilds",                   world = 1393 },
	{ kindKey = "Kind_Adventure", name = "Bay of Betrayal",                    world = 3176 },
	{ kindKey = "Kind_Raid", name = "Genetic Archives",                        world = 1462 },
	{ kindKey = "Kind_Raid", name = "Datascape",                               world = 1333 },
	{ kindKey = "Kind_Raid", name = "Redmoon Terror",                          world = 3032 },
	{ kindKey = "Kind_Raid", name = "Initialization Core Y-83",                world = 3040 },
}

-- Schreibweisen fuer Locs
local LOC_FORMATS = {
	{ name = "x y z",     fmt = function(l) return string.format("%s %s %s", l.x, l.y, l.z) end },
	{ name = "x, y, z",   fmt = function(l) return string.format("%s, %s, %s", l.x, l.y, l.z) end },
	{ name = "{x, y, z}", fmt = function(l) return string.format("{%s, %s, %s}", l.x, l.y, l.z) end },
	{ name = "/c tp",     fmt = function(l)
		return string.format("/c teleport coordinates %s %s %s%s", l.x, l.y, l.z, l.w and (" " .. l.w) or "")
	end },
}

-----------------------------------------------------------------------------------------------
-- Hilfen
-----------------------------------------------------------------------------------------------
local function Num(n)
	-- zwei Nachkommastellen, ohne ueberfluessige Nullen ("12.5", "-3", "0.25")
	local s = string.format("%.2f", n or 0)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	if s == "-0" then s = "0" end
	return s
end

local function Trim(s) return (string.gsub(s or "", "^%s*(.-)%s*$", "%1")) end

-- Aktuelle Position: { x, y, z (Texte), w = Welt-ID oder nil, zone = Zonenname oder nil }
local function CurrentSpot()
	local unit = GameLib.GetPlayerUnit()
	if not unit then return nil end
	local pos = unit:GetPosition()
	if not pos then return nil end
	local w
	if GameLib.GetCurrentWorldId then
		local ok, id = pcall(GameLib.GetCurrentWorldId)
		if ok and type(id) == "number" and id > 0 then w = id end
	end
	local zone
	if GameLib.GetCurrentZoneMap then
		local ok, t = pcall(GameLib.GetCurrentZoneMap)
		if ok and type(t) == "table" and type(t.strName) == "string" and t.strName ~= "" then zone = t.strName end
	end
	return { x = Num(pos.x), y = Num(pos.y), z = Num(pos.z), w = w, zone = zone }
end

-- Liest "/c teleport coordinates x y z [w]", "!tp coordinates ...", "Teleport here: ..." oder
-- einfach drei bis vier Zahlen. Gibt { x, y, z, w } oder nil.
local function ParseSpot(str)
	str = str or ""
	local rest = string.match(str, "[Cc]oordinates%s+(.+)$") or str
	local n = {}
	for v in string.gmatch(rest, "-?%d+%.?%d*") do
		n[#n + 1] = v
		if #n == 4 then break end
	end
	if #n < 3 then return nil end
	local w = n[4] and tonumber(n[4])
	if w and w ~= math.floor(w) then w = nil end
	return { x = Num(tonumber(n[1])), y = Num(tonumber(n[2])), z = Num(tonumber(n[3])), w = w }
end

-- Datacube-Befehle lesen (wie BezItemAdd): "/c item add 123 [5]", "!item add 123", nackte Zahlen
local function ParseItems(str)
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

-----------------------------------------------------------------------------------------------
-- Laden
-----------------------------------------------------------------------------------------------
function AdminHelper:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tTele = {}       -- { {name, x, y, z, w} }
	o.tLocs = {}       -- { {x, y, z, w, zone} }
	o.nLocFmt = 1
	o.tItems = {}      -- { {id, count, done} }
	o.nQueue = 0
	o.bBang = false
	o.bGod = false     -- was wir zuletzt geschickt haben (der Server beendet es beim Ausloggen)
	o.nPage = 1
	return o
end

function AdminHelper:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function AdminHelper:OnLoad()
	self.xmlDoc = XmlDoc.CreateFromFile("AdminHelper.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function AdminHelper:OnDocLoaded()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BAMain", nil, self)
	if not self.wndMain then
		Print(L("Msg_LoadFail"))
		return
	end
	self.wndMain:Show(false, true)
	AdminHelperLocale.LocalizeWindow(self.wndMain)

	for i, p in ipairs(PAGES) do
		self.wndMain:FindChild(p.tab):FindChild("Btn"):SetData(i)
	end
	local tPct = { 1, 10, 40, 100 }
	for _, pct in ipairs(tPct) do
		local dmg = self.wndMain:FindChild("Dmg" .. pct)
		dmg:FindChild("Btn"):SetData(pct)
		dmg:FindChild("Btn"):SetTooltip(L("Dmg_Tip", pct, pct))
	end
	self:BuildQuick()
	self:BuildZoneQuick()
	self:BuildInstances()

	Apollo.RegisterSlashCommand("adminhelper", "OnSlash", self)
	Apollo.RegisterSlashCommand("ah", "OnSlash", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("AdminHelper_Toggle", "OnToggle", self)
	self:OnInterfaceMenuListHasLoaded()

	self.timer = ApolloTimer.Create(TICK, true, "OnTick", self)
	self.timer:Stop()

	self:ShowPage(self.nPage)
	self:UpdateGod()
	self:UpdateMode()
	self:RedrawTele()
	self:RedrawLocs()
	self:RedrawItems()
end

function AdminHelper:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "AdminHelper",
		{ "AdminHelper_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_EscMenu" })
end

-- ---- Speichern (Konto) ----
function AdminHelper:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	return { nVersion = 1, tTele = self.tTele, tLocs = self.tLocs, nLocFmt = self.nLocFmt,
		bBang = self.bBang, nPage = self.nPage }
end

function AdminHelper:OnRestore(eLevel, t)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account or type(t) ~= "table" then return end
	self.tTele = type(t.tTele) == "table" and t.tTele or {}
	self.tLocs = type(t.tLocs) == "table" and t.tLocs or {}
	self.nLocFmt = LOC_FORMATS[t.nLocFmt] and t.nLocFmt or 1
	self.bBang = t.bBang == true
	self.nPage = PAGES[t.nPage] and t.nPage or 1
end

-----------------------------------------------------------------------------------------------
-- Fenster, Reiter, Slash
-----------------------------------------------------------------------------------------------
function AdminHelper:OnSlash(strCmd, strArg)
	local arg = string.lower(Trim(strArg))
	if arg == "bang" then
		self:OnModeToggle()
		Print(self.bBang and L("Msg_RouteBang") or L("Msg_RouteC"))
		return
	elseif arg == "loc" then
		self:OnLocAdd()
		return
	elseif arg == "god" then
		self:OnGodToggle()
		return
	end
	self:OnToggle()
end

function AdminHelper:OnToggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then self.wndMain:Close() else self.wndMain:Invoke() end
end

function AdminHelper:OnClose()
	self.wndMain:Close()
end

function AdminHelper:OnTab(wndHandler)
	self:ShowPage(wndHandler:GetData())
end

function AdminHelper:ShowPage(n)
	if not PAGES[n] then n = 1 end
	self.nPage = n
	for i, p in ipairs(PAGES) do
		local bOn = i == n
		self.wndMain:FindChild(p.page):Show(bOn)
		local cell = self.wndMain:FindChild(p.tab)
		cell:FindChild("Bar"):Show(bOn)
		cell:FindChild("Glow"):Show(bOn)
	end
end

function AdminHelper:SetStatus(str, color)
	local wnd = self.wndMain and self.wndMain:FindChild("Status")
	if not wnd then return end
	wnd:SetText(str)
	wnd:SetTextColor(color or "ffd0d4e4")
end

-----------------------------------------------------------------------------------------------
-- Befehl schicken (Weg wie BezItemAdd)
-----------------------------------------------------------------------------------------------
function AdminHelper:Send(line)
	line = Trim(line)
	line = string.gsub(line, "^/c%s+", "")
	line = string.gsub(line, "^!", "")
	if line == "" then return false end
	if self.bBang then
		for _, ch in ipairs(ChatSystemLib.GetChannels()) do
			if ch:GetType() == ChatSystemLib.ChatChannel_Say then
				ch:Send("!" .. line)
				self:SetStatus(L("Msg_Sent", "!" .. line), C.lim)
				return true
			end
		end
		self:SetStatus(L("Msg_SayNotFound"), C.red)
		return false
	end
	ChatSystemLib.Command("/c " .. line)
	self:SetStatus(L("Msg_Sent", "/c " .. line), C.lim)
	return true
end

function AdminHelper:OnModeToggle()
	self.bBang = not self.bBang
	self:UpdateMode()
end

function AdminHelper:UpdateMode()
	if not self.wndMain then return end
	self.wndMain:FindChild("BtnMode"):SetText(self.bBang and L("Mode_Bang") or L("Mode_C"))
end

-----------------------------------------------------------------------------------------------
-- Seite Kontrolle: God Mode, Schaden, Schnellbefehle, eigener Befehl
-----------------------------------------------------------------------------------------------
function AdminHelper:OnGodToggle()
	local bOn = not self.bGod
	if self:Send("death god " .. (bOn and "on" or "off")) then
		self.bGod = bOn
		self:UpdateGod()
	end
end

function AdminHelper:OnGodStatus()
	self:Send("death status")
end

function AdminHelper:UpdateGod()
	if not self.wndMain then return end
	local p = self.wndMain:FindChild("GodPanel")
	if self.bGod then
		p:FindChild("Swatch"):SetBGColor("669dff3a")
		p:FindChild("Edge"):SetBGColor(C.lim)
		p:FindChild("Label"):SetTextColor(C.lim)
		p:FindChild("State"):SetText(L("God_On"))
		p:FindChild("State"):SetTextColor("ffffffff")
	else
		p:FindChild("Swatch"):SetBGColor("40555566")
		p:FindChild("Edge"):SetBGColor(C.grey)
		p:FindChild("Label"):SetTextColor("ffffffff")
		p:FindChild("State"):SetText(L("God_Off"))
		p:FindChild("State"):SetTextColor("ffbbbbcc")
	end
end

function AdminHelper:OnDamage(wndHandler)
	local pct = wndHandler:GetData()
	if not pct then return end
	local target = GameLib.GetTargetUnit and GameLib.GetTargetUnit()
	if not target then
		self:SetStatus(L("Msg_NoTarget"), C.ora)
		return
	end
	self:Send("script damage " .. pct)
end

function AdminHelper:BuildQuick()
	local grid = self.wndMain:FindChild("QuickGrid")
	grid:DestroyChildren()
	local nCols, nRowH, nGap = 3, 40, 6
	for i, q in ipairs(QUICK) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAQuick", grid, self)
		local col = (i - 1) % nCols
		local row = math.floor((i - 1) / nCols)
		wnd:SetAnchorPoints(col / nCols, 0, (col + 1) / nCols, 0)
		wnd:SetAnchorOffsets(col == 0 and 0 or nGap / 2, row * (nRowH + nGap),
			col == nCols - 1 and 0 or -nGap / 2, row * (nRowH + nGap) + nRowH)
		wnd:FindChild("Label"):SetText(L(q.labelKey))
		wnd:FindChild("Edge"):SetBGColor(q.color)
		wnd:FindChild("Swatch"):SetBGColor("33" .. string.sub(q.color, 3))
		local btn = wnd:FindChild("Btn")
		btn:SetData(i)
		btn:SetTooltip(L(q.tipKey))
	end
end

function AdminHelper:OnQuick(wndHandler)
	local q = QUICK[wndHandler:GetData()]
	if q then self:Send(q.cmd) end
end

function AdminHelper:OnCustomSend()
	local box = self.wndMain:FindChild("CustomCmd")
	if self:Send(box:GetText()) then box:SetText("") end
end

-----------------------------------------------------------------------------------------------
-- Seite Teleports
-----------------------------------------------------------------------------------------------
local function SpotText(t)
	return string.format("%s  %s  %s%s", t.x, t.y, t.z, t.w and L("Coords_World", t.w) or "")
end

function AdminHelper:AddTele(t)
	if #self.tTele >= MAX_TELE then
		self:SetStatus(L("Msg_TeleMax", MAX_TELE), C.ora)
		return false
	end
	self.tTele[#self.tTele + 1] = t
	self:RedrawTele()
	self:SetStatus(L("Msg_TeleSaved", t.name), C.cya)
	return true
end

function AdminHelper:OnTeleHere()
	local spot = CurrentSpot()
	if not spot then
		self:SetStatus(L("Msg_PosUnreadable"), C.red)
		return
	end
	local box = self.wndMain:FindChild("TeleName")
	local name = Trim(box:GetText())
	if name == "" then name = (spot.zone or L("Name_TargetDefault")) .. " #" .. (#self.tTele + 1) end
	spot.name = name
	spot.zone = nil
	if self:AddTele(spot) then box:SetText("") end
end

function AdminHelper:OnTelePaste()
	local box = self.wndMain:FindChild("TelePaste")
	local spot = ParseSpot(box:GetText())
	if not spot then
		self:SetStatus(L("Msg_NoCoords"), C.ora)
		return
	end
	local name = Trim(self.wndMain:FindChild("TeleName"):GetText())
	spot.name = name ~= "" and name or (L("Name_TargetDefault") .. " #" .. (#self.tTele + 1))
	if self:AddTele(spot) then
		box:SetText("")
		self.wndMain:FindChild("TeleName"):SetText("")
	end
end

function AdminHelper:RedrawTele()
	if not self.wndMain then return end
	local list = self.wndMain:FindChild("TeleList")
	list:DestroyChildren()
	for i, t in ipairs(self.tTele) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BATeleRow", list, self)
		wnd:FindChild("Name"):SetText(t.name or "")
		wnd:FindChild("Name"):SetData(i)
		wnd:FindChild("Coords"):SetText(SpotText(t))
		wnd:FindChild("GoCell"):FindChild("Btn"):SetData(i)
		wnd:FindChild("BtnUp"):SetData(i)
		wnd:FindChild("BtnUp"):Enable(i > 1)
		wnd:FindChild("BtnDel"):SetData(i)
	end
	list:ArrangeChildrenVert(0)
	self.wndMain:FindChild("PageTele"):FindChild("Empty"):Show(#self.tTele == 0)
end

function AdminHelper:OnTeleGo(wndHandler)
	local t = self.tTele[wndHandler:GetData()]
	if not t then return end
	self:Send(string.format("teleport coordinates %s %s %s%s", t.x, t.y, t.z, t.w and (" " .. t.w) or ""))
end

function AdminHelper:OnTeleRename(wndHandler)
	local t = self.tTele[wndHandler:GetData()]
	if t then t.name = wndHandler:GetText() end
end

function AdminHelper:OnTeleUp(wndHandler)
	local i = wndHandler:GetData()
	if not i or i < 2 or not self.tTele[i] then return end
	self.tTele[i - 1], self.tTele[i] = self.tTele[i], self.tTele[i - 1]
	self:RedrawTele()
end

function AdminHelper:OnTeleDelete(wndHandler)
	local i = wndHandler:GetData()
	local t = i and self.tTele[i]
	if not t then return end
	table.remove(self.tTele, i)
	self:RedrawTele()
	self:SetStatus(L("Msg_TeleDeleted", t.name or ""), C.ora)
end

-----------------------------------------------------------------------------------------------
-- Seite Gebiete: Hauptstädte/Zonen (Transmat) und Instanzen (Expeditionen, Dungeons, Abenteuer, Raids)
-----------------------------------------------------------------------------------------------
function AdminHelper:BuildZoneQuick()
	local grid = self.wndMain:FindChild("ZoneQuickGrid")
	grid:DestroyChildren()
	local nCols, nRowH, nGap = 4, 36, 6
	for i, z in ipairs(ZONES) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAZoneQuick", grid, self)
		local col = (i - 1) % nCols
		local row = math.floor((i - 1) / nCols)
		wnd:SetAnchorPoints(col / nCols, 0, (col + 1) / nCols, 0)
		wnd:SetAnchorOffsets(col == 0 and 0 or nGap / 2, row * (nRowH + nGap),
			col == nCols - 1 and 0 or -nGap / 2, row * (nRowH + nGap) + nRowH)
		wnd:FindChild("Label"):SetText(L(z.labelKey))
		wnd:FindChild("Edge"):SetBGColor(C.vio)
		wnd:FindChild("Swatch"):SetBGColor("33" .. string.sub(C.vio, 3))
		local btn = wnd:FindChild("Btn")
		btn:SetData(i)
		btn:SetTooltip(L(z.tipKey) .. "  (/c teleport transmat " .. z.name .. ")")
	end
end

function AdminHelper:OnZoneQuick(wndHandler)
	local z = ZONES[wndHandler:GetData()]
	if z then self:Send("teleport transmat " .. z.name) end
end

function AdminHelper:OnZoneGo()
	local name = Trim(self.wndMain:FindChild("ZoneName"):GetText())
	if name == "" then
		self:SetStatus(L("Msg_ZoneNeedName"), C.ora)
		return
	end
	self:Send("teleport transmat " .. name)
end

function AdminHelper:OnZoneHere()
	self:Send("teleport transmat")
end

function AdminHelper:BuildInstances()
	local list = self.wndMain:FindChild("InstList")
	if not list then return end
	list:DestroyChildren()
	for i, inst in ipairs(INSTANCES) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAInstRow", list, self)
		wnd:FindChild("Name"):SetText(inst.name)
		wnd:FindChild("Info"):SetText(L("Inst_Info", L(inst.kindKey), inst.world))
		local tip = "/c instance enter " .. inst.world
		wnd:FindChild("BtnNormal"):SetData(i)
		wnd:FindChild("BtnNormal"):SetTooltip(tip)
		wnd:FindChild("BtnVet"):SetData(i)
		wnd:FindChild("BtnVet"):SetTooltip(tip .. " veteran")
	end
	list:ArrangeChildrenVert(0)
end

function AdminHelper:OnInstEnter(wndHandler)
	local inst = INSTANCES[wndHandler:GetData()]
	if inst then self:Send("instance enter " .. inst.world) end
end

function AdminHelper:OnInstVeteran(wndHandler)
	local inst = INSTANCES[wndHandler:GetData()]
	if inst then self:Send("instance enter " .. inst.world .. " veteran") end
end

-----------------------------------------------------------------------------------------------
-- Seite Locs
-----------------------------------------------------------------------------------------------
function AdminHelper:LocText(l)
	return LOC_FORMATS[self.nLocFmt].fmt(l)
end

function AdminHelper:OnLocAdd()
	local spot = CurrentSpot()
	if not spot then
		self:SetStatus(L("Msg_PosUnreadable"), C.red)
		return
	end
	if #self.tLocs >= MAX_LOCS then table.remove(self.tLocs, 1) end
	self.tLocs[#self.tLocs + 1] = spot
	self:RedrawLocs()
	self:SetStatus(L("Msg_LocSaved", self:LocText(spot)), C.lim)
end

function AdminHelper:OnLocFormat()
	self.nLocFmt = self.nLocFmt % #LOC_FORMATS + 1
	self:RedrawLocs()
end

function AdminHelper:RedrawLocs()
	if not self.wndMain then return end
	self.wndMain:FindChild("BtnLocFmt"):SetText(L("Loc_FormatBtn", LOC_FORMATS[self.nLocFmt].name))
	local list = self.wndMain:FindChild("LocList")
	list:DestroyChildren()
	for i, l in ipairs(self.tLocs) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BALocRow", list, self)
		wnd:FindChild("Num"):SetText(tostring(i))
		wnd:FindChild("Text"):SetText(self:LocText(l))
		if l.zone then wnd:FindChild("Text"):SetTooltip(l.w and L("Loc_ZoneWorld", l.zone, l.w) or l.zone) end
		wnd:FindChild("BtnCopy"):SetData(i)
		wnd:FindChild("BtnToTele"):SetData(i)
		wnd:FindChild("BtnDel"):SetData(i)
	end
	list:ArrangeChildrenVert(0)
	self.wndMain:FindChild("PageLoc"):FindChild("Empty"):Show(#self.tLocs == 0)
end

function AdminHelper:AllLocsText()
	local t = {}
	for _, l in ipairs(self.tLocs) do t[#t + 1] = self:LocText(l) end
	return table.concat(t, "\n")
end

-- Ein ActionConfirmButton legt beim Klick seinen Text in die Zwischenablage (Trick aus dem
-- WildStar-Logger, wie BezCombatLog); der Text wird beim Darueberfahren frisch gesetzt.
local function SetCopy(wnd, str)
	if wnd and wnd.SetActionData and GameLib.CodeEnumConfirmButtonType then
		wnd:SetActionData(GameLib.CodeEnumConfirmButtonType.CopyToClipboard, str)
	end
end

function AdminHelper:OnLocBeforeCopy(wndHandler)
	local l = self.tLocs[wndHandler:GetData()]
	if l then SetCopy(wndHandler, self:LocText(l)) end
end

function AdminHelper:OnLocBeforeCopyAll(wndHandler)
	SetCopy(wndHandler, self:AllLocsText())
end

function AdminHelper:OnCopied()
	self:SetStatus(L("Msg_Clipboard"), C.lim)
end

function AdminHelper:OnLocToTele(wndHandler)
	local l = self.tLocs[wndHandler:GetData()]
	if not l then return end
	self:AddTele({ name = (l.zone or L("Name_LocDefault")) .. " #" .. (#self.tTele + 1), x = l.x, y = l.y, z = l.z, w = l.w })
end

function AdminHelper:OnLocDelete(wndHandler)
	local i = wndHandler:GetData()
	if not i or not self.tLocs[i] then return end
	table.remove(self.tLocs, i)
	self:RedrawLocs()
end

function AdminHelper:OnLocClear()
	self.tLocs = {}
	self:RedrawLocs()
	self:SetStatus(L("Msg_LocsCleared"), C.ora)
end

-----------------------------------------------------------------------------------------------
-- Seite Items (BezItemAdd eingebaut, plus Schnellfeld ID + Anzahl)
-----------------------------------------------------------------------------------------------
local function ItemLine(id, count)
	return "item add " .. id .. (count > 1 and (" " .. count) or "")
end

function AdminHelper:QuickCount()
	local n = tonumber(Trim(self.wndMain:FindChild("ItemCount"):GetText())) or 1
	return math.max(1, math.min(math.floor(n), 999))
end

function AdminHelper:OnItemIdChanged()
	local id = tonumber(Trim(self.wndMain:FindChild("ItemId"):GetText()))
	local pv = self.wndMain:FindChild("Preview")
	local item = id and Item.GetDataFromId(id)
	if item then
		pv:FindChild("Icon"):SetSprite(item:GetIcon())
		pv:FindChild("Name"):SetText(item:GetName())
		pv:FindChild("Name"):SetTextColor(QUALITY[item:GetItemQuality()] or "ffffffff")
	else
		pv:FindChild("Icon"):SetSprite("")
		pv:FindChild("Name"):SetText(id and L("Item_Unknown") or "")
		pv:FindChild("Name"):SetTextColor("ff9aa0b4")
	end
end

function AdminHelper:OnItemQuick()
	local id = tonumber(Trim(self.wndMain:FindChild("ItemId"):GetText()))
	if not id or id <= 0 then
		self:SetStatus(L("Msg_ItemIdMissing"), C.ora)
		return
	end
	self:Send(ItemLine(math.floor(id), self:QuickCount()))
end

function AdminHelper:OnItemRead()
	self.tItems = ParseItems(self.wndMain:FindChild("Input"):GetText())
	self:StopQueue()
	self:RedrawItems()
end

function AdminHelper:OnItemClear()
	self:StopQueue()
	self.tItems = {}
	self.wndMain:FindChild("Input"):SetText("")
	self:RedrawItems()
end

function AdminHelper:RedrawItems()
	if not self.wndMain then return end
	local list = self.wndMain:FindChild("ItemList")
	list:DestroyChildren()
	for i, t in ipairs(self.tItems) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAItemRow", list, self)
		local item = Item.GetDataFromId(t.id)
		local name = item and item:GetName() or L("Item_Unknown")
		wnd:FindChild("Name"):SetText(name .. "  (#" .. t.id .. (t.count > 1 and (", " .. t.count .. "x") or "") .. ")")
		if item then
			wnd:FindChild("Icon"):SetSprite(item:GetIcon())
			wnd:FindChild("Name"):SetTextColor(QUALITY[item:GetItemQuality()] or "ffffffff")
		else
			wnd:FindChild("Name"):SetTextColor("ff808080")
		end
		local btn = wnd:FindChild("BtnGet")
		btn:SetData(i)
		btn:SetText(t.done and L("Item_Got") or L("Item_Get"))
	end
	list:ArrangeChildrenVert(0)
end

function AdminHelper:SendItem(t)
	if self:Send(ItemLine(t.id, t.count)) then t.done = true end
end

function AdminHelper:OnItemGetOne(wndHandler)
	local t = self.tItems[wndHandler:GetData()]
	if not t then return end
	self:SendItem(t)
	self:RedrawItems()
end

function AdminHelper:OnItemGetAll()
	if #self.tItems == 0 then
		self:SetStatus(L("Msg_ItemsNeedRead"), C.ora)
		return
	end
	self.nQueue = 1
	self.timer:Start()
	self:OnTick()
end

function AdminHelper:StopQueue()
	self.nQueue = 0
	if self.timer then self.timer:Stop() end
end

function AdminHelper:OnTick()
	if self.nQueue <= 0 then return self:StopQueue() end
	while self.tItems[self.nQueue] and self.tItems[self.nQueue].done do self.nQueue = self.nQueue + 1 end
	local t = self.tItems[self.nQueue]
	if not t then
		self:StopQueue()
		self:RedrawItems()
		return
	end
	self:SendItem(t)
	self.nQueue = self.nQueue + 1
	self:RedrawItems()
end

-- fuer den Smoke-Test
AdminHelper._ParseSpot = ParseSpot
AdminHelper._ParseItems = ParseItems
AdminHelper._Num = Num
AdminHelper._VERSION = VERSION
AdminHelper._ZONES = ZONES
AdminHelper._INSTANCES = INSTANCES

local AdminHelperInst = AdminHelper:new()
AdminHelperInst:Init()
