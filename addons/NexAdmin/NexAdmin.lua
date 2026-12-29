-----------------------------------------------------------------------------------------------
-- NexAdmin 1.3.0
-- Kommandobruecke fuer GMs auf Bezgelor: God Mode, Ziel-Schaden in Stufen, Schnellbefehle,
-- gemerkte Teleport-Ziele, gespeicherte Positionen (Locs) zum Kopieren und Items holen.
--
-- Alles laeuft ueber die normalen Bezgelor-Befehle; der Server prueft die Rechte:
--   God Mode      /c death god on|off        (world.death_rules)
--   Schaden       /c script damage <Prozent> (world.scripts)
--   Teleport      /c teleport coordinates <x> <y> <z> [Welt] (characters.teleport)
--   Gebiete       /c teleport transmat <Name>  (benanntes Transmat-Terminal, z. B. Thayd)
--   Instanzen     /c instance enter <WeltID> [veteran]  (Expedition/Dungeon/Abenteuer/Raid)
--   Items         /c item add <ID> [Anzahl]  (characters.modify_items)
--
-- Befehlsweg wie NexItemAdd: ChatSystemLib.Command("/c ...") verarbeitet die Zeile wie eine
-- Eingabe im Chat. Falls das auf einem Client nicht geht, schaltet "Weg" (oder /nza bang) auf
-- "!..." im Sagen-Kanal um (Bezgelor nimmt Befehle mit "!" auch im Chat an).
--
-- /nexadmin oder /nza oeffnet das Fenster. /nza bar zeigt die Minibar, /nza loc merkt die Position.
-----------------------------------------------------------------------------------------------
require "Window"
require "ChatSystemLib"
require "GameLib"
require "Item"

local NexAdmin = {}

local Locale = NexAdminLocale   -- Locale.lua steht in der toc.xml vor diesem Skript

local VERSION = "1.3.0"
local TICK = 0.6          -- Sekunden zwischen zwei Befehlen bei "Alle holen"
local MAX_ITEMS = 100     -- mehr nimmt "Lesen" nicht auf
local MAX_TELE = 60
local MAX_LOCS = 50
local MAX_CMDS = 300      -- mehr nimmt "Lesen" bei der Befehlsliste nicht auf

-- Farben (ARGB)
local C = {
	mag = "ffff3ea5", cya = "ff27e0ff", lim = "ff9dff3a", ora = "ffffa024",
	red = "ffff3b3b", yel = "ffffe14a", vio = "ffa66bff", grey = "ff777788",
}

-- Farben der Qualitaetsstufen 1-7 (Inferior .. Artifact)
local QUALITY = { "ff9d9d9d", "ffffffff", "ff00e632", "ff0098ff", "ffa335ee", "ffff8000", "ffff3399" }

-- Aktive Sprache. Standard Englisch, bis ApplyLanguageSetting() die richtige wählt.
local tL = Locale.tStrings.en
local strLang = "en"

local function SetLanguage(str)
	if not Locale.tStrings[str] then str = "en" end
	strLang = str
	tL = Locale.tStrings[str]
end

-- Text zu einem Schlüssel; fehlt er in der Sprache, gilt Englisch, sonst der Schlüssel selbst.
local function L(strKey, ...)
	local str = tL[strKey] or Locale.tStrings.en[strKey] or strKey
	if select("#", ...) > 0 then return string.format(str, ...) end
	return str
end

-- Seiten: Reiter-Name -> Seite
local PAGES = {
	{ tab = "TabAdmin", page = "PageAdmin" },
	{ tab = "TabTele",  page = "PageTele" },
	{ tab = "TabLoc",   page = "PageLoc" },
	{ tab = "TabItem",  page = "PageItem" },
	{ tab = "TabZones", page = "PageZones" },
	{ tab = "TabCmds",  page = "PageCmds" },
}

-- Schnellbefehle (nur Befehle, die es in Bezgelor gibt; Text ohne "/c").
-- Beschriftung und Tooltip stehen in Locale.lua als Quick<i> und QuickTip<i>.
local QUICK = {
	{ cmd = "death revive",        color = C.lim },
	{ cmd = "script interrupt",    color = C.yel },
	{ cmd = "loot pinata kill",    color = C.red },
	{ cmd = "script where",        color = C.cya },
	{ cmd = "character level 50",  color = C.vio },
	{ cmd = "currency character add credits 1000000", color = C.ora },
	{ cmd = "mount dismount",      color = C.mag },
	{ cmd = "instance leave",      color = C.cya },
	{ cmd = "death status",        color = C.grey },
}

-- Hauptstaedte/Gebiete: Schnellzugriff auf echte, im Spiel benannte Transmat-Terminals
-- (BindPoint.tbl, 62 Zeilen; der Server sucht den Namen selbst, auch als Praefix/Teilstring).
-- Thayd, Gallow und Skywatch stehen so in apps/bezgelor_world/test/services/bind_point_test.exs
-- (voxan-dev/bezgelor); Illium (Dominion-Hauptstadt) ist nicht im Repo belegt, aber ein
-- falscher Name schlaegt nur harmlos fehl ("No Transmat Terminal called ...").
local ZONES = {
	{ name = "Thayd" },     -- Beschriftung und Tooltip: Zone<i>, ZoneTip<i> in Locale.lua
	{ name = "Illium" },
	{ name = "Gallow" },
	{ name = "Skywatch" },
}

-- Instanzen: Expeditionen, Dungeons, Abenteuer, Raids mit ihrer Welt-ID, aus
-- voxan-dev/bezgelor apps/bezgelor_data/priv/data/instances/*.json (world_id je Datei).
-- Betreten wie ein Spieler: `/c instance enter <WeltID> [veteran]` setzt am Eingang ab
-- (apps/bezgelor_world/lib/bezgelor_world/instances/commands.ex) – keine geratenen Koordinaten.
local INSTANCES = {
	{ kind = "Expedition", name = "Infestation",                       world = 1232 },
	{ kind = "Expedition", name = "Outpost M-13",                      world = 1319 },
	{ kind = "Expedition", name = "Rage Logic",                        world = 1627 },
	{ kind = "Expedition", name = "Space Madness",                     world = 2149 },
	{ kind = "Expedition", name = "The Gauntlet",                      world = 2183 },
	{ kind = "Expedition", name = "Deep Space Exploration",             world = 2188 },
	{ kind = "Expedition", name = "Protostar's SuperMall-in-the-Sky",  world = 3094 },
	{ kind = "Expedition", name = "They Came from Fragment Zero!",     world = 3180 },
	{ kind = "Expedition", name = "Evil from the Ether",               world = 3404 },
	{ kind = "Dungeon", name = "Stormtalon's Lair",                    world = 382 },
	{ kind = "Dungeon", name = "Sanctuary of the Swordmaiden",         world = 1271 },
	{ kind = "Dungeon", name = "Skullcano",                            world = 1263 },
	{ kind = "Dungeon", name = "Ruins of Kel Voreth",                  world = 1336 },
	{ kind = "Dungeon", name = "Protogames Academy",                   world = 3173 },
	{ kind = "Dungeon", name = "Ultimate Protogames",                  world = 2980 },
	{ kind = "Adventure", name = "The Malgrave Trail",                 world = 1181 },
	{ kind = "Adventure", name = "The Hycrest Insurrection",           world = 1149 },
	{ kind = "Adventure", name = "Crimelords of Whitevale",            world = 1323 },
	{ kind = "Adventure", name = "The Siege of Tempest Refuge",        world = 1233 },
	{ kind = "Adventure", name = "War of the Wilds",                   world = 1393 },
	{ kind = "Adventure", name = "Bay of Betrayal",                    world = 3176 },
	{ kind = "Raid", name = "Genetic Archives",                        world = 1462 },
	{ kind = "Raid", name = "Datascape",                               world = 1333 },
	{ kind = "Raid", name = "Redmoon Terror",                          world = 3032 },
	{ kind = "Raid", name = "Initialization Core Y-83",                world = 3040 },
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

-- Datacube-Befehle lesen (wie NexItemAdd): "/c item add 123 [5]", "!item add 123", nackte Zahlen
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

-- Liest die Befehlsliste (ein Befehl pro Zeile): leere Zeilen weg, "#" am Anfang kommentiert
-- eine Zeile aus. Jede Zeile geht unveraendert an Send() - "/c ...", "!..." oder nackt, alles
-- was Send() schon kennt.
local function ParseCmds(str)
	local out = {}
	for line in string.gmatch((str or "") .. "\n", "([^\r\n]*)[\r\n]") do
		local l = Trim(line)
		if l ~= "" and string.sub(l, 1, 1) ~= "#" then
			out[#out + 1] = l
			if #out >= MAX_CMDS then break end
		end
	end
	return out
end

-----------------------------------------------------------------------------------------------
-- Laden
-----------------------------------------------------------------------------------------------
function NexAdmin:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tTele = {}       -- { {name, x, y, z, w} }
	o.tLocs = {}       -- { {x, y, z, w, zone} }
	o.nLocFmt = 1
	o.tItems = {}      -- { {id, count, done} }
	o.nQueue = 0
	o.tCmds = {}       -- { "Befehlszeile", ... }
	o.nCmdIdx = 1      -- Zeiger auf den naechsten Befehl, der mit "Nächster" dran ist
	o.bBang = false
	o.bGod = false     -- was wir zuletzt geschickt haben (der Server beendet es beim Ausloggen)
	o.nPage = 1
	o.bBar = false     -- Minibar sichtbar?
	o.tBarPos = nil    -- { links, oben, rechts, unten }, sobald sie gespeichert wurde
	o.strLangSetting = "auto"   -- "auto" (Client-Sprache), "de", "en" oder "fr"
	return o
end

function NexAdmin:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

-- Wählt die Sprache aus der Einstellung (auto = Sprache des Clients).
function NexAdmin:ApplyLanguageSetting()
	if self.strLangSetting == "auto" or not Locale.tStrings[self.strLangSetting] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(self.strLangSetting)
	end
end

function NexAdmin:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexAdmin.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexAdmin:OnDocLoaded()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BAMain", nil, self)
	if not self.wndMain then
		Print("NexAdmin: " .. L("LoadFail"))
		return
	end
	self.wndMain:Show(false, true)

	for i, p in ipairs(PAGES) do
		self.wndMain:FindChild(p.tab):FindChild("Btn"):SetData(i)
	end
	local tPct = { 1, 10, 40, 100 }
	for _, pct in ipairs(tPct) do
		self.wndMain:FindChild("Dmg" .. pct):FindChild("Btn"):SetData(pct)
	end
	self:ApplyLanguageSetting()
	self:ApplyTexts()
	self:BuildQuick()
	self:BuildZoneQuick()
	self:BuildInstances()

	Apollo.RegisterSlashCommand("nexadmin", "OnSlash", self)
	Apollo.RegisterSlashCommand("nza", "OnSlash", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("NexAdmin_Toggle", "OnToggle", self)
	self:OnInterfaceMenuListHasLoaded()

	self.timer = ApolloTimer.Create(TICK, true, "OnTick", self)
	self.timer:Stop()

	self.wndBar = Apollo.LoadForm(self.xmlDoc, "BAMini", nil, self)
	self:BuildBar()

	self:ShowPage(self.nPage)
	self:UpdateGod()
	self:UpdateMode()
	self:RedrawTele()
	self:RedrawLocs()
	self:RedrawItems()
	self:RedrawCmds()
	self:ApplyBar()
end

function NexAdmin:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexAdmin",
		{ "NexAdmin_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_EscMenu" })
end

-- ---- Speichern (Konto) ----
function NexAdmin:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	if self.wndBar then self.tBarPos = { self.wndBar:GetAnchorOffsets() } end
	return { nVersion = 1, bBar = self.bBar, tBarPos = self.tBarPos, tTele = self.tTele, tLocs = self.tLocs, nLocFmt = self.nLocFmt,
		bBang = self.bBang, nPage = self.nPage, strLang = self.strLangSetting }
end

function NexAdmin:OnRestore(eLevel, t)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account or type(t) ~= "table" then return end
	self.tTele = type(t.tTele) == "table" and t.tTele or {}
	self.tLocs = type(t.tLocs) == "table" and t.tLocs or {}
	self.nLocFmt = LOC_FORMATS[t.nLocFmt] and t.nLocFmt or 1
	self.bBang = t.bBang == true
	self.nPage = PAGES[t.nPage] and t.nPage or 1
	self.bBar = t.bBar == true
	self.tBarPos = nil
	local p = t.tBarPos
	if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number"
		and type(p[3]) == "number" and type(p[4]) == "number" then
		self.tBarPos = { p[1], p[2], p[3], p[4] }
	end
	-- alte Speicherstände haben keine Sprache: dann bleibt es bei "auto"
	if t.strLang == "auto" or (type(t.strLang) == "string" and Locale.tStrings[t.strLang]) then
		self.strLangSetting = t.strLang
	else
		self.strLangSetting = "auto"
	end
	self:ApplyLanguageSetting()
	if self.wndMain then self:Relabel() end
	self:ApplyBar()
end

-----------------------------------------------------------------------------------------------
-- Fenster, Reiter, Slash
-----------------------------------------------------------------------------------------------
function NexAdmin:OnSlash(strCmd, strArg)
	local arg = string.lower(Trim(strArg))
	local strLangArg = string.match(arg, "^lang%s*(%a*)$") or string.match(arg, "^sprache%s*(%a*)$")
		or string.match(arg, "^langue%s*(%a*)$")
	if strLangArg then
		if strLangArg == "" then
			-- ohne Argument: aktuelle Sprache zeigen
		elseif strLangArg == "auto" or Locale.tStrings[strLangArg] then
			self:SetLanguageSetting(strLangArg)
		else
			Print("NexAdmin: " .. L("PrLangUsage"))
			return
		end
		Print("NexAdmin: " .. L("PrLang", self.strLangSetting == "auto" and ("auto → " .. strLang) or strLang))
		return
	elseif arg == "bang" then
		self:OnModeToggle()
		Print("NexAdmin: " .. L(self.bBang and "PrModeBang" or "PrModeSlash"))
		return
	elseif arg == "loc" then
		self:OnLocAdd()
		return
	elseif arg == "bar" or arg == "minibar" then
		self:OnBarToggle()
		return
	elseif arg == "god" then
		self:OnGodToggle()
		return
	end
	self:OnToggle()
end

function NexAdmin:OnToggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then self.wndMain:Close() else self.wndMain:Invoke() end
end

function NexAdmin:OnClose()
	self.wndMain:Close()
end

function NexAdmin:OnTab(wndHandler)
	self:ShowPage(wndHandler:GetData())
end

function NexAdmin:ShowPage(n)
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

function NexAdmin:SetStatus(str, color)
	local wnd = self.wndMain and self.wndMain:FindChild("Status")
	if not wnd then return end
	wnd:SetText(str)
	wnd:SetTextColor(color or "ffd0d4e4")
	self:BarStatus(str, color)
end

-----------------------------------------------------------------------------------------------
-- Minibar: die haeufigsten Knoepfe ohne das grosse Fenster
-----------------------------------------------------------------------------------------------
local BAR_STATUS_SECONDS = 4
local BAR_DAMAGE = { 1, 10, 40, 100 }
-- Zelle -> Nummer des Schnellbefehls in QUICK
local BAR_QUICK = { MiniRevive = 1, MiniKick = 2, MiniBoom = 3 }

-- Einmalig nach dem Laden: den Knoepfen ihre Werte geben.
function NexAdmin:BuildBar()
	if not self.wndBar then return end
	self.wndBar:Show(false, true)
	for _, pct in ipairs(BAR_DAMAGE) do
		self.wndBar:FindChild("MiniDmg" .. pct):FindChild("Btn"):SetData(pct)
	end
	for strCell, i in pairs(BAR_QUICK) do
		self.wndBar:FindChild(strCell):FindChild("Btn"):SetData(i)
	end
	self:LabelBar()
end

function NexAdmin:LabelBar()
	local bar = self.wndBar
	if not bar then return end
	local function set(strCell, strLabel, strTip)
		local cell = bar:FindChild(strCell)
		if strLabel then cell:FindChild("Label"):SetText(strLabel) end
		if strTip then cell:FindChild("Btn"):SetTooltip(strTip) end
	end
	set("MiniOpen", L("BarOpen"), L("BarOpenTip"))
	set("MiniGod", nil, L("GodLabel") .. "  (/c death god on|off)")
	for _, pct in ipairs(BAR_DAMAGE) do set("MiniDmg" .. pct, nil, L("DmgTip", pct, pct)) end
	set("MiniRevive", L("BarRevive"), L("QuickTip1"))
	set("MiniKick", L("BarKick"), L("QuickTip2"))
	set("MiniBoom", L("BarBoom"), L("QuickTip3"))
	set("MiniLoc", L("BarLoc"), L("LocAddTip"))
	bar:FindChild("MiniClose"):SetTooltip(L("BarCloseTip"))
	self:UpdateBar()
end

-- Farbe von GOD und Stand der Befehlsliste auf dem Weiter-Knopf.
function NexAdmin:UpdateBar()
	local bar = self.wndBar
	if not bar then return end
	local god = bar:FindChild("MiniGod")
	god:FindChild("Swatch"):SetBGColor(self.bGod and "cc9dff3a" or "40777788")
	god:FindChild("Edge"):SetBGColor(self.bGod and C.lim or C.grey)
	god:FindChild("Label"):SetTextColor(self.bGod and "ffffffff" or "ffbbbbcc")

	local total = #self.tCmds
	local cur = self.tCmds[self.nCmdIdx]
	local nxt = bar:FindChild("MiniNext")
	nxt:FindChild("Label"):SetText(total == 0 and "▶ –" or ("▶ " .. math.min(self.nCmdIdx - 1, total) .. "/" .. total))
	nxt:FindChild("Btn"):Enable(cur ~= nil)
	nxt:FindChild("Btn"):SetTooltip(cur and L("CmdCurrent", cur) or L(total == 0 and "CmdNone" or "CmdAllSent"))
end

-- Sichtbarkeit und Position aus dem Speicherstand (OnRestore kann vor oder nach dem Laden kommen).
function NexAdmin:ApplyBar()
	local bar = self.wndBar
	if not bar then return end
	local p = self.tBarPos
	if p then bar:SetAnchorOffsets(p[1], p[2], p[3], p[4]) end
	bar:Show(self.bBar)
	self:UpdateBar()
end

-- Knopf "Minibar" im Fensterkopf, das X auf der Leiste und /nza bar.
function NexAdmin:OnBarToggle()
	if not self.wndBar then return end
	self.bBar = not self.bBar
	self.wndBar:Show(self.bBar)
	-- Leiste eingeschaltet: das grosse Fenster braucht es dann nicht mehr
	if self.bBar and self.wndMain and self.wndMain:IsShown() then self.wndMain:Close() end
	self:UpdateBar()
end

-- Kurze Rueckmeldung unter der Leiste, verschwindet von selbst.
function NexAdmin:BarStatus(str, color)
	local wnd = self.wndBar and self.wndBar:FindChild("MiniStatus")
	if not wnd then return end
	wnd:SetText(str)
	wnd:SetTextColor(color or "ffd0d4e4")
	if self.timerBar then self.timerBar:Stop() end
	self.timerBar = ApolloTimer.Create(BAR_STATUS_SECONDS, false, "OnBarStatusTimeout", self)
end

function NexAdmin:OnBarStatusTimeout()
	local wnd = self.wndBar and self.wndBar:FindChild("MiniStatus")
	if wnd then wnd:SetText("") end
end

-----------------------------------------------------------------------------------------------
-- Sprache: alle festen Texte des Fensters werden zur Laufzeit aus Locale.lua gesetzt
-----------------------------------------------------------------------------------------------
-- { Pfad der Fenster, text = Schlüssel, tip = Schlüssel }; der Pfad geht Kind für Kind
-- (gleich benannte Fenster wie "Btn" oder "Hint" sind so eindeutig).
local STATIC = {
	{ { "Subtitle" }, text = "Subtitle" },
	{ { "TabAdmin", "Btn" }, text = "TabAdmin" },
	{ { "TabTele", "Btn" }, text = "TabTele" },
	{ { "TabLoc", "Btn" }, text = "TabLoc" },
	{ { "TabItem", "Btn" }, text = "TabItem" },
	{ { "TabZones", "Btn" }, text = "TabZones" },
	{ { "TabCmds", "Btn" }, text = "TabCmds" },
	{ { "Status" }, text = "StatusReady" },
	{ { "BtnMode" }, tip = "ModeTip" },
	{ { "BtnBar" }, text = "BtnBar", tip = "BtnBarTip" },
	{ { "BtnLang" }, tip = "LangTip" },
	-- Kontrolle
	{ { "GodPanel", "Label" }, text = "GodLabel" },
	{ { "GodPanel", "Hint" }, text = "GodHint" },
	{ { "GodPanel", "BtnGodStatus" }, text = "GodStatus", tip = "GodStatusTip" },
	{ { "DmgHeader" }, text = "DmgHeader" },
	{ { "Dmg1", "Word" }, text = "DmgWord1" },
	{ { "Dmg10", "Word" }, text = "DmgWord10" },
	{ { "Dmg40", "Word" }, text = "DmgWord40" },
	{ { "Dmg100", "Word" }, text = "DmgWord100" },
	{ { "QuickHeader" }, text = "QuickHeader" },
	{ { "CustomLabel" }, text = "CustomLabel" },
	{ { "CustomCmd" }, tip = "CustomTip" },
	{ { "BtnCustom" }, text = "CustomSend" },
	-- Teleports
	{ { "PageTele", "NameLabel" }, text = "NameLabel" },
	{ { "TeleName" }, tip = "TeleNameTip" },
	{ { "HereCell", "Label" }, text = "HereLabel" },
	{ { "HereCell", "Btn" }, tip = "HereTip" },
	{ { "PasteLabel" }, text = "PasteLabel" },
	{ { "TelePaste" }, tip = "PasteTip" },
	{ { "BtnTelePaste" }, text = "PasteApply" },
	{ { "PageTele", "Hint" }, text = "TeleHint" },
	{ { "PageTele", "Empty" }, text = "TeleEmpty" },
	-- Locs
	{ { "AddCell", "Label" }, text = "LocAddLabel" },
	{ { "AddCell", "Btn" }, tip = "LocAddTip" },
	{ { "BtnLocFmt" }, tip = "LocFmtTip" },
	{ { "BtnLocCopyAll" }, text = "LocCopyAll", tip = "LocCopyAllTip" },
	{ { "BtnLocClear" }, text = "LocClear", tip = "LocClearTip" },
	{ { "PageLoc", "Hint" }, text = "LocHint" },
	{ { "PageLoc", "Empty" }, text = "LocEmpty" },
	-- Items
	{ { "IdLabel" }, text = "IdLabel" },
	{ { "CountLabel" }, text = "CountLabel" },
	{ { "QuickCell", "Label" }, text = "ItemGet" },
	{ { "QuickCell", "Btn" }, tip = "ItemGetTip" },
	{ { "PageItem", "Hint" }, text = "ItemHint" },
	{ { "BtnRead" }, text = "Read" },
	{ { "BtnGetAll" }, text = "GetAll" },
	{ { "BtnItemClear" }, text = "Clear" },
	-- Gebiete
	{ { "ZoneLabel" }, text = "ZoneLabel" },
	{ { "ZoneName" }, tip = "ZoneNameTip" },
	{ { "BtnZoneGo" }, text = "ZoneGo", tip = "ZoneGoTip" },
	{ { "BtnZoneHere" }, text = "ZoneHere", tip = "ZoneHereTip" },
	{ { "ZoneHint" }, text = "ZoneHint" },
	{ { "InstHeader" }, text = "InstHeader" },
	{ { "InstHint" }, text = "InstHint" },
	-- Befehle
	{ { "PageCmds", "Hint" }, text = "CmdHint" },
	{ { "BtnCmdRead" }, text = "Read", tip = "CmdReadTip" },
	{ { "BtnCmdBack" }, text = "CmdBack", tip = "CmdBackTip" },
	{ { "NextCell", "Label" }, text = "CmdNext" },
	{ { "BtnCmdNext" }, tip = "CmdNextTip" },
	{ { "BtnCmdSkip" }, text = "CmdSkip", tip = "CmdSkipTip" },
	{ { "BtnCmdClear" }, text = "Clear", tip = "CmdClearTip" },
	{ { "PageCmds", "Empty" }, text = "CmdListEmpty" },
}

local function FindPath(wnd, tPath)
	for _, strName in ipairs(tPath) do
		if not wnd then return nil end
		wnd = wnd:FindChild(strName)
	end
	return wnd
end

-- Setzt alle festen Beschriftungen und Tooltips in der aktuellen Sprache.
function NexAdmin:ApplyTexts()
	if not self.wndMain then return end
	for _, e in ipairs(STATIC) do
		local wnd = FindPath(self.wndMain, e[1])
		if wnd then
			if e.text then wnd:SetText(L(e.text)) end
			if e.tip then wnd:SetTooltip(L(e.tip)) end
		end
	end
	for _, pct in ipairs({ 1, 10, 40, 100 }) do
		local btn = FindPath(self.wndMain, { "Dmg" .. pct, "Btn" })
		if btn then btn:SetTooltip(L("DmgTip", pct, pct)) end
	end
	self:UpdateLang()
	self:LabelBar()
end

-- Beschriftungen einer neu gebauten Listenzeile (kind = "tele" oder "loc").
function NexAdmin:LabelRow(wnd, kind)
	if kind == "tele" then
		wnd:FindChild("BtnUp"):SetTooltip(L("TeleUpTip"))
		wnd:FindChild("GoCell"):FindChild("Label"):SetText(L("TeleGo"))
		wnd:FindChild("BtnDel"):SetTooltip(L("TeleDelTip"))
	else
		wnd:FindChild("Text"):SetTooltip(L("LocTextTip"))
		wnd:FindChild("BtnCopy"):SetText(L("LocCopy"))
		wnd:FindChild("BtnToTele"):SetTooltip(L("LocToTeleTip"))
	end
end

-- Alles neu beschriften (nach einem Sprachwechsel): feste Texte und alle gebauten Listen.
function NexAdmin:Relabel()
	if not self.wndMain then return end
	self:ApplyTexts()
	self:BuildQuick()
	self:BuildZoneQuick()
	self:BuildInstances()
	self:UpdateGod()
	self:UpdateMode()
	self:RedrawTele()
	self:RedrawLocs()
	self:RedrawItems()
	self:RedrawCmds()
	self:OnItemIdChanged()
end

function NexAdmin:UpdateLang()
	local btn = self.wndMain and self.wndMain:FindChild("BtnLang")
	if not btn then return end
	local str = self.strLangSetting == "auto" and L("LangAuto") or string.upper(self.strLangSetting)
	btn:SetText(L("LangLabel", str))
end

function NexAdmin:SetLanguageSetting(str)
	if str ~= "auto" and not Locale.tStrings[str] then return end
	self.strLangSetting = str
	self:ApplyLanguageSetting()
	self:Relabel()
end

-- Knopf im Fensterkopf: auto -> de -> en -> fr -> auto
local LANG_ORDER = { "auto", "de", "en", "fr" }
function NexAdmin:OnLangToggle()
	local nIdx = 1
	for i, str in ipairs(LANG_ORDER) do
		if str == self.strLangSetting then nIdx = i end
	end
	self:SetLanguageSetting(LANG_ORDER[nIdx % #LANG_ORDER + 1])
end

-----------------------------------------------------------------------------------------------
-- Befehl schicken (Weg wie NexItemAdd)
-----------------------------------------------------------------------------------------------
function NexAdmin:Send(line)
	line = Trim(line)
	line = string.gsub(line, "^/c%s+", "")
	line = string.gsub(line, "^!", "")
	if line == "" then return false end
	if self.bBang then
		for _, ch in ipairs(ChatSystemLib.GetChannels()) do
			if ch:GetType() == ChatSystemLib.ChatChannel_Say then
				ch:Send("!" .. line)
				self:SetStatus(L("Sent", "!" .. line), C.lim)
				return true
			end
		end
		self:SetStatus(L("NoSayChannel"), C.red)
		return false
	end
	ChatSystemLib.Command("/c " .. line)
	self:SetStatus(L("Sent", "/c " .. line), C.lim)
	return true
end

function NexAdmin:OnModeToggle()
	self.bBang = not self.bBang
	self:UpdateMode()
end

function NexAdmin:UpdateMode()
	if not self.wndMain then return end
	self.wndMain:FindChild("BtnMode"):SetText(L(self.bBang and "ModeBang" or "ModeSlash"))
end

-----------------------------------------------------------------------------------------------
-- Seite Kontrolle: God Mode, Schaden, Schnellbefehle, eigener Befehl
-----------------------------------------------------------------------------------------------
function NexAdmin:OnGodToggle()
	local bOn = not self.bGod
	if self:Send("death god " .. (bOn and "on" or "off")) then
		self.bGod = bOn
		self:UpdateGod()
	end
end

function NexAdmin:OnGodStatus()
	self:Send("death status")
end

function NexAdmin:UpdateGod()
	if not self.wndMain then return end
	local p = self.wndMain:FindChild("GodPanel")
	if self.bGod then
		p:FindChild("Swatch"):SetBGColor("669dff3a")
		p:FindChild("Edge"):SetBGColor(C.lim)
		p:FindChild("Label"):SetTextColor(C.lim)
		p:FindChild("State"):SetText(L("GodOn"))
		p:FindChild("State"):SetTextColor("ffffffff")
	else
		p:FindChild("Swatch"):SetBGColor("40555566")
		p:FindChild("Edge"):SetBGColor(C.grey)
		p:FindChild("Label"):SetTextColor("ffffffff")
		p:FindChild("State"):SetText(L("GodOff"))
		p:FindChild("State"):SetTextColor("ffbbbbcc")
	end
	self:UpdateBar()
end

function NexAdmin:OnDamage(wndHandler)
	local pct = wndHandler:GetData()
	if not pct then return end
	local target = GameLib.GetTargetUnit and GameLib.GetTargetUnit()
	if not target then
		self:SetStatus(L("NeedTarget"), C.ora)
		return
	end
	self:Send("script damage " .. pct)
end

function NexAdmin:BuildQuick()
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
		wnd:FindChild("Label"):SetText(L("Quick" .. i))
		wnd:FindChild("Edge"):SetBGColor(q.color)
		wnd:FindChild("Swatch"):SetBGColor("33" .. string.sub(q.color, 3))
		local btn = wnd:FindChild("Btn")
		btn:SetData(i)
		btn:SetTooltip(L("QuickTip" .. i))
	end
end

function NexAdmin:OnQuick(wndHandler)
	local q = QUICK[wndHandler:GetData()]
	if q then self:Send(q.cmd) end
end

function NexAdmin:OnCustomSend()
	local box = self.wndMain:FindChild("CustomCmd")
	if self:Send(box:GetText()) then box:SetText("") end
end

-----------------------------------------------------------------------------------------------
-- Seite Teleports
-----------------------------------------------------------------------------------------------
local function SpotText(t)
	return string.format("%s  %s  %s%s", t.x, t.y, t.z, t.w and ("   " .. L("SpotWorld", t.w)) or "")
end

function NexAdmin:AddTele(t)
	if #self.tTele >= MAX_TELE then
		self:SetStatus(L("TeleMax", MAX_TELE), C.ora)
		return false
	end
	self.tTele[#self.tTele + 1] = t
	self:RedrawTele()
	self:SetStatus(L("TeleSaved", t.name), C.cya)
	return true
end

function NexAdmin:OnTeleHere()
	local spot = CurrentSpot()
	if not spot then
		self:SetStatus(L("NoPosition"), C.red)
		return
	end
	local box = self.wndMain:FindChild("TeleName")
	local name = Trim(box:GetText())
	if name == "" then name = (spot.zone or L("DefaultTeleName")) .. " #" .. (#self.tTele + 1) end
	spot.name = name
	spot.zone = nil
	if self:AddTele(spot) then box:SetText("") end
end

function NexAdmin:OnTelePaste()
	local box = self.wndMain:FindChild("TelePaste")
	local spot = ParseSpot(box:GetText())
	if not spot then
		self:SetStatus(L("NoCoords"), C.ora)
		return
	end
	local name = Trim(self.wndMain:FindChild("TeleName"):GetText())
	spot.name = name ~= "" and name or (L("DefaultTeleName") .. " #" .. (#self.tTele + 1))
	if self:AddTele(spot) then
		box:SetText("")
		self.wndMain:FindChild("TeleName"):SetText("")
	end
end

function NexAdmin:RedrawTele()
	if not self.wndMain then return end
	local list = self.wndMain:FindChild("TeleList")
	list:DestroyChildren()
	for i, t in ipairs(self.tTele) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BATeleRow", list, self)
		wnd:FindChild("Name"):SetText(t.name or "")
		wnd:FindChild("Name"):SetData(i)
		wnd:FindChild("Coords"):SetText(SpotText(t))
		self:LabelRow(wnd, "tele")
		wnd:FindChild("GoCell"):FindChild("Btn"):SetData(i)
		wnd:FindChild("BtnUp"):SetData(i)
		wnd:FindChild("BtnUp"):Enable(i > 1)
		wnd:FindChild("BtnDel"):SetData(i)
	end
	list:ArrangeChildrenVert(0)
	self.wndMain:FindChild("PageTele"):FindChild("Empty"):Show(#self.tTele == 0)
end

function NexAdmin:OnTeleGo(wndHandler)
	local t = self.tTele[wndHandler:GetData()]
	if not t then return end
	self:Send(string.format("teleport coordinates %s %s %s%s", t.x, t.y, t.z, t.w and (" " .. t.w) or ""))
end

function NexAdmin:OnTeleRename(wndHandler)
	local t = self.tTele[wndHandler:GetData()]
	if t then t.name = wndHandler:GetText() end
end

function NexAdmin:OnTeleUp(wndHandler)
	local i = wndHandler:GetData()
	if not i or i < 2 or not self.tTele[i] then return end
	self.tTele[i - 1], self.tTele[i] = self.tTele[i], self.tTele[i - 1]
	self:RedrawTele()
end

function NexAdmin:OnTeleDelete(wndHandler)
	local i = wndHandler:GetData()
	local t = i and self.tTele[i]
	if not t then return end
	table.remove(self.tTele, i)
	self:RedrawTele()
	self:SetStatus(L("TeleDeleted", t.name or ""), C.ora)
end

-----------------------------------------------------------------------------------------------
-- Seite Gebiete: Hauptstädte/Zonen (Transmat) und Instanzen (Expeditionen, Dungeons, Abenteuer, Raids)
-----------------------------------------------------------------------------------------------
function NexAdmin:BuildZoneQuick()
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
		wnd:FindChild("Label"):SetText(L("Zone" .. i))
		wnd:FindChild("Edge"):SetBGColor(C.vio)
		wnd:FindChild("Swatch"):SetBGColor("33" .. string.sub(C.vio, 3))
		local btn = wnd:FindChild("Btn")
		btn:SetData(i)
		btn:SetTooltip(L("ZoneTip" .. i) .. "  (/c teleport transmat " .. z.name .. ")")
	end
end

function NexAdmin:OnZoneQuick(wndHandler)
	local z = ZONES[wndHandler:GetData()]
	if z then self:Send("teleport transmat " .. z.name) end
end

function NexAdmin:OnZoneGo()
	local name = Trim(self.wndMain:FindChild("ZoneName"):GetText())
	if name == "" then
		self:SetStatus(L("ZoneNeedName"), C.ora)
		return
	end
	self:Send("teleport transmat " .. name)
end

function NexAdmin:OnZoneHere()
	self:Send("teleport transmat")
end

function NexAdmin:BuildInstances()
	local list = self.wndMain:FindChild("InstList")
	if not list then return end
	list:DestroyChildren()
	for i, inst in ipairs(INSTANCES) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAInstRow", list, self)
		wnd:FindChild("Name"):SetText(inst.name)
		wnd:FindChild("Info"):SetText(L("InstInfo", L("Kind" .. inst.kind), inst.world))
		wnd:FindChild("BtnNormal"):SetText(L("InstEnter"))
		wnd:FindChild("BtnVet"):SetText(L("InstVeteran"))
		local tip = "/c instance enter " .. inst.world
		wnd:FindChild("BtnNormal"):SetData(i)
		wnd:FindChild("BtnNormal"):SetTooltip(tip)
		wnd:FindChild("BtnVet"):SetData(i)
		wnd:FindChild("BtnVet"):SetTooltip(tip .. " veteran")
	end
	list:ArrangeChildrenVert(0)
end

function NexAdmin:OnInstEnter(wndHandler)
	local inst = INSTANCES[wndHandler:GetData()]
	if inst then self:Send("instance enter " .. inst.world) end
end

function NexAdmin:OnInstVeteran(wndHandler)
	local inst = INSTANCES[wndHandler:GetData()]
	if inst then self:Send("instance enter " .. inst.world .. " veteran") end
end

-----------------------------------------------------------------------------------------------
-- Seite Locs
-----------------------------------------------------------------------------------------------
function NexAdmin:LocText(l)
	return LOC_FORMATS[self.nLocFmt].fmt(l)
end

function NexAdmin:OnLocAdd()
	local spot = CurrentSpot()
	if not spot then
		self:SetStatus(L("NoPosition"), C.red)
		return
	end
	if #self.tLocs >= MAX_LOCS then table.remove(self.tLocs, 1) end
	self.tLocs[#self.tLocs + 1] = spot
	self:RedrawLocs()
	self:SetStatus(L("LocSaved", self:LocText(spot)), C.lim)
end

function NexAdmin:OnLocFormat()
	self.nLocFmt = self.nLocFmt % #LOC_FORMATS + 1
	self:RedrawLocs()
end

function NexAdmin:RedrawLocs()
	if not self.wndMain then return end
	self.wndMain:FindChild("BtnLocFmt"):SetText(L("LocFmt", LOC_FORMATS[self.nLocFmt].name))
	local list = self.wndMain:FindChild("LocList")
	list:DestroyChildren()
	for i, l in ipairs(self.tLocs) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BALocRow", list, self)
		wnd:FindChild("Num"):SetText(tostring(i))
		wnd:FindChild("Text"):SetText(self:LocText(l))
		self:LabelRow(wnd, "loc")
		if l.zone then wnd:FindChild("Text"):SetTooltip(l.zone .. (l.w and ("  ·  " .. L("SpotWorld", l.w)) or "")) end
		wnd:FindChild("BtnCopy"):SetData(i)
		wnd:FindChild("BtnToTele"):SetData(i)
		wnd:FindChild("BtnDel"):SetData(i)
	end
	list:ArrangeChildrenVert(0)
	self.wndMain:FindChild("PageLoc"):FindChild("Empty"):Show(#self.tLocs == 0)
end

function NexAdmin:AllLocsText()
	local t = {}
	for _, l in ipairs(self.tLocs) do t[#t + 1] = self:LocText(l) end
	return table.concat(t, "\n")
end

-- Ein ActionConfirmButton legt beim Klick seinen Text in die Zwischenablage (Trick aus dem
-- WildStar-Logger, wie NexCombatLog); der Text wird beim Darueberfahren frisch gesetzt.
local function SetCopy(wnd, str)
	if wnd and wnd.SetActionData and GameLib.CodeEnumConfirmButtonType then
		wnd:SetActionData(GameLib.CodeEnumConfirmButtonType.CopyToClipboard, str)
	end
end

function NexAdmin:OnLocBeforeCopy(wndHandler)
	local l = self.tLocs[wndHandler:GetData()]
	if l then SetCopy(wndHandler, self:LocText(l)) end
end

function NexAdmin:OnLocBeforeCopyAll(wndHandler)
	SetCopy(wndHandler, self:AllLocsText())
end

function NexAdmin:OnCopied()
	self:SetStatus(L("Copied"), C.lim)
end

function NexAdmin:OnLocToTele(wndHandler)
	local l = self.tLocs[wndHandler:GetData()]
	if not l then return end
	self:AddTele({ name = (l.zone or L("LocShort")) .. " #" .. (#self.tTele + 1), x = l.x, y = l.y, z = l.z, w = l.w })
end

function NexAdmin:OnLocDelete(wndHandler)
	local i = wndHandler:GetData()
	if not i or not self.tLocs[i] then return end
	table.remove(self.tLocs, i)
	self:RedrawLocs()
end

function NexAdmin:OnLocClear()
	self.tLocs = {}
	self:RedrawLocs()
	self:SetStatus(L("LocsCleared"), C.ora)
end

-----------------------------------------------------------------------------------------------
-- Seite Items (NexItemAdd eingebaut, plus Schnellfeld ID + Anzahl)
-----------------------------------------------------------------------------------------------
local function ItemLine(id, count)
	return "item add " .. id .. (count > 1 and (" " .. count) or "")
end

function NexAdmin:QuickCount()
	local n = tonumber(Trim(self.wndMain:FindChild("ItemCount"):GetText())) or 1
	return math.max(1, math.min(math.floor(n), 999))
end

function NexAdmin:OnItemIdChanged()
	local id = tonumber(Trim(self.wndMain:FindChild("ItemId"):GetText()))
	local pv = self.wndMain:FindChild("Preview")
	local item = id and Item.GetDataFromId(id)
	if item then
		pv:FindChild("Icon"):SetSprite(item:GetIcon())
		pv:FindChild("Name"):SetText(item:GetName())
		pv:FindChild("Name"):SetTextColor(QUALITY[item:GetItemQuality()] or "ffffffff")
	else
		pv:FindChild("Icon"):SetSprite("")
		pv:FindChild("Name"):SetText(id and L("ItemUnknown") or "")
		pv:FindChild("Name"):SetTextColor("ff9aa0b4")
	end
end

function NexAdmin:OnItemQuick()
	local id = tonumber(Trim(self.wndMain:FindChild("ItemId"):GetText()))
	if not id or id <= 0 then
		self:SetStatus(L("ItemIdMissing"), C.ora)
		return
	end
	self:Send(ItemLine(math.floor(id), self:QuickCount()))
end

function NexAdmin:OnItemRead()
	self.tItems = ParseItems(self.wndMain:FindChild("Input"):GetText())
	self:StopQueue()
	self:RedrawItems()
end

function NexAdmin:OnItemClear()
	self:StopQueue()
	self.tItems = {}
	self.wndMain:FindChild("Input"):SetText("")
	self:RedrawItems()
end

function NexAdmin:RedrawItems()
	if not self.wndMain then return end
	local list = self.wndMain:FindChild("ItemList")
	list:DestroyChildren()
	for i, t in ipairs(self.tItems) do
		local wnd = Apollo.LoadForm(self.xmlDoc, "BAItemRow", list, self)
		local item = Item.GetDataFromId(t.id)
		local name = item and item:GetName() or L("ItemUnknown")
		wnd:FindChild("Name"):SetText(name .. "  (#" .. t.id .. (t.count > 1 and (", " .. t.count .. "x") or "") .. ")")
		if item then
			wnd:FindChild("Icon"):SetSprite(item:GetIcon())
			wnd:FindChild("Name"):SetTextColor(QUALITY[item:GetItemQuality()] or "ffffffff")
		else
			wnd:FindChild("Name"):SetTextColor("ff808080")
		end
		local btn = wnd:FindChild("BtnGet")
		btn:SetData(i)
		btn:SetText(L(t.done and "ItemRowDone" or "ItemRowGet"))
	end
	list:ArrangeChildrenVert(0)
end

function NexAdmin:SendItem(t)
	if self:Send(ItemLine(t.id, t.count)) then t.done = true end
end

function NexAdmin:OnItemGetOne(wndHandler)
	local t = self.tItems[wndHandler:GetData()]
	if not t then return end
	self:SendItem(t)
	self:RedrawItems()
end

function NexAdmin:OnItemGetAll()
	if #self.tItems == 0 then
		self:SetStatus(L("ItemsNeedRead"), C.ora)
		return
	end
	self.nQueue = 1
	self.timer:Start()
	self:OnTick()
end

function NexAdmin:StopQueue()
	self.nQueue = 0
	if self.timer then self.timer:Stop() end
end

function NexAdmin:OnTick()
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

-----------------------------------------------------------------------------------------------
-- Seite Befehle: mehrere Zeilen einfuegen, dann einzeln per Klick durchklicken
-----------------------------------------------------------------------------------------------
function NexAdmin:OnCmdRead()
	self.tCmds = ParseCmds(self.wndMain:FindChild("CmdInput"):GetText())
	self.nCmdIdx = 1
	self:RedrawCmds()
	self:SetStatus(L("CmdReadDone", #self.tCmds), C.cya)
end

function NexAdmin:OnCmdNext()
	local line = self.tCmds[self.nCmdIdx]
	if not line then return end
	if self:Send(line) then
		self.nCmdIdx = self.nCmdIdx + 1
		self:RedrawCmds()
	end
end

function NexAdmin:OnCmdSkip()
	if not self.tCmds[self.nCmdIdx] then return end
	self.nCmdIdx = self.nCmdIdx + 1
	self:RedrawCmds()
	self:SetStatus(L("CmdSkipped"), C.ora)
end

function NexAdmin:OnCmdBack()
	if self.nCmdIdx <= 1 then return end
	self.nCmdIdx = self.nCmdIdx - 1
	self:RedrawCmds()
end

function NexAdmin:OnCmdClear()
	self.tCmds = {}
	self.nCmdIdx = 1
	self.wndMain:FindChild("CmdInput"):SetText("")
	self:RedrawCmds()
	self:SetStatus(L("CmdCleared"), C.ora)
end

function NexAdmin:RedrawCmds()
	if not self.wndMain then return end
	local page = self.wndMain:FindChild("PageCmds")
	local total = #self.tCmds
	local pos = math.min(self.nCmdIdx, total + 1)
	local done = pos - 1
	page:FindChild("CmdCount"):SetText(done .. " / " .. total)
	local cur, nxt = self.tCmds[pos], self.tCmds[pos + 1]
	if total == 0 then
		page:FindChild("CmdCurrent"):SetText(L("CmdNone"))
	elseif cur then
		page:FindChild("CmdCurrent"):SetText(L("CmdCurrent", cur))
	else
		page:FindChild("CmdCurrent"):SetText(L("CmdAllSent"))
	end
	page:FindChild("CmdNext"):SetText(nxt and L("CmdAfter", nxt) or "")
	page:FindChild("BtnCmdNext"):Enable(cur ~= nil)
	page:FindChild("BtnCmdSkip"):Enable(cur ~= nil)
	page:FindChild("BtnCmdBack"):Enable(pos > 1)

	local list = page:FindChild("CmdList")
	list:DestroyChildren()
	for i, line in ipairs(self.tCmds) do
		local row = Apollo.LoadForm(self.xmlDoc, "BACmdRow", list, self)
		row:FindChild("Num"):SetText(tostring(i))
		row:FindChild("Text"):SetText(line)
		if i < pos then
			row:FindChild("Edge"):SetBGColor(C.grey)
			row:FindChild("Num"):SetTextColor("ff777788")
			row:FindChild("Text"):SetTextColor("ff777788")
			row:FindChild("Mark"):SetText("✓")
		elseif i == pos then
			row:FindChild("Edge"):SetBGColor(C.lim)
			row:FindChild("Num"):SetTextColor(C.lim)
			row:FindChild("Text"):SetTextColor("ffffffff")
			row:FindChild("Mark"):SetText("▶")
		else
			row:FindChild("Edge"):SetBGColor(C.grey)
			row:FindChild("Num"):SetTextColor("ff9aa0b4")
			row:FindChild("Text"):SetTextColor("ffc8d0e8")
			row:FindChild("Mark"):SetText("")
		end
	end
	list:ArrangeChildrenVert(0)
	page:FindChild("Empty"):Show(total == 0)
	self:UpdateBar()
end

-- fuer den Smoke-Test
NexAdmin._ParseSpot = ParseSpot
NexAdmin._ParseItems = ParseItems
NexAdmin._ParseCmds = ParseCmds
NexAdmin._Num = Num
NexAdmin._VERSION = VERSION
NexAdmin._ZONES = ZONES
NexAdmin._INSTANCES = INSTANCES

local NexAdminInst = NexAdmin:new()
NexAdminInst:Init()
