-----------------------------------------------------------------------------------------------
-- NexLFG: serverweite Gruppensuche für WildStar (Client 16042).
--
-- Transport: ein eigener Custom-Chatkanal ("NexLFG"). Jeder Client sendet nur seinen EIGENEN
-- Eintrag (kein Weiterleiten fremder Einträge), wiederholt ihn alle 2 Minuten und antwortet auf
-- Sync-Anfragen neu eingeloggter Spieler. Fremde Einträge verfallen nach 5,5 Minuten ohne
-- Wiederholung. Die Kanalzeilen werden aus dem Chatfenster herausgefiltert (ChatLog-Hook).
--
-- Warum kein ICComm für die Einträge: Bezgelor leitet ICComm nicht serverweit zwischen Spielern
-- weiter. Der Kanal "BezgelorLFG" ist eine Leitung nur zwischen diesem Client und dem Server; über
-- ihn kommen die Zahlen der Spielsuche (Abschnitt "Spielsuche").
--
-- Protokoll (Text nach dem Präfix "#LFG1#"), sprachneutral (nur Kürzel/Zahlen):
--   A|<content>|<roles>|<vet>|<level>|<class>|<note>   Eintrag anlegen/aktualisieren
--   D                                                    Eintrag entfernen
--   Q                                                    Sync: alle mit Eintrag senden ihn erneut
-- roles: Bitmaske 1 Tank, 2 Heiler, 4 DD.
--
-- Texte: Locale.lua (de, en, fr). Sprache = Client-Sprache, /lfg lang de|en|fr|auto überschreibt.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "Apollo"
require "ChatSystemLib"
require "GroupLib"

-- Ohne das Modul hat das Kanal-Objekt von ICCommLib.JoinChannel keine Methoden. pcall: fehlt es,
-- läuft das Addon ohne die Zahlen der Spielsuche weiter.
pcall(require, "ICComm")

local Locale = NexLFGLocale
local Json = NexLFGJson
local NexLFG = {}

local kstrChannel = "NexLFG"
local kstrPrefix = "#LFG1#"
local knCustomChannelType = 18        -- ChatSystemLib.ChatChannel_Custom (Bezgelor: Custom = 18)
local knHeartbeat = 120               -- s: eigenen Eintrag wiederholen
local knExpire = 330                  -- s: fremder Eintrag verfällt ohne Wiederholung
local knOwnMaxAge = 3600              -- s: eigener Eintrag läuft nach 1 h automatisch aus
local knSendGap = 2                   -- s: Mindestabstand eigener Sendungen (Server: 15 Zeilen/5 s)
local knNoteMax = 60

local kstrQueueChannel = "BezgelorLFG"
local knQueueEvery = 10               -- s: bei offenem Fenster neu fragen (Server: 10 Fragen/10 s)
local knQueueTimeout = 25             -- s: ohne Antwort gelten die Zahlen als veraltet
local knQueueJoinTimeout = 10         -- s: Server antwortet nicht auf den Beitritt
local knQueueLine = 20                -- Pixel für eine zweite Rollenzeile
local knQueueJoins = 5                -- so oft wird höchstens (neu) beigetreten

local ROLE_TANK, ROLE_HEAL, ROLE_DPS = 1, 2, 4

local kcrTank = "ff4fa8ff"
local kcrHeal = "ff5fe36b"
local kcrDps = "ffff6a6a"
local kcrSeparator = "ff7f8c94"
local kcrGood = "ff7fffb9"
local kcrBad = "ffff6a6a"
local kcrInfo = "ff9fe2ff"
local kcrWanted = "ffffd24a"

-- Inhalte in Anzeigereihenfolge. id kurz (geht über den Chat); Namen in Locale.lua.
local ktContent = {
	{ strGroup = "GroupDungeons" },
	{ id = "PA" }, { id = "STL" }, { id = "KV" }, { id = "SC" }, { id = "SSM" }, { id = "UP" },
	{ strGroup = "GroupAdventures" },
	{ id = "HYC" }, { id = "RIV" }, { id = "WOW" }, { id = "SOT" }, { id = "COW" }, { id = "TMT" }, { id = "BOB" },
	{ strGroup = "GroupRaids" },
	{ id = "GA", bRaid = true }, { id = "DS", bRaid = true }, { id = "RMT", bRaid = true },
	{ strGroup = "GroupOther" },
	{ id = "ANY" }, { id = "OT" },
}
-- Welt-ID des Servers -> Inhalt, für den Namen in der Sprache des Addons. Was hier fehlt
-- (Expeditionen, Schlachtfelder), zeigt den englischen Namen, den der Server mitschickt.
local ktContentByWorld = {
	[3173] = "PA", [382] = "STL", [1336] = "KV", [1263] = "SC", [1271] = "SSM", [2980] = "UP",
	[1149] = "HYC", [1437] = "RIV", [1393] = "WOW", [1233] = "SOT", [1323] = "COW", [1181] = "TMT", [3176] = "BOB",
	[1462] = "GA", [1333] = "DS", [3032] = "RMT",
}

local ktContentById = {}
local ktContentOrder = {}
for i, t in ipairs(ktContent) do
	if t.id then
		ktContentById[t.id] = t
		ktContentOrder[t.id] = i
	end
end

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

-- Text holen; fehlt er in der Sprache, Englisch; Parameter per string.format.
local function T(strKey, ...)
	local str = tL[strKey] or Locale.tStrings.en[strKey] or strKey
	if select("#", ...) > 0 then
		return string.format(str, ...)
	end
	return str
end

local function ClassName(nClass)
	local e = GameLib.CodeEnumClass
	if not e or not nClass then return "" end
	for strKey, nValue in pairs(e) do
		if nValue == nClass then
			return (tL.Classes and tL.Classes[strKey]) or Locale.tStrings.en.Classes[strKey] or strKey
		end
	end
	return ""
end

local function ContentName(strId, bVet)
	local t = ktContentById[strId]
	if not t then return T("Unknown", tostring(strId)) end
	local strName = (tL.Content and tL.Content[strId]) or Locale.tStrings.en.Content[strId] or strId
	if bVet and not t.bRaid then
		strName = T("VetSuffix", strName)
	end
	return strName
end

-----------------------------------------------------------------------------------------------
-- Hilfen
-----------------------------------------------------------------------------------------------

local function Split(str, strSep)
	local t = {}
	local nStart = 1
	while true do
		local nPos = string.find(str, strSep, nStart, true)
		if not nPos then
			table.insert(t, string.sub(str, nStart))
			break
		end
		table.insert(t, string.sub(str, nStart, nPos - 1))
		nStart = nPos + #strSep
	end
	return t
end

local function Sanitize(str, nMax)
	str = tostring(str or "")
	str = str:gsub("[|#\r\n\t]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if nMax and #str > nMax then
		str = str:sub(1, nMax)
	end
	return str
end

local function HasRole(nRoles, n)
	return math.floor((nRoles or 0) / n) % 2 == 1
end

local function ColorText(strText, cr)
	return "<T Font=\"CRB_InterfaceMedium_B\" TextColor=\"" .. cr .. "\">" .. strText .. "</T>"
end

-- Der Client verschluckt Leerzeichen zwischen zwei <T>, darum ein sichtbares Trennzeichen.
local kstrSeparator = ColorText(" · ", kcrSeparator)

local function RolesText(nRoles, bColored)
	local t = {}
	local function add(strKey, cr)
		if bColored then
			table.insert(t, ColorText(T(strKey), cr))
		else
			table.insert(t, T(strKey))
		end
	end
	if HasRole(nRoles, ROLE_TANK) then add("RoleTank", kcrTank) end
	if HasRole(nRoles, ROLE_HEAL) then add("RoleHeal", kcrHeal) end
	if HasRole(nRoles, ROLE_DPS) then add("RoleDps", kcrDps) end
	return table.concat(t, bColored and kstrSeparator or ", ")
end

local function AgeText(nSeconds)
	if nSeconds < 60 then return T("AgeNow") end
	local nMin = math.floor(nSeconds / 60)
	if nMin < 60 then return T("AgeMin", nMin) end
	return T("AgeHour", math.floor(nMin / 60))
end

local function WaitText(nSeconds)
	if nSeconds < 60 then return T("WaitNow") end
	local nMin = math.floor(nSeconds / 60)
	if nMin < 60 then return T("WaitMin", nMin) end
	return T("WaitHour", math.floor(nMin / 60), nMin % 60)
end

-----------------------------------------------------------------------------------------------
-- Addon
-----------------------------------------------------------------------------------------------

function NexLFG:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.nNow = 0                 -- Sekunden seit Laden (vom 1-s-Timer gezählt)
	o.tEntries = {}            -- [strName] = { strContent, nRoles, bVet, nLevel, nClass, strNote, nFirst, nSeen }
	o.tMine = { strContent = "STL", nRoles = 0, bVet = false, strNote = "", bActive = false, nSince = 0 }
	o.tQueue = {}              -- ausgehende Nachrichten
	o.nLastSend = -100
	o.nLastAnnounce = -1000
	o.nAnnounceAt = nil        -- geplante Wiederholung (Sync-Antwort)
	o.bFilter = false
	o.bNotify = true
	o.strTab = "entries"       -- "entries" (eigene Einträge) oder "queue" (Spielsuche)
	o.strQueueState = "idle"   -- idle, joining, ready, refused (Server kennt den Kanal nicht), silent
	o.nQueueJoins = 0          -- Zahl der Beitritte
	o.nQueueId = 0             -- Nummer der letzten Frage
	o.nQueueAsked = -1000
	o.tBoard = nil             -- letzte Antwort: { nPlayers, tRows, nAt }
	o.bFinder = true           -- Zahlen auch im Contentfinder des Spiels
	o.strLangSetting = "auto"  -- "auto" oder "de"/"en"/"fr"
	return o
end

function NexLFG:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function NexLFG:ApplyLanguageSetting()
	if self.strLangSetting == "auto" or not Locale.tStrings[self.strLangSetting] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(self.strLangSetting)
	end
end

function NexLFG:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexLFG.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexLFG:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then
		return
	end
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "NexLFGForm", nil, self)
	self.wndMain:Show(false, true)
	if self.tLocation then
		self.wndMain:MoveToLocation(WindowLocation.new(self.tLocation))
	end

	self:ApplyTexts()
	self.wndMain:FindChild("FilterBtn"):SetCheck(self.bFilter)

	Apollo.RegisterSlashCommand("lfg", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("nexlfg", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("NexLFG_Toggle", "OnToggle", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("WindowManagementReady", "OnWindowManagementReady", self)
	Apollo.RegisterEventHandler("WindowManagementAdd", "OnWindowManagementAdd", self)
	Apollo.RegisterEventHandler("ChatMessage", "OnChatMessage", self)
	Apollo.RegisterEventHandler("ChatJoin", "OnChatJoin", self)
	Apollo.RegisterEventHandler("ChatLeave", "OnChatLeave", self)
	Apollo.RegisterEventHandler("ChatJoinResult", "OnChatJoinResult", self)
	self:OnInterfaceMenuListHasLoaded()

	self.timer = ApolloTimer.Create(1.0, true, "OnTick", self)
	self:SetStatus(T("StConnecting"), kcrInfo)
end

-- Alle festen Texte des Fensters in der aktuellen Sprache setzen.
function NexLFG:ApplyTexts()
	local w = self.wndMain
	if not w then return end
	local function set(strName, strKey, strTipKey)
		local wnd = w:FindChild(strName)
		if wnd then
			wnd:SetText(T(strKey))
			if strTipKey then wnd:SetTooltip(T(strTipKey)) end
		end
	end
	set("Title", "Title")
	set("ContentLabel", "ContentLabel")
	set("RoleLabel", "RoleLabel")
	set("RoleTank", "RoleTank")
	set("RoleHeal", "RoleHeal")
	set("RoleDps", "RoleDps")
	set("Veteran", "Veteran", "VeteranTip")
	set("NoteLabel", "NoteLabel")
	w:FindChild("Note"):SetTooltip(T("NoteTip"))
	set("WithdrawBtn", "Withdraw", "WithdrawTip")
	set("FilterBtn", "Filter")
	set("TabEntries", "TabEntries", "TabEntriesTip")
	set("TabQueue", "TabQueue", "TabQueueTip")
	set("RefreshBtn", "Refresh", "RefreshTip")
	w:FindChild("SubmitBtn"):SetTooltip(T("SubmitTip"))
	self:BuildContentList()
	self:ApplyMineToForm()
	self:ApplyTab()
end

function NexLFG:OnInterfaceMenuListHasLoaded()
	-- Name als Schlüssel bleibt fest, sonst entstehen nach Sprachwechsel zwei Menüeinträge
	if not self.strMenuName then self.strMenuName = T("MenuName") end
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.strMenuName, { "NexLFG_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_GroupFinder" })
end

function NexLFG:OnWindowManagementReady()
	Event_FireGenericEvent("WindowManagementRegister", { strName = "NexLFG" })
	Event_FireGenericEvent("WindowManagementAdd", { wnd = self.wndMain, strName = "NexLFG" })
end

-----------------------------------------------------------------------------------------------
-- Speichern
-----------------------------------------------------------------------------------------------

function NexLFG:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		local m = self.tMine
		return { strContent = m.strContent, nRoles = m.nRoles, bVet = m.bVet, strNote = m.strNote, nVersion = 1 }
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		local tLocation = self.wndMain and self.wndMain:GetLocation():ToTable() or self.tLocation
		return { tLocation = tLocation, bFilter = self.bFilter, bNotify = self.bNotify, strLang = self.strLangSetting, strTab = self.strTab, bFinder = self.bFinder, nVersion = 3 }
	end
end

function NexLFG:OnRestore(eLevel, tData)
	if type(tData) ~= "table" then return end
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		local m = self.tMine
		if ktContentById[tData.strContent] then m.strContent = tData.strContent end
		m.nRoles = tonumber(tData.nRoles) or 0
		m.bVet = tData.bVet and true or false
		m.strNote = Sanitize(tData.strNote, knNoteMax)
		-- bewusst nicht automatisch wieder aktiv: Eintrag nach Relog neu bestätigen
		self:ApplyMineToForm()
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		self.tLocation = tData.tLocation
		self.bFilter = tData.bFilter and true or false
		if tData.bNotify ~= nil then self.bNotify = tData.bNotify and true or false end
		if tData.bFinder ~= nil then self.bFinder = tData.bFinder and true or false end
		if tData.strTab == "queue" then self.strTab = "queue" end
		if type(tData.strLang) == "string" then self.strLangSetting = tData.strLang end
		self:ApplyLanguageSetting()
		if self.wndMain then
			if self.tLocation then self.wndMain:MoveToLocation(WindowLocation.new(self.tLocation)) end
			self.wndMain:FindChild("FilterBtn"):SetCheck(self.bFilter)
			self:ApplyTexts()
		end
	end
end

-----------------------------------------------------------------------------------------------
-- Kanal
-----------------------------------------------------------------------------------------------

function NexLFG:IsOurChannel(channel)
	if channel == nil then return false end
	local ok, strName = pcall(channel.GetName, channel)
	return ok and type(strName) == "string" and strName:lower() == kstrChannel:lower()
end

function NexLFG:FindChannel()
	local ok, tChannels = pcall(ChatSystemLib.GetChannels)
	if not ok or type(tChannels) ~= "table" then return nil end
	for _, channel in ipairs(tChannels) do
		if self:IsOurChannel(channel) then
			return channel
		end
	end
	return nil
end

-- Beitrittsvarianten. Im Client 16042 funktioniert JoinChannel(name, pw) (getestet); die anderen
-- bleiben als Rückfall. ChatJoinResult schaltet zur nächsten.
local ktJoinVariants = {
	{ strName = "JoinChannel(name, pw)", fn = function()
		ChatSystemLib.JoinChannel(kstrChannel, "") end },
	{ strName = "/join", fn = function()
		ChatSystemLib.Command("/join " .. kstrChannel) end },
	{ strName = "JoinChannel(typ, name, pw, order)", fn = function(eType)
		ChatSystemLib.JoinChannel(eType, kstrChannel, "", 0) end },
}

function NexLFG:TryJoin()
	local channel = self:FindChannel()
	if channel then
		self:OnChannelReady(channel)
		return
	end
	if self.nJoinPendingUntil and self.nNow < self.nJoinPendingUntil then
		return
	end
	self.nJoinVariant = (self.nJoinVariant or 0) + 1
	local tVariant = ktJoinVariants[self.nJoinVariant]
	if not tVariant then
		self.bJoinExhausted = true
		return
	end
	self.nJoinPendingUntil = self.nNow + 6
	local eType = ChatSystemLib.ChatChannel_Custom or knCustomChannelType
	local ok, strErr = pcall(tVariant.fn, eType)
	if not ok then
		self:Print(T("PrJoinError", tVariant.strName, tostring(strErr)))
		self.nJoinPendingUntil = self.nNow -- sofort nächste
	end
end

-- (String, Integer): Kanalname laut Server, Ergebnis. Fehlschlag -> nächste Variante.
function NexLFG:OnChatJoinResult(strName, eResult)
	if self.channel then return end
	local tVariant = self.nJoinVariant and ktJoinVariants[self.nJoinVariant]
	if tVariant and self.nJoinVariant > 1 then
		-- die erste Variante ist die bekannte gute; Meldungen erst bei den Rückfällen
		self:Print(T("PrJoinRefused", tVariant.strName, tostring(strName), tostring(eResult)))
	end
	self.nJoinPendingUntil = self.nNow
end

function NexLFG:OnChatJoin(channel)
	if self:IsOurChannel(channel) then
		self:OnChannelReady(channel)
	end
end

function NexLFG:OnChatLeave(channel)
	if self:IsOurChannel(channel) then
		self.channel = nil
		self.nJoinVariant = 0
		self.nJoinPendingUntil = nil
		self.bJoinExhausted = false
		self.bJoinFailShown = false
		self:SetStatus(T("StLeft"), kcrBad)
	end
end

function NexLFG:OnChannelReady(channel)
	local bFirst = self.channel == nil
	self.channel = channel
	self:HookChatLog()
	if bFirst then
		if self.nJoinVariant and self.nJoinVariant > 1 and ktJoinVariants[self.nJoinVariant] then
			self:Print(T("PrJoinedVia", ktJoinVariants[self.nJoinVariant].strName))
		end
		self:SetStatus(T("StLoading"), kcrGood)
		self:Enqueue("Q")
		if self.tMine.bActive then
			self:Announce()
		end
		self.nSyncedAt = self.nNow
		self:RedrawEntries()
	end
end

-- Kanalzeilen nicht im Chatfenster anzeigen. ChatLog registriert "OnChatMessage" per Name;
-- die Methode wird ersetzt und filtert unseren Kanal heraus.
function NexLFG:HookChatLog()
	local addonChat = Apollo.GetAddon("ChatLog")
	if addonChat == nil or addonChat.__NexLFGHooked then return end
	local fnOrig = addonChat.OnChatMessage
	if type(fnOrig) ~= "function" then return end
	local this = self
	addonChat.OnChatMessage = function(tChatLog, channel, tMessage, ...)
		if this:IsOurChannel(channel) then
			return
		end
		return fnOrig(tChatLog, channel, tMessage, ...)
	end
	addonChat.__NexLFGHooked = true
end

function NexLFG:Enqueue(strBody)
	for _, s in ipairs(self.tQueue) do
		if s == strBody then return end
	end
	table.insert(self.tQueue, strBody)
end

function NexLFG:FlushQueue()
	if #self.tQueue == 0 or self.channel == nil then return end
	if self.nNow - self.nLastSend < knSendGap then return end
	local strBody = table.remove(self.tQueue, 1)
	local ok, strErr = pcall(self.channel.Send, self.channel, kstrPrefix .. strBody)
	if not ok then
		self:SetStatus(T("StSendFailed", tostring(strErr)), kcrBad)
	end
	self.nLastSend = self.nNow
end

-----------------------------------------------------------------------------------------------
-- Eigener Eintrag
-----------------------------------------------------------------------------------------------

function NexLFG:BuildAnnounce()
	local m = self.tMine
	local unit = GameLib.GetPlayerUnit()
	local nLevel = unit and unit:GetLevel() or 0
	local nClass = unit and unit:GetClassId() or 0
	return string.format("A|%s|%d|%d|%d|%d|%s", m.strContent, m.nRoles, m.bVet and 1 or 0, nLevel or 0, nClass or 0, Sanitize(m.strNote, knNoteMax))
end

function NexLFG:Announce()
	if not self.tMine.bActive then return end
	self:Enqueue(self:BuildAnnounce())
	self.nLastAnnounce = self.nNow
	self.nAnnounceAt = nil
end

function NexLFG:ReadForm()
	local w = self.wndMain
	local m = self.tMine
	local nRoles = 0
	if w:FindChild("RoleTank"):IsChecked() then nRoles = nRoles + ROLE_TANK end
	if w:FindChild("RoleHeal"):IsChecked() then nRoles = nRoles + ROLE_HEAL end
	if w:FindChild("RoleDps"):IsChecked() then nRoles = nRoles + ROLE_DPS end
	m.nRoles = nRoles
	m.bVet = w:FindChild("Veteran"):IsChecked()
	m.strNote = Sanitize(w:FindChild("Note"):GetText(), knNoteMax)
end

function NexLFG:ApplyMineToForm()
	if not self.wndMain then return end
	local w = self.wndMain
	local m = self.tMine
	w:FindChild("RoleTank"):SetCheck(HasRole(m.nRoles, ROLE_TANK))
	w:FindChild("RoleHeal"):SetCheck(HasRole(m.nRoles, ROLE_HEAL))
	w:FindChild("RoleDps"):SetCheck(HasRole(m.nRoles, ROLE_DPS))
	w:FindChild("Veteran"):SetCheck(m.bVet)
	w:FindChild("Note"):SetText(m.strNote or "")
	for _, wndItem in ipairs(w:FindChild("ContentList"):GetChildren()) do
		local strId = wndItem:GetData()
		if strId then wndItem:SetCheck(strId == m.strContent) end
	end
	w:FindChild("SubmitBtn"):SetText(m.bActive and T("Update") or T("Submit"))
	w:FindChild("WithdrawBtn"):Enable(m.bActive)
end

function NexLFG:OnSubmit()
	self:ReadForm()
	local m = self.tMine
	if m.nRoles == 0 then
		self:SetStatus(T("StNeedRole"), kcrBad)
		return
	end
	if not ktContentById[m.strContent] then
		self:SetStatus(T("StNeedContent"), kcrBad)
		return
	end
	if not m.bActive then m.nSince = self.nNow end
	m.bActive = true
	self:Announce()
	self:ApplyMineToForm()
	if self.channel then
		self:SetStatus(T("StSignedUp", ContentName(m.strContent, m.bVet), RolesText(m.nRoles, false)), kcrGood)
	else
		self:SetStatus(T("StSavedOffline"), kcrInfo)
	end
end

function NexLFG:OnWithdraw()
	if not self.tMine.bActive then return end
	self.tMine.bActive = false
	for i = #self.tQueue, 1, -1 do
		if self.tQueue[i]:sub(1, 2) == "A|" then table.remove(self.tQueue, i) end
	end
	self:Enqueue("D")
	self:ApplyMineToForm()
	self:SetStatus(T("StWithdrawn"), kcrInfo)
end

-----------------------------------------------------------------------------------------------
-- Empfang
-----------------------------------------------------------------------------------------------

local function MessageText(tMessage)
	if type(tMessage) ~= "table" or type(tMessage.arMessageSegments) ~= "table" then return nil end
	local t = {}
	for _, seg in ipairs(tMessage.arMessageSegments) do
		if seg.strText then table.insert(t, seg.strText) end
	end
	return table.concat(t)
end

function NexLFG:OnChatMessage(channel, tMessage)
	if not self:IsOurChannel(channel) then return end
	if self.channel == nil then self:OnChannelReady(channel) end
	local strText = MessageText(tMessage)
	local strSender = tMessage and tMessage.strSender
	if not strText or not strSender or strSender == "" then return end
	if strText:sub(1, #kstrPrefix) ~= kstrPrefix then return end
	local strBody = strText:sub(#kstrPrefix + 1)
	local strOp = strBody:sub(1, 1)
	local bSelf = tMessage.bSelf or (self:PlayerName() == strSender)

	if strOp == "A" then
		local t = Split(strBody, "|")
		local strContent = t[2]
		if not ktContentById[strContent] then return end
		local nRoles = tonumber(t[3]) or 0
		if nRoles <= 0 or nRoles > 7 then return end
		local tOld = self.tEntries[strSender]
		local tEntry = {
			strContent = strContent,
			nRoles = nRoles,
			bVet = t[4] == "1",
			nLevel = tonumber(t[5]) or 0,
			nClass = tonumber(t[6]) or 0,
			strNote = Sanitize(t[7], knNoteMax),
			nFirst = (tOld and tOld.strContent == strContent) and tOld.nFirst or self.nNow,
			nSeen = self.nNow,
			bSelf = bSelf,
		}
		self.tEntries[strSender] = tEntry
		if not tOld and not bSelf then
			self:NotifyNew(strSender, tEntry)
		end
		self:RedrawEntries()
	elseif strOp == "D" then
		if self.tEntries[strSender] then
			self.tEntries[strSender] = nil
			self:RedrawEntries()
		end
	elseif strOp == "Q" then
		if not bSelf and self.tMine.bActive and self.nAnnounceAt == nil then
			if self.nNow - self.nLastAnnounce > 20 then
				self.nAnnounceAt = self.nNow + math.random(1, 8)
			end
		end
	end
end

function NexLFG:NotifyNew(strSender, tEntry)
	if not self.bNotify or not self.tMine.bActive then return end
	if tEntry.strContent ~= self.tMine.strContent and tEntry.strContent ~= "ANY" and self.tMine.strContent ~= "ANY" then return end
	self:Print(T("PrMatch", strSender, ContentName(tEntry.strContent, tEntry.bVet), RolesText(tEntry.nRoles, false)))
end

function NexLFG:PlayerName()
	local unit = GameLib.GetPlayerUnit()
	return unit and unit:GetName() or nil
end

-----------------------------------------------------------------------------------------------
-- Timer
-----------------------------------------------------------------------------------------------

function NexLFG:OnTick()
	self.nNow = self.nNow + 1

	if self.channel == nil then
		if GameLib.GetPlayerUnit() ~= nil and self.nNow >= 5 then
			self:TryJoin()
		end
		if self.bJoinExhausted and not self.bJoinFailShown then
			self.bJoinFailShown = true
			self:SetStatus(T("StJoinFailed", kstrChannel, kstrChannel), kcrBad)
		end
	else
		if self.nSyncedAt and self.nNow - self.nSyncedAt == 4 then
			self:SetStatus(T("StConnectedOk"), kcrGood)
		end
	end

	local m = self.tMine
	if m.bActive then
		if self.nNow - m.nSince > knOwnMaxAge then
			self:OnWithdraw()
			self:Print(T("PrExpired"))
		elseif self.nAnnounceAt and self.nNow >= self.nAnnounceAt then
			self:Announce()
		elseif self.nNow - self.nLastAnnounce >= knHeartbeat then
			self:Announce()
		end
	end

	self:FlushQueue()
	self:QueueTick()

	local bChanged = false
	for strName, t in pairs(self.tEntries) do
		if self.nNow - t.nSeen > knExpire then
			self.tEntries[strName] = nil
			bChanged = true
		end
	end
	if bChanged or (self.nNow % 30 == 0) then
		self:RedrawLists()
	end
end

-----------------------------------------------------------------------------------------------
-- Fenster
-----------------------------------------------------------------------------------------------

function NexLFG:BuildContentList()
	local wndList = self.wndMain:FindChild("ContentList")
	local nScroll = wndList:GetVScrollPos()
	wndList:DestroyChildren()
	for _, t in ipairs(ktContent) do
		if t.strGroup then
			local wnd = Apollo.LoadForm(self.xmlDoc, "ContentHeader", wndList, self)
			wnd:SetText("  " .. T(t.strGroup))
		else
			local wnd = Apollo.LoadForm(self.xmlDoc, "ContentItem", wndList, self)
			wnd:FindChild("Label"):SetText(ContentName(t.id, false))
			wnd:SetData(t.id)
			wnd:SetCheck(t.id == self.tMine.strContent)
		end
	end
	wndList:ArrangeChildrenVert(0)
	wndList:SetVScrollPos(nScroll)
end

function NexLFG:OnContentItem(wndHandler, wndControl)
	local strId = wndHandler:GetData()
	if strId and ktContentById[strId] then
		self.tMine.strContent = strId
		if self.bFilter then self:RedrawLists() end
	end
end

function NexLFG:OnFilterChanged(wndHandler)
	self.bFilter = wndHandler:IsChecked()
	self:RedrawLists()
end

function NexLFG:OnRefresh()
	if self.strTab == "queue" then
		-- höchstens alle 2 s, damit Dauerklicken nicht an das Serverlimit stößt
		if self.strQueueState == "ready" and self.nNow - self.nQueueAsked >= 2 then self:AskQueue() end
		return
	end
	if self.channel == nil then
		self:SetStatus(T("StNotConnected"), kcrBad)
		return
	end
	self:Enqueue("Q")
	if self.tMine.bActive then self:Announce() end
	self:SetStatus(T("StRefreshing"), kcrInfo)
end

function NexLFG:RedrawEntries()
	if not self.wndMain or not self.wndMain:IsShown() then return end
	local wndList = self.wndMain:FindChild("EntryList")
	local nScroll = wndList:GetVScrollPos()
	wndList:DestroyChildren()

	local tSorted = {}
	for strName, t in pairs(self.tEntries) do
		if not self.bFilter or t.strContent == self.tMine.strContent or t.strContent == "ANY" then
			table.insert(tSorted, { strName = strName, t = t })
		end
	end
	table.sort(tSorted, function(a, b)
		local oa, ob = ktContentOrder[a.t.strContent] or 999, ktContentOrder[b.t.strContent] or 999
		if oa ~= ob then return oa < ob end
		return a.t.nFirst < b.t.nFirst
	end)

	local strMe = self:PlayerName()
	for _, e in ipairs(tSorted) do
		local t = e.t
		local wnd = Apollo.LoadForm(self.xmlDoc, "EntryRow", wndList, self)
		wnd:SetData(e.strName)
		wnd:FindChild("Name"):SetText(e.strName)
		wnd:FindChild("Info"):SetText(T("Level", t.nLevel, ClassName(t.nClass), AgeText(self.nNow - t.nFirst)))
		wnd:FindChild("Roles"):SetAML("<P>" .. RolesText(t.nRoles, true) .. "</P>")
		wnd:FindChild("Content"):SetText(ContentName(t.strContent, t.bVet))
		wnd:FindChild("Note"):SetText(t.strNote ~= "" and t.strNote or "–")
		if t.strNote ~= "" then wnd:FindChild("Note"):SetTooltip(t.strNote) end
		local wndWhisper = wnd:FindChild("WhisperBtn")
		local wndInvite = wnd:FindChild("InviteBtn")
		wndWhisper:SetText(T("Whisper"))
		wndInvite:SetText(T("Invite"))
		local bSelf = t.bSelf or e.strName == strMe
		wndWhisper:Enable(not bSelf)
		wndInvite:Enable(not bSelf)
	end
	wndList:ArrangeChildrenVert(0)
	wndList:SetVScrollPos(nScroll)

	local nTotal = 0
	for _ in pairs(self.tEntries) do nTotal = nTotal + 1 end
	self.wndMain:FindChild("TabEntries"):SetText(T("TabCount", T("TabEntries"), nTotal))
	if self.strTab ~= "entries" then return end
	self:ShowEmpty(#tSorted == 0 and T("Empty") or nil)
	self.wndMain:FindChild("Footer"):SetText(T("Footer", nTotal, #tSorted, self.channel and T("Connected") or T("Disconnected")))
end

-- strText: Hinweis anstelle einer leeren Liste, nil blendet ihn aus.
function NexLFG:ShowEmpty(strText)
	local wnd = self.wndMain:FindChild("Empty")
	wnd:Show(strText ~= nil)
	wnd:SetText(strText or "")
end

function NexLFG:RedrawLists()
	self:RedrawEntries()
	self:RedrawQueue()
end

function NexLFG:ApplyTab()
	local w = self.wndMain
	local bQueue = self.strTab == "queue"
	w:FindChild("TabEntries"):SetCheck(not bQueue)
	w:FindChild("TabQueue"):SetCheck(bQueue)
	w:FindChild("EntryList"):Show(not bQueue)
	w:FindChild("QueueList"):Show(bQueue)
	self:RedrawLists()
end

function NexLFG:OnTabEntries()
	self.strTab = "entries"
	self:ApplyTab()
end

function NexLFG:OnTabQueue()
	self.strTab = "queue"
	self:ApplyTab()
end

-----------------------------------------------------------------------------------------------
-- Spielsuche: wie viele Spieler in der Gruppensuche des Spiels warten
--
-- Der Client kennt nur die eigene Anmeldung, also fragt das Addon den Server über einen
-- ICComm-Kanal (nur dieser Client <-> Server, kein anderer Spieler liest mit):
--   Frage    {"v":1,"id":7,"op":"queue.status"}
--   Antwort  {"v":1,"re":7,"ok":true,"data":{"players":3,"maps":[{"world":382,"name":"...",
--             "type":1,"veteran":false,"players":3,"tank":1,"healer":0,"dps":3,
--             "offers":{"dps":2,"tank+dps":1},"waited":95},...]}}
-- Es kommen nur Zahlen, keine Namen. Gefragt wird nur, solange dieses Fenster oder der
-- Contentfinder des Spiels offen ist.
-----------------------------------------------------------------------------------------------

-- Jeder Aufruf auf dem Kanal-Objekt ist abgesichert: der Client kann es ungültig machen. Dann wird
-- es verworfen, und QueueTick tritt neu bei.
function NexLFG:QueueCall(strMethod, ...)
	local channel = self.queueChannel
	if channel == nil then return nil end
	local ok, result = pcall(function(...) return channel[strMethod](channel, ...) end, ...)
	if ok then return result end
	self.queueChannel = nil
	self.strQueueState = "idle"
	return nil
end

function NexLFG:JoinQueueChannel()
	self.nQueueJoins = self.nQueueJoins + 1
	if self.nQueueJoins > knQueueJoins then
		self.strQueueState = "silent"
		self:RedrawQueue()
		return
	end
	self.strQueueState = "joining"
	self.nQueueJoined = self.nNow
	local ok, channel = pcall(function()
		local e = ICCommLib.CodeEnumICCommChannelType
		return ICCommLib.JoinChannel(kstrQueueChannel, e and e.Global or 1)
	end)
	if not ok or channel == nil then
		self.strQueueState = "refused"
		self:RedrawQueue()
		return
	end
	self.queueChannel = channel
	-- Der Client ruft nur Funktionen des registrierten Addon-Objekts auf, also self.
	self:QueueCall("SetJoinResultFunction", "OnQueueJoinResult", self)
	self:QueueCall("SetReceivedMessageFunction", "OnQueueMessage", self)
end

function NexLFG:OnQueueJoinResult(channel, eResult)
	local e = ICCommLib.CodeEnumICCommJoinResult
	if eResult == (e and e.Join or 5) then
		if self.strQueueState ~= "ready" then self:QueueReady() end
	else
		self.strQueueState = "refused"
		self:RedrawQueue()
	end
end

function NexLFG:QueueReady()
	self.strQueueState = "ready"
	self.nQueueReady = self.nNow
	self:AskQueue()
end

function NexLFG:AskQueue()
	self.nQueueId = self.nQueueId + 1
	self.nQueueAsked = self.nNow
	self:QueueCall("SendMessage", string.format('{"v":1,"id":%d,"op":"queue.status"}', self.nQueueId))
end

function NexLFG:OnQueueMessage(channel, strMessage)
	local t = Json.Decode(strMessage)
	-- Fehler (z. B. "throttled") lassen die alten Zahlen stehen; die nächste Frage kommt von selbst.
	if type(t) ~= "table" or t.ok ~= true or type(t.data) ~= "table" or type(t.data.maps) ~= "table" then return end
	self.tBoard = { nPlayers = tonumber(t.data.players) or 0, tRows = t.data.maps, nAt = self.nNow }
	self:RedrawQueue()
	self:UpdateFinder()
end

function NexLFG:QueueTick()
	if not self.wndMain or GameLib.GetPlayerUnit() == nil then return end
	local bFinder = self.bFinder and self:FinderList() ~= nil
	if not bFinder and not self.wndMain:IsShown() then return end
	local strState = self.strQueueState

	if strState == "idle" then
		self:JoinQueueChannel()
	elseif strState == "joining" or strState == "silent" then
		-- Nach /reloadui ist der Kanal schon offen, und es kommt kein Ergebnis mehr.
		if self:QueueCall("IsReady") then
			self:QueueReady()
		elseif strState == "joining" and self.nNow - self.nQueueJoined >= knQueueJoinTimeout then
			self.strQueueState = "silent"
			self:RedrawQueue()
		end
	elseif strState == "ready" then
		if self.nNow - self.nQueueAsked >= knQueueEvery then self:AskQueue() end
		-- Zahlen von vorhin nicht als aktuell zeigen
		if self.tBoard and self.nNow - self.tBoard.nAt > knQueueTimeout then
			self.tBoard = nil
			self:RedrawQueue()
		end
	end
	if bFinder then self:UpdateFinder() end
end

-- Warum gerade keine Zahlen da sind.
function NexLFG:QueueStateText()
	if self.strQueueState == "refused" then return T("QueueRefused") end
	if self.strQueueState == "silent" then return T("QueueSilent") end
	if self.strQueueState == "ready" and self.nNow - self.nQueueReady > knQueueTimeout then return T("QueueSilent") end
	return T("QueueLoading")
end

local function MapName(tRow)
	local strId = ktContentByWorld[tRow.world]
	local nType = tonumber(tRow.type) or 0
	local strName = strId and ContentName(strId, false) or tostring(tRow.name or "?")
	if nType >= 10 and nType <= 15 then return T("PrimeSuffix", strName) end
	if tRow.veteran then return T("VetSuffix", strName) end
	return strName
end

-- Ober- und Unterkante eines Fensters um so viele Pixel nach unten schieben.
local function Grow(wnd, nTop, nBottom)
	local l, t, r, b = wnd:GetAnchorOffsets()
	wnd:SetAnchorOffsets(l, t + nTop, r, b + nBottom)
end

-- Rollenangebote einer Zeile: { { nCount = 1, tRoles = { "healer", "dps" } }, ... }, jeder Spieler
-- genau einmal. Erst wer nur eine Rolle anbietet, dann die Mehrfachen. nil: der Inhalt hat keine Rollen.
-- Der Server schickt "offers":{"tank":1,"healer+dps":1}; einer ohne "offers" nur die Summen je Rolle.
local ktOfferOrder = { "tank", "healer", "dps", "tank+healer", "tank+dps", "healer+dps", "tank+healer+dps" }
local ktRoleText = {
	tank = { strKey = "RoleTank", cr = kcrTank },
	healer = { strKey = "RoleHeal", cr = kcrHeal },
	dps = { strKey = "RoleDps", cr = kcrDps },
}

local function Offers(tRow)
	local tCounts = tRow.offers
	if type(tCounts) ~= "table" then
		if not (tRow.tank and tRow.healer and tRow.dps) then return nil end
		tCounts = tRow
	end
	local t = {}
	for _, strOffer in ipairs(ktOfferOrder) do
		local nCount = tonumber(tCounts[strOffer]) or 0
		if nCount > 0 then
			local tRoles = {}
			for strRole in string.gmatch(strOffer, "%a+") do table.insert(tRoles, strRole) end
			table.insert(t, { nCount = nCount, tRoles = tRoles })
		end
	end
	return t
end

-- Bunt, Mehrfache mit Schrägstrich: "1 Tank · 1 Heiler/DD" sind zwei Spieler.
-- Zurück kommen eine oder zwei Zeilen: mehr als drei Angebote passen nicht nebeneinander, dann
-- stehen die Mehrfachen darunter.
local function OffersText(tOffers)
	local tSingle, tMulti = {}, {}
	for _, tOffer in ipairs(tOffers) do
		local tParts = {}
		for i, strRole in ipairs(tOffer.tRoles) do
			local tText = ktRoleText[strRole]
			table.insert(tParts, ColorText((i == 1 and tOffer.nCount .. " " or "") .. T(tText.strKey), tText.cr))
		end
		table.insert(#tParts > 1 and #tOffers > 3 and tMulti or tSingle, table.concat(tParts, ColorText("/", kcrSeparator)))
	end
	local strText = "<P>" .. table.concat(tSingle, kstrSeparator) .. "</P>"
	if #tMulti == 0 then return strText, 1 end
	return strText .. "<P>" .. table.concat(tMulti, kstrSeparator) .. "</P>", 2
end

-- Rollen, die für eine Gruppe (1 Tank, 1 Heiler, 3 DD) noch fehlen. Jeder Spieler füllt nur einen
-- Platz: alle Besetzungen von Tank und Heiler durchgehen, der Rest spielt DD, und die vollste nehmen.
-- Bei Gleichstand bekommt jemand mit zwei Rollen den selteneren Platz (Tank, dann Heiler).
local function MissingRoles(tOffers)
	local function has(tOffer, strWanted)
		for _, strRole in ipairs(tOffer.tRoles) do
			if strRole == strWanted then return true end
		end
		return false
	end
	-- Index des Angebots, das den Platz stellt; 0 = Platz bleibt leer
	local nBest, nTank, nHealer, nDps = -1, 0, 0, 0
	for iTank = 0, #tOffers do
		for iHealer = 0, #tOffers do
			local bOk = (iTank == 0 or has(tOffers[iTank], "tank")) and (iHealer == 0 or has(tOffers[iHealer], "healer"))
				and (iTank == 0 or iTank ~= iHealer or tOffers[iTank].nCount >= 2)
			if bOk then
				local nFree = 0
				for i, tOffer in ipairs(tOffers) do
					if has(tOffer, "dps") then
						nFree = nFree + tOffer.nCount - (i == iTank and 1 or 0) - (i == iHealer and 1 or 0)
					end
				end
				local t, h, d = iTank > 0 and 1 or 0, iHealer > 0 and 1 or 0, math.min(nFree, 3)
				local nScore = (t + h + d) * 4 + t * 2 + h
				if nScore > nBest then nBest, nTank, nHealer, nDps = nScore, t, h, d end
			end
		end
	end
	local t = {}
	if nTank < 1 then table.insert(t, T("RoleTank")) end
	if nHealer < 1 then table.insert(t, T("RoleHeal")) end
	if nDps < 3 then table.insert(t, (3 - nDps) .. " " .. T("RoleDps")) end
	return table.concat(t, ", ")
end

function NexLFG:RedrawQueue()
	if not self.wndMain or not self.wndMain:IsShown() then return end
	local tBoard = self.tBoard
	self.wndMain:FindChild("TabQueue"):SetText(T("TabCount", T("TabQueue"), tBoard and tBoard.nPlayers or "–"))
	if self.strTab ~= "queue" then return end

	local wndList = self.wndMain:FindChild("QueueList")
	local nScroll = wndList:GetVScrollPos()
	wndList:DestroyChildren()

	local tSorted = {}
	local strMine = self.tMine.strContent
	for _, tRow in ipairs(tBoard and tBoard.tRows or {}) do
		if not self.bFilter or strMine == "ANY" or ktContentByWorld[tRow.world] == strMine then
			table.insert(tSorted, { t = tRow, strName = MapName(tRow) })
		end
	end
	table.sort(tSorted, function(a, b)
		if a.t.players ~= b.t.players then return a.t.players > b.t.players end
		if a.strName ~= b.strName then return a.strName < b.strName end
		return a.t.map < b.t.map
	end)

	for _, e in ipairs(tSorted) do
		local t = e.t
		local wnd = Apollo.LoadForm(self.xmlDoc, "QueueRow", wndList, self)
		wnd:FindChild("Count"):SetText(tostring(t.players))
		wnd:FindChild("Content"):SetText(e.strName)
		wnd:FindChild("Wait"):SetText(WaitText(t.waited or 0))
		-- Expeditionen und PvP haben keine Rollen; dann schickt der Server auch keine.
		local tOffers = Offers(t)
		if tOffers then
			local strOffers, nLines = OffersText(tOffers)
			wnd:FindChild("Roles"):SetAML(strOffers)
			if nLines > 1 then
				Grow(wnd, 0, knQueueLine)
				Grow(wnd:FindChild("Roles"), 0, knQueueLine)
				Grow(wnd:FindChild("Missing"), knQueueLine, knQueueLine)
			end
			local strMissing = MissingRoles(tOffers)
			local wndMissing = wnd:FindChild("Missing")
			wndMissing:SetText(strMissing ~= "" and T("QueueMissing", strMissing) or T("QueueComplete"))
			wndMissing:SetTextColor(strMissing ~= "" and kcrWanted or kcrGood)
		end
	end
	wndList:ArrangeChildrenVert(0)
	wndList:SetVScrollPos(nScroll)

	if not tBoard then
		self:ShowEmpty(self:QueueStateText())
		self.wndMain:FindChild("Footer"):SetText("")
	else
		self:ShowEmpty(#tSorted == 0 and (self.bFilter and tBoard.nPlayers > 0 and T("QueueEmptyFilter") or T("QueueEmpty")) or nil)
		self.wndMain:FindChild("Footer"):SetText(T("QueueFooter", tBoard.nPlayers))
	end
end

-----------------------------------------------------------------------------------------------
-- Contentfinder des Spiels (Carbine-Addon "MatchMaker")
--
-- Seine Dateien bleiben unverändert: NexLFG setzt nur eine kleine Zahl in jede Zeile der Liste und
-- schreibt die Einzelheiten in ihren Tooltip. Aufbau der Liste:
--   MasterList > MatchTypeContainer > MatchEntries [> MatchSelectionParent > MatchEntries]
--     > MatchSelection oder PrimeLevelMatchSelection: MatchBtn (GetData = der Inhalt), SelectMatch
-----------------------------------------------------------------------------------------------

local kstrFinderForm = "MatchMakerForm"
local kstrBadge = "NexLFGBadge"
local kstrBlockerDark = "UI_AlphaPercent90" -- so steht es im Fenster des Spiels
local kstrBlockerLight = "UI_AlphaPercent40"
local ktFinderParents = { MatchTypeContainer = true, PrimeMatchTypeContainer = true, MatchSelectionParent = true, MatchEntries = true }
local ktFinderRows = { MatchSelection = true, PrimeLevelMatchSelection = true }

-- Beim Öffnen meldet der Contentfinder sein Fenster der Fensterverwaltung. Daher kommt es, denn
-- Apollo.GetAddon("MatchMaker") hilft nicht: ConfirmRole.lua, Duel.lua und MatchMaker.lua melden sich
-- alle drei unter diesem Namen an, und man bekommt nicht das Objekt mit der Liste.
function NexLFG:OnWindowManagementAdd(tData)
	local wnd = type(tData) == "table" and tData.wnd or nil
	if wnd == nil then return end
	local ok, strName = pcall(wnd.GetName, wnd)
	if ok and strName == kstrFinderForm then self.wndFinder = wnd end
end

-- Die Liste des Contentfinders, nil wenn er zu ist (dann ist sein Fenster zerstört).
function NexLFG:FinderList()
	local function list(wnd)
		if wnd == nil or not wnd:IsValid() then return nil end
		return wnd:FindChild("TabContent:MatchContent:Controls:MasterList")
	end
	local ok, wndList = pcall(list, self.wndFinder)
	if ok and wndList then return wndList end
	self.wndFinder = nil
	ok, wndList = pcall(function() return list(Apollo.FindWindowByName(kstrFinderForm)) end)
	return ok and wndList or nil
end

-- Die Serverzeile zu einem Inhalt des Contentfinders, nil wenn niemand wartet oder sie nicht
-- eindeutig ist (ein Schlachtfeld hat je Stufenbereich eine Zeile mit derselben Welt).
local function FinderRow(tBoard, match)
	local tInfo = match:GetInfo()
	local tFound = nil
	for _, tRow in ipairs(tBoard.tRows) do
		-- nGameId ist nirgends beschrieben: Karte oder Welt. Karten-IDs liegen alle unter den Welt-IDs,
		-- verwechselt werden sie also nicht. Der Name hilft im englischen Client.
		local bSame = tRow.map == tInfo.nGameId or ((tRow.world == tInfo.nGameId or tRow.name == tInfo.strName)
			and tRow.type == tInfo.eMatchType and (tRow.veteran and true or false) == (match:IsVeteran() and true or false))
		if bSame then
			if tFound then return nil end
			tFound = tRow
		end
	end
	return tFound
end

local function FinderTooltip(tRow, tOffers, strMissing)
	local t = { T("FinderCount", tRow.players) }
	if tOffers then
		local tParts = {}
		for _, tOffer in ipairs(tOffers) do
			local tNames = {}
			for _, strRole in ipairs(tOffer.tRoles) do table.insert(tNames, T(ktRoleText[strRole].strKey)) end
			table.insert(tParts, tOffer.nCount .. " " .. table.concat(tNames, "/"))
		end
		table.insert(t, table.concat(tParts, ", "))
		table.insert(t, strMissing ~= "" and T("QueueMissing", strMissing) or T("QueueComplete"))
	end
	table.insert(t, WaitText(tRow.waited or 0))
	return table.concat(t, "\n")
end

function NexLFG:MarkFinderRow(wndRow, tRow)
	local wndBtn = wndRow:FindChild("MatchBtn")
	local wndBadge = wndBtn:FindChild(kstrBadge)
	if tRow == nil then
		if wndBadge then
			wndBadge:Destroy()
			wndBtn:SetTooltip("")
		end
		return
	end
	if not wndBadge then wndBadge = Apollo.LoadForm(self.xmlDoc, kstrBadge, wndBtn, self) end
	local tOffers = Offers(tRow)
	local strMissing = tOffers and MissingRoles(tOffers) or ""
	wndBadge:SetText(tostring(tRow.players))
	wndBadge:SetTextColor(tOffers and strMissing == "" and kcrGood or kcrWanted)
	wndBtn:SetTooltip(FinderTooltip(tRow, tOffers, strMissing))
end

function NexLFG:MarkFinderRows(wndParent, tBoard)
	for _, wnd in ipairs(wndParent:GetChildren()) do
		local strName = wnd:GetName()
		if ktFinderRows[strName] then
			local wndBtn = wnd:FindChild("MatchBtn")
			local match = wndBtn and wndBtn:GetData()
			if match then
				local tRow = tBoard and FinderRow(tBoard, match) or nil
				self:MarkFinderRow(wnd, tRow)
				self.nFinderRows = self.nFinderRows + 1
				if tRow then self.nFinderMarked = self.nFinderMarked + 1 end
				self.strFinderSample = self.strFinderSample or tostring(match:GetInfo().nGameId) .. "/" .. tostring(match:GetInfo().eMatchType)
			end
		elseif ktFinderParents[strName] then
			self:MarkFinderRows(wnd, tBoard)
		end
	end
end

-- Solange man selbst angemeldet ist, legt der Contentfinder eine fast schwarze Fläche (QueueBlocker)
-- über Liste und Beschreibung. Sie bleibt liegen und fängt weiter alle Klicks ab, wird aber heller,
-- damit die Zahlen lesbar sind. Ihre Meldung steht über der Beschreibung, die dafür verschwindet.
function NexLFG:LightenFinder(wndList, bLighten)
	local wndContent = wndList:GetParent():GetParent()
	local wndBlocker = wndContent:FindChild("QueueBlocker")
	local bLight = bLighten and wndBlocker:IsShown()
	wndBlocker:SetBGColor(bLight and kstrBlockerLight or kstrBlockerDark)
	wndContent:FindChild("MatchTypeInfo:TextContainer"):Show(not bLight)
end

-- Abgesichert: ein Fehler hier darf den Contentfinder nicht mitreißen.
function NexLFG:UpdateFinder()
	local wndList = self:FinderList()
	if not wndList then return false end
	self.nFinderRows, self.nFinderMarked, self.strFinderSample = 0, 0, nil
	local tBoard = self.bFinder and self.tBoard or nil
	local ok, strErr = pcall(self.MarkFinderRows, self, wndList, tBoard)
	if ok then ok, strErr = pcall(self.LightenFinder, self, wndList, tBoard ~= nil) end
	self.strFinderError = not ok and tostring(strErr) or nil
	return true
end

-- /lfg finder: Zustand für die Fehlersuche, absichtlich nicht übersetzt.
function NexLFG:PrintFinderInfo()
	local bOpen = self:UpdateFinder()
	self:Print(string.format("finder %s, window %s, channel %s, board %s, rows %d, marked %d, id/type %s, error %s",
		self.bFinder and "on" or "off", bOpen and "found" or "not found", self.strQueueState,
		self.tBoard and #self.tBoard.tRows or "none", bOpen and self.nFinderRows or 0, bOpen and self.nFinderMarked or 0,
		bOpen and self.strFinderSample or "-", self.strFinderError or "-"))
end

function NexLFG:OnWhisper(wndHandler)
	local strName = wndHandler:GetParent():GetData()
	if strName then
		Event_FireGenericEvent("GenericEvent_ChatLogWhisper", strName)
	end
end

function NexLFG:OnInvite(wndHandler)
	local strName = wndHandler:GetParent():GetData()
	if strName then
		local ok = pcall(GroupLib.Invite, strName)
		if ok then
			self:SetStatus(T("StInvited", strName), kcrGood)
		else
			self:SetStatus(T("StInviteFailed", strName), kcrBad)
		end
	end
end

function NexLFG:SetStatus(strText, crColor)
	if not self.wndMain then return end
	local wnd = self.wndMain:FindChild("Status")
	wnd:SetText(strText or "")
	if crColor then wnd:SetTextColor(crColor) end
end

function NexLFG:Print(strText)
	local strLine = "[" .. T("Title") .. "] " .. strText
	local eChannel = ChatSystemLib.ChatChannel_System or ChatSystemLib.ChatChannel_Debug
	if eChannel then
		pcall(ChatSystemLib.PostOnChannel, eChannel, strLine, "")
	else
		Print(strLine)
	end
end

function NexLFG:OnToggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:ApplyMineToForm()
		self.wndMain:Invoke()
		self:RedrawLists()
	end
end

function NexLFG:OnClose()
	self.wndMain:Close()
end

function NexLFG:OnWindowClosed()
	if self.wndMain then
		self:ReadForm()
	end
end

-- /lfg                     Fenster
-- /lfg aus|off|quitter     austragen
-- /lfg ton an|aus          Hinweise (auch: notify on|off)
-- /lfg finder an|aus       Zahlen im Contentfinder (auch: on|off); ohne Zusatz: Zustand
-- /lfg lang de|en|fr|auto  Sprache
function NexLFG:OnSlashCommand(strCmd, strArgs)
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
	elseif strArgs == "aus" or strArgs == "off" or strArgs == "quitter" then
		self:OnWithdraw()
	elseif strArgs == "finder" then
		self:PrintFinderInfo()
	elseif strArgs == "finder an" or strArgs == "finder on" or strArgs == "finder aus" or strArgs == "finder off" then
		self.bFinder = strArgs == "finder an" or strArgs == "finder on"
		self:UpdateFinder()
		self:Print(T(self.bFinder and "PrFinderOn" or "PrFinderOff"))
	elseif strArgs == "ton aus" or strArgs == "notify off" or strArgs == "son off" then
		self.bNotify = false
		self:Print(T("PrNotifyOff"))
	elseif strArgs == "ton an" or strArgs == "notify on" or strArgs == "son on" then
		self.bNotify = true
		self:Print(T("PrNotifyOn"))
	else
		self:OnToggle()
	end
end

local NexLFGInst = NexLFG:new()
NexLFGInst:Init()
