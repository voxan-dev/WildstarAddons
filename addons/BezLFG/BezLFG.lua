-----------------------------------------------------------------------------------------------
-- BezLFG: serverweite Gruppensuche für WildStar (Client 16042).
--
-- Transport: ein eigener Custom-Chatkanal ("BezLFG"). Jeder Client sendet nur seinen EIGENEN
-- Eintrag (kein Weiterleiten fremder Einträge), wiederholt ihn alle 2 Minuten und antwortet auf
-- Sync-Anfragen neu eingeloggter Spieler. Fremde Einträge verfallen nach 5,5 Minuten ohne
-- Wiederholung. Die Kanalzeilen werden aus dem Chatfenster herausgefiltert (ChatLog-Hook).
--
-- Warum kein ICComm: Bezgelor öffnet per ICCommLib.JoinChannel nur den Kanal "BezgelorFieldKit"
-- und leitet ICComm nicht zwischen Spielern weiter (FieldKitHandler: alle anderen -> BadName).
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

local Locale = BezLFGLocale
local BezLFG = {}

local kstrChannel = "BezLFG"
local kstrPrefix = "#LFG1#"
local knCustomChannelType = 18        -- ChatSystemLib.ChatChannel_Custom (Bezgelor: Custom = 18)
local knHeartbeat = 120               -- s: eigenen Eintrag wiederholen
local knExpire = 330                  -- s: fremder Eintrag verfällt ohne Wiederholung
local knOwnMaxAge = 3600              -- s: eigener Eintrag läuft nach 1 h automatisch aus
local knSendGap = 2                   -- s: Mindestabstand eigener Sendungen (Server: 15 Zeilen/5 s)
local knNoteMax = 60

local ROLE_TANK, ROLE_HEAL, ROLE_DPS = 1, 2, 4

local kcrTank = "ff4fa8ff"
local kcrHeal = "ff5fe36b"
local kcrDps = "ffff6a6a"
local kcrGood = "ff7fffb9"
local kcrBad = "ffff6a6a"
local kcrInfo = "ff9fe2ff"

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

local function RolesText(nRoles, bColored)
	local t = {}
	local function add(strKey, cr)
		if bColored then
			table.insert(t, "<T Font=\"CRB_InterfaceMedium_B\" TextColor=\"" .. cr .. "\">" .. T(strKey) .. "</T>")
		else
			table.insert(t, T(strKey))
		end
	end
	if HasRole(nRoles, ROLE_TANK) then add("RoleTank", kcrTank) end
	if HasRole(nRoles, ROLE_HEAL) then add("RoleHeal", kcrHeal) end
	if HasRole(nRoles, ROLE_DPS) then add("RoleDps", kcrDps) end
	return table.concat(t, bColored and " " or ", ")
end

local function AgeText(nSeconds)
	if nSeconds < 60 then return T("AgeNow") end
	local nMin = math.floor(nSeconds / 60)
	if nMin < 60 then return T("AgeMin", nMin) end
	return T("AgeHour", math.floor(nMin / 60))
end

-----------------------------------------------------------------------------------------------
-- Addon
-----------------------------------------------------------------------------------------------

function BezLFG:new(o)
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
	o.strLangSetting = "auto"  -- "auto" oder "de"/"en"/"fr"
	return o
end

function BezLFG:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function BezLFG:ApplyLanguageSetting()
	if self.strLangSetting == "auto" or not Locale.tStrings[self.strLangSetting] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(self.strLangSetting)
	end
end

function BezLFG:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("BezLFG.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function BezLFG:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then
		return
	end
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BezLFGForm", nil, self)
	self.wndMain:Show(false, true)
	if self.tLocation then
		self.wndMain:MoveToLocation(WindowLocation.new(self.tLocation))
	end

	self:ApplyTexts()
	self.wndMain:FindChild("FilterBtn"):SetCheck(self.bFilter)

	Apollo.RegisterSlashCommand("lfg", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("bezlfg", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("BezLFG_Toggle", "OnToggle", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("WindowManagementReady", "OnWindowManagementReady", self)
	Apollo.RegisterEventHandler("ChatMessage", "OnChatMessage", self)
	Apollo.RegisterEventHandler("ChatJoin", "OnChatJoin", self)
	Apollo.RegisterEventHandler("ChatLeave", "OnChatLeave", self)
	Apollo.RegisterEventHandler("ChatJoinResult", "OnChatJoinResult", self)
	self:OnInterfaceMenuListHasLoaded()

	self.timer = ApolloTimer.Create(1.0, true, "OnTick", self)
	self:SetStatus(T("StConnecting"), kcrInfo)
end

-- Alle festen Texte des Fensters in der aktuellen Sprache setzen.
function BezLFG:ApplyTexts()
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
	set("EntriesLabel", "EntriesLabel")
	set("FilterBtn", "Filter")
	set("Empty", "Empty")
	set("RefreshBtn", "Refresh", "RefreshTip")
	w:FindChild("SubmitBtn"):SetTooltip(T("SubmitTip"))
	self:BuildContentList()
	self:ApplyMineToForm()
	self:RedrawEntries()
end

function BezLFG:OnInterfaceMenuListHasLoaded()
	-- Name als Schlüssel bleibt fest, sonst entstehen nach Sprachwechsel zwei Menüeinträge
	if not self.strMenuName then self.strMenuName = T("MenuName") end
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.strMenuName, { "BezLFG_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_GroupFinder" })
end

function BezLFG:OnWindowManagementReady()
	Event_FireGenericEvent("WindowManagementRegister", { strName = "BezLFG" })
	Event_FireGenericEvent("WindowManagementAdd", { wnd = self.wndMain, strName = "BezLFG" })
end

-----------------------------------------------------------------------------------------------
-- Speichern
-----------------------------------------------------------------------------------------------

function BezLFG:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character then
		local m = self.tMine
		return { strContent = m.strContent, nRoles = m.nRoles, bVet = m.bVet, strNote = m.strNote, nVersion = 1 }
	elseif eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		local tLocation = self.wndMain and self.wndMain:GetLocation():ToTable() or self.tLocation
		return { tLocation = tLocation, bFilter = self.bFilter, bNotify = self.bNotify, strLang = self.strLangSetting, nVersion = 2 }
	end
end

function BezLFG:OnRestore(eLevel, tData)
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

function BezLFG:IsOurChannel(channel)
	if channel == nil then return false end
	local ok, strName = pcall(channel.GetName, channel)
	return ok and type(strName) == "string" and strName:lower() == kstrChannel:lower()
end

function BezLFG:FindChannel()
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

function BezLFG:TryJoin()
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
function BezLFG:OnChatJoinResult(strName, eResult)
	if self.channel then return end
	local tVariant = self.nJoinVariant and ktJoinVariants[self.nJoinVariant]
	if tVariant and self.nJoinVariant > 1 then
		-- die erste Variante ist die bekannte gute; Meldungen erst bei den Rückfällen
		self:Print(T("PrJoinRefused", tVariant.strName, tostring(strName), tostring(eResult)))
	end
	self.nJoinPendingUntil = self.nNow
end

function BezLFG:OnChatJoin(channel)
	if self:IsOurChannel(channel) then
		self:OnChannelReady(channel)
	end
end

function BezLFG:OnChatLeave(channel)
	if self:IsOurChannel(channel) then
		self.channel = nil
		self.nJoinVariant = 0
		self.nJoinPendingUntil = nil
		self.bJoinExhausted = false
		self.bJoinFailShown = false
		self:SetStatus(T("StLeft"), kcrBad)
	end
end

function BezLFG:OnChannelReady(channel)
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
function BezLFG:HookChatLog()
	local addonChat = Apollo.GetAddon("ChatLog")
	if addonChat == nil or addonChat.__BezLFGHooked then return end
	local fnOrig = addonChat.OnChatMessage
	if type(fnOrig) ~= "function" then return end
	local this = self
	addonChat.OnChatMessage = function(tChatLog, channel, tMessage, ...)
		if this:IsOurChannel(channel) then
			return
		end
		return fnOrig(tChatLog, channel, tMessage, ...)
	end
	addonChat.__BezLFGHooked = true
end

function BezLFG:Enqueue(strBody)
	for _, s in ipairs(self.tQueue) do
		if s == strBody then return end
	end
	table.insert(self.tQueue, strBody)
end

function BezLFG:FlushQueue()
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

function BezLFG:BuildAnnounce()
	local m = self.tMine
	local unit = GameLib.GetPlayerUnit()
	local nLevel = unit and unit:GetLevel() or 0
	local nClass = unit and unit:GetClassId() or 0
	return string.format("A|%s|%d|%d|%d|%d|%s", m.strContent, m.nRoles, m.bVet and 1 or 0, nLevel or 0, nClass or 0, Sanitize(m.strNote, knNoteMax))
end

function BezLFG:Announce()
	if not self.tMine.bActive then return end
	self:Enqueue(self:BuildAnnounce())
	self.nLastAnnounce = self.nNow
	self.nAnnounceAt = nil
end

function BezLFG:ReadForm()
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

function BezLFG:ApplyMineToForm()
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

function BezLFG:OnSubmit()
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

function BezLFG:OnWithdraw()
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

function BezLFG:OnChatMessage(channel, tMessage)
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

function BezLFG:NotifyNew(strSender, tEntry)
	if not self.bNotify or not self.tMine.bActive then return end
	if tEntry.strContent ~= self.tMine.strContent and tEntry.strContent ~= "ANY" and self.tMine.strContent ~= "ANY" then return end
	self:Print(T("PrMatch", strSender, ContentName(tEntry.strContent, tEntry.bVet), RolesText(tEntry.nRoles, false)))
end

function BezLFG:PlayerName()
	local unit = GameLib.GetPlayerUnit()
	return unit and unit:GetName() or nil
end

-----------------------------------------------------------------------------------------------
-- Timer
-----------------------------------------------------------------------------------------------

function BezLFG:OnTick()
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

	local bChanged = false
	for strName, t in pairs(self.tEntries) do
		if self.nNow - t.nSeen > knExpire then
			self.tEntries[strName] = nil
			bChanged = true
		end
	end
	if bChanged or (self.nNow % 30 == 0) then
		self:RedrawEntries()
	end
end

-----------------------------------------------------------------------------------------------
-- Fenster
-----------------------------------------------------------------------------------------------

function BezLFG:BuildContentList()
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

function BezLFG:OnContentItem(wndHandler, wndControl)
	local strId = wndHandler:GetData()
	if strId and ktContentById[strId] then
		self.tMine.strContent = strId
		if self.bFilter then self:RedrawEntries() end
	end
end

function BezLFG:OnFilterChanged(wndHandler)
	self.bFilter = wndHandler:IsChecked()
	self:RedrawEntries()
end

function BezLFG:OnRefresh()
	if self.channel == nil then
		self:SetStatus(T("StNotConnected"), kcrBad)
		return
	end
	self:Enqueue("Q")
	if self.tMine.bActive then self:Announce() end
	self:SetStatus(T("StRefreshing"), kcrInfo)
end

function BezLFG:RedrawEntries()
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

	self.wndMain:FindChild("Empty"):Show(#tSorted == 0)
	local nTotal = 0
	for _ in pairs(self.tEntries) do nTotal = nTotal + 1 end
	self.wndMain:FindChild("Footer"):SetText(T("Footer", nTotal, #tSorted, self.channel and T("Connected") or T("Disconnected")))
end

function BezLFG:OnWhisper(wndHandler)
	local strName = wndHandler:GetParent():GetData()
	if strName then
		Event_FireGenericEvent("GenericEvent_ChatLogWhisper", strName)
	end
end

function BezLFG:OnInvite(wndHandler)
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

function BezLFG:SetStatus(strText, crColor)
	if not self.wndMain then return end
	local wnd = self.wndMain:FindChild("Status")
	wnd:SetText(strText or "")
	if crColor then wnd:SetTextColor(crColor) end
end

function BezLFG:Print(strText)
	local strLine = "[" .. T("Title") .. "] " .. strText
	local eChannel = ChatSystemLib.ChatChannel_System or ChatSystemLib.ChatChannel_Debug
	if eChannel then
		pcall(ChatSystemLib.PostOnChannel, eChannel, strLine, "")
	else
		Print(strLine)
	end
end

function BezLFG:OnToggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:ApplyMineToForm()
		self.wndMain:Invoke()
		self:RedrawEntries()
	end
end

function BezLFG:OnClose()
	self.wndMain:Close()
end

function BezLFG:OnWindowClosed()
	if self.wndMain then
		self:ReadForm()
	end
end

-- /lfg                     Fenster
-- /lfg aus|off|quitter     austragen
-- /lfg ton an|aus          Hinweise (auch: notify on|off)
-- /lfg lang de|en|fr|auto  Sprache
function BezLFG:OnSlashCommand(strCmd, strArgs)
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

local BezLFGInst = BezLFG:new()
BezLFGInst:Init()
