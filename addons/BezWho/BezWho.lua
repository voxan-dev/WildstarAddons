-----------------------------------------------------------------------------------------------
-- BezWho: filterbare Liste der Online-Spieler (WildStar Client 16042, Bezgelor).
--
-- Datenquellen (zusammengeführt pro Spielername):
--   1. /who   ChatSystemLib.Command("/who <text>") -> Event WhoResponse: Stufe, Klasse, Zone.
--             Bezgelor: max. 50 Treffer pro Suche, 10 Suchen pro 60 s, ohne Text = eigene Zone.
--             Ein "Scan" fragt mehrere Texte nacheinander ab (Namen enthalten Text).
--   2. Kanal  Custom-Chatkanal "BezWho": jeder Client mit dem Addon sendet Gilde + Status.
--   3. Gilde  eigene Gildenliste (Guild:RequestMembers -> GuildRoster).
--   4. Nähe   Spieler in Sichtweite (UnitCreated, Unit:GetGuildName).
--   5. Chat   Status (nPresenceState) aus empfangenen Chatnachrichten.
-- /who liefert weder Gilde noch Status; ohne 2.–5. bleiben diese Spalten "–".
--
-- Kanalprotokoll (nach "#WHO1#"):
--   P|<guild>|<presence>   eigene Gilde und Status
--   Q                      Sync-Anfrage: alle senden P erneut
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "Apollo"
require "ChatSystemLib"
require "GroupLib"
require "GuildLib"
require "FriendshipLib"

local Locale = BezWhoLocale
local BezWho = {}

-- Scan: Suchtexte (ein /who je Text). Namen enthalten fast immer einen dieser Vokale.
local ktScanQueries = { "a", "e", "i", "o", "u", "y" }

local kstrChannel = "BezWho"
local kstrPrefix = "#WHO1#"
local knWhoLimit = 9          -- eigene Bremse: höchstens 9 /who pro 60 s (Server: 10)
local knWhoWindow = 60
local knWhoTimeout = 6        -- s ohne Antwort -> nächste Suche
local knHeartbeat = 300       -- s: eigene Gilde/Status erneut senden
local knSendGap = 2
local knStale = 900           -- s: Spieler ohne neue /who- oder Kanaldaten verschwinden
local knMaxRows = 300

local kcrGood = "ff7fffb9"
local kcrBad = "ffff6a6a"
local kcrInfo = "ff9fe2ff"
local kcrOnline = "ff5fe36b"
local kcrAway = "ffffd24f"
local kcrBusy = "ffff6a6a"
local kcrAddon = "ff9fe2ff"

local ktClassKeys = { "Warrior", "Engineer", "Esper", "Medic", "Stalker", "Spellslinger" }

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
	if select("#", ...) > 0 then
		return string.format(str, ...)
	end
	return str
end

local function ClassKey(eClass)
	local e = GameLib.CodeEnumClass
	if not e or eClass == nil then return nil end
	for _, strKey in ipairs(ktClassKeys) do
		if e[strKey] == eClass then return strKey end
	end
	return nil
end

local function ClassName(eClass)
	local strKey = ClassKey(eClass)
	if not strKey then return nil end
	return (tL.Classes and tL.Classes[strKey]) or Locale.tStrings.en.Classes[strKey]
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

local function Sanitize(str, nMax)
	str = tostring(str or ""):gsub("[|#\r\n\t]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if nMax and #str > nMax then str = str:sub(1, nMax) end
	return str
end

local function Split(str, strSep)
	local t, nStart = {}, 1
	while true do
		local nPos = string.find(str, strSep, nStart, true)
		if not nPos then table.insert(t, string.sub(str, nStart)) break end
		table.insert(t, string.sub(str, nStart, nPos - 1))
		nStart = nPos + #strSep
	end
	return t
end

local function PresenceConst(strName, nDefault)
	return (FriendshipLib and FriendshipLib[strName]) or nDefault
end

local function PresenceText(nPresence)
	if nPresence == PresenceConst("AccountPresenceState_Away", 1) then return T("StAway"), kcrAway end
	if nPresence == PresenceConst("AccountPresenceState_Busy", 2) then return T("StBusy"), kcrBusy end
	return T("StOnline"), kcrOnline
end

local function WhoResult(strName, nDefault)
	local e = GameLib.CodeEnumWhoResult
	return (e and e[strName]) or nDefault
end

-----------------------------------------------------------------------------------------------
-- Addon
-----------------------------------------------------------------------------------------------

function BezWho:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.nNow = 0
	o.tPlayers = {}        -- [name] = { nLevel, eClass, strClass, strZone, nSeen, bAddon }
	o.tGuild = {}          -- [name] = { strGuild, strSrc, nAt }
	o.tPresence = {}       -- [name] = { n, nAt }
	o.tWhoSends = {}       -- Zeitpunkte eigener /who
	o.tQueue = {}
	o.nLastSend = -100
	o.nLastHeartbeat = -1000
	o.strSort = "Name"
	o.bSortAsc = true
	o.tClassFilter = {}
	o.strLangSetting = "auto"
	o.nLastScanDone = nil
	return o
end

function BezWho:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

function BezWho:ApplyLanguageSetting()
	if self.strLangSetting == "auto" or not Locale.tStrings[self.strLangSetting] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(self.strLangSetting)
	end
end

function BezWho:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("BezWho.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function BezWho:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end
	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BezWhoForm", nil, self)
	self.wndMain:Show(false, true)
	if self.tLocation then
		self.wndMain:MoveToLocation(WindowLocation.new(self.tLocation))
	end

	-- Klassen-Checkboxen
	local wndRow = self.wndMain:FindChild("ClassRow")
	self.tClassChecks = {}
	for i, strKey in ipairs(ktClassKeys) do
		local eClass = GameLib.CodeEnumClass and GameLib.CodeEnumClass[strKey]
		if eClass then
			local wnd = Apollo.LoadForm(self.xmlDoc, "ClassCheck", wndRow, self)
			local nLeft = (i - 1) * 155
			wnd:SetAnchorOffsets(nLeft, 0, nLeft + 150, 26)
			wnd:SetData(eClass)
			wnd:SetCheck(self.tClassFilter[eClass] and true or false)
			self.tClassChecks[eClass] = wnd
		end
	end
	-- Spaltenköpfe
	for _, strCol in ipairs({ "Name", "Level", "Class", "Guild", "Status", "Zone" }) do
		self.wndMain:FindChild("Sort" .. strCol):SetData(strCol)
	end

	self:ApplyTexts()

	Apollo.RegisterSlashCommand("bwho", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("bezwho", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("BezWho_Toggle", "OnToggle", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("WindowManagementReady", "OnWindowManagementReady", self)
	Apollo.RegisterEventHandler("WhoResponse", "OnWhoResponse", self)
	Apollo.RegisterEventHandler("ChatMessage", "OnChatMessage", self)
	Apollo.RegisterEventHandler("ChatJoin", "OnChatJoin", self)
	Apollo.RegisterEventHandler("ChatLeave", "OnChatLeave", self)
	Apollo.RegisterEventHandler("ChatJoinResult", "OnChatJoinResult", self)
	Apollo.RegisterEventHandler("GuildRoster", "OnGuildRoster", self)
	Apollo.RegisterEventHandler("GuildChange", "OnGuildChange", self)
	Apollo.RegisterEventHandler("UnitCreated", "OnUnitCreated", self)
	Apollo.RegisterEventHandler("FriendshipAccountPersonalStatusUpdate", "OnOwnStatusChanged", self)
	self:OnInterfaceMenuListHasLoaded()

	self.timer = ApolloTimer.Create(1.0, true, "OnTick", self)
end

function BezWho:ApplyTexts()
	local w = self.wndMain
	if not w then return end
	local function set(strName, strKey, strTip)
		local wnd = w:FindChild(strName)
		if not wnd then return end
		if strKey then wnd:SetText(T(strKey)) end
		if strTip then wnd:SetTooltip(T(strTip)) end
	end
	set("Title", "Title")
	set("NameLabel", "NameLabel")
	set("FilterName", nil, "NameTip")
	set("LevelLabel", "LevelLabel")
	set("LevelMin", nil, "LevelTip")
	set("LevelMax", nil, "LevelTip")
	set("GuildLabel", "GuildLabel")
	set("FilterGuild", nil, "GuildTip")
	set("FilterNoGuild", "NoGuild")
	set("ScanBtn", "Scan", "ScanTip")
	set("ZoneBtn", "Zone", "ZoneTip")
	set("ResetBtn", "Reset")
	for eClass, wnd in pairs(self.tClassChecks or {}) do
		wnd:SetText(ClassName(eClass) or "?")
	end
	self:UpdateHeader()
	self:Redraw()
end

function BezWho:UpdateHeader()
	local tCols = { Name = "ColName", Level = "ColLevel", Class = "ColClass", Guild = "ColGuild", Status = "ColStatus", Zone = "ColZone" }
	for strCol, strKey in pairs(tCols) do
		local strText = T(strKey)
		if strCol == self.strSort then
			strText = strText .. (self.bSortAsc and " ^" or " v")
		end
		self.wndMain:FindChild("Sort" .. strCol):SetText(strText)
	end
end

function BezWho:OnInterfaceMenuListHasLoaded()
	if not self.strMenuName then self.strMenuName = T("MenuName") end
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.strMenuName, { "BezWho_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_Social" })
end

function BezWho:OnWindowManagementReady()
	Event_FireGenericEvent("WindowManagementRegister", { strName = "BezWho" })
	Event_FireGenericEvent("WindowManagementAdd", { wnd = self.wndMain, strName = "BezWho" })
end

-----------------------------------------------------------------------------------------------
-- Speichern
-----------------------------------------------------------------------------------------------

function BezWho:OnSave(eLevel)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Account then
		local tLocation = self.wndMain and self.wndMain:GetLocation():ToTable() or self.tLocation
		local tClasses = {}
		for eClass, b in pairs(self.tClassFilter) do if b then table.insert(tClasses, eClass) end end
		return { tLocation = tLocation, strLang = self.strLangSetting, strSort = self.strSort, bSortAsc = self.bSortAsc, tClasses = tClasses, nVersion = 1 }
	end
end

function BezWho:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account or type(tData) ~= "table" then return end
	self.tLocation = tData.tLocation
	if type(tData.strLang) == "string" then self.strLangSetting = tData.strLang end
	if type(tData.strSort) == "string" then self.strSort = tData.strSort end
	if tData.bSortAsc ~= nil then self.bSortAsc = tData.bSortAsc and true or false end
	self.tClassFilter = {}
	for _, eClass in ipairs(tData.tClasses or {}) do self.tClassFilter[eClass] = true end
	self:ApplyLanguageSetting()
	if self.wndMain then
		if self.tLocation then self.wndMain:MoveToLocation(WindowLocation.new(self.tLocation)) end
		for eClass, wnd in pairs(self.tClassChecks or {}) do wnd:SetCheck(self.tClassFilter[eClass] and true or false) end
		self:ApplyTexts()
	end
end

-----------------------------------------------------------------------------------------------
-- /who
-----------------------------------------------------------------------------------------------

-- Wie viele /who sind im laufenden 60-s-Fenster noch frei? Sekunden bis zum nächsten freien.
function BezWho:WhoBudget()
	local tKeep = {}
	for _, n in ipairs(self.tWhoSends) do
		if self.nNow - n < knWhoWindow then table.insert(tKeep, n) end
	end
	self.tWhoSends = tKeep
	if #tKeep < knWhoLimit then return true, 0 end
	return false, knWhoWindow - (self.nNow - tKeep[1])
end

function BezWho:SendWho(strText)
	table.insert(self.tWhoSends, self.nNow)
	self.nSuppressUntil = self.nNow + knWhoTimeout + 2
	self:HookWhoAddon()
	local strCmd = "/who" .. ((strText and strText ~= "") and (" " .. strText) or "")
	pcall(ChatSystemLib.Command, strCmd)
end

-- Eine Suche anstoßen. tJob = { strKind = "scan"|"zone"|"name", tQueries = {...}, nIndex, ... }
function BezWho:StartJob(tJob)
	if self.tJob then
		self:SetStatus(T("StJobRunning"), kcrBad)
		return
	end
	tJob.nIndex = 0
	tJob.nStarted = self.nNow
	tJob.bPartial = false
	tJob.bComplete = true
	tJob.nFound = 0
	tJob.tNames = {}
	self.tJob = tJob
	self:NextQuery()
end

function BezWho:NextQuery()
	local tJob = self.tJob
	if not tJob then return end
	if tJob.bRetry then
		tJob.bRetry = false
	else
		tJob.nIndex = tJob.nIndex + 1
	end
	if tJob.nIndex > #tJob.tQueries then
		self:FinishJob()
		return
	end
	local bFree, nWait = self:WhoBudget()
	if not bFree then
		tJob.nWaitUntil = self.nNow + nWait
		tJob.bRetry = true
		self:SetStatus(T("StWaitingCooldown", nWait), kcrInfo)
		return
	end
	tJob.nWaitUntil = nil
	tJob.nSentAt = self.nNow
	tJob.bAwaiting = true
	if tJob.strKind == "scan" then
		self:SetStatus(T("StScanning", tJob.nIndex, #tJob.tQueries), kcrInfo)
	end
	self:SendWho(tJob.tQueries[tJob.nIndex])
end

function BezWho:FinishJob()
	local tJob = self.tJob
	self.tJob = nil
	if not tJob then return end
	local nCount = 0
	for _ in pairs(tJob.tNames) do nCount = nCount + 1 end
	if tJob.strKind == "scan" then
		-- Wer bei einem vollständigen Scan nicht auftauchte, ist offline.
		if tJob.bComplete and not tJob.bPartial then
			for strName, t in pairs(self.tPlayers) do
				if not tJob.tNames[strName] and not t.bAddonRecent then
					self.tPlayers[strName] = nil
				end
			end
		end
		self.nLastScanDone = self.nNow
		self:SetStatus(tJob.bPartial and T("StScanPartial", nCount) or T("StScanDone", nCount), kcrGood)
	elseif tJob.strKind == "zone" then
		self:SetStatus(T("StZoneDone", nCount), kcrGood)
	else
		self:SetStatus(T("StSearchDone", tJob.strLabel or "", nCount), kcrGood)
	end
	self:Redraw()
end

-- Event: (tResults, eResult, strResponse). Auch von /who, die der Spieler selbst tippt.
function BezWho:OnWhoResponse(tResults, eResult, strResponse)
	local tJob = self.tJob
	if eResult == WhoResult("UnderCooldown", 2) then
		if tJob and tJob.bAwaiting then
			tJob.bAwaiting = false
			tJob.bRetry = true
			tJob.bComplete = false
			tJob.nWaitUntil = self.nNow + 20
			self:SetStatus(T("StCooldown", 20), kcrBad)
		end
		return
	end
	if eResult == WhoResult("Partial", 1) and tJob then
		tJob.bPartial = true
	end
	if type(tResults) == "table" then
		for _, r in ipairs(tResults) do
			if type(r) == "table" and r.strName and r.strName ~= "" then
				local t = self.tPlayers[r.strName] or {}
				t.nLevel = tonumber(r.nLevel) or t.nLevel or 0
				t.eClass = r.eClassId or t.eClass
				t.strClass = r.strClass or t.strClass
				t.strZone = r.strZone or t.strZone
				t.nSeen = self.nNow
				self.tPlayers[r.strName] = t
				if tJob then tJob.tNames[r.strName] = true end
			end
		end
	end
	if tJob and tJob.bAwaiting then
		tJob.bAwaiting = false
		tJob.nNextAt = self.nNow + 1
	end
	self:Redraw()
end

-- Standard-Who-Fenster nicht aufpoppen lassen, solange eigene Suchen laufen.
function BezWho:HookWhoAddon()
	local addonWho = Apollo.GetAddon("Who")
	if addonWho == nil or addonWho.__BezWhoHooked then return end
	local this = self
	for strKey, fn in pairs(addonWho) do
		if type(fn) == "function" and type(strKey) == "string" and strKey:find("WhoResponse") then
			addonWho[strKey] = function(...)
				if this.nSuppressUntil and this.nNow <= this.nSuppressUntil then return end
				return fn(...)
			end
		end
	end
	addonWho.__BezWhoHooked = true
end

function BezWho:OnScan()
	local tQueries = {}
	for _, s in ipairs(ktScanQueries) do table.insert(tQueries, s) end
	self:StartJob({ strKind = "scan", tQueries = tQueries })
end

function BezWho:OnZone()
	self:StartJob({ strKind = "zone", tQueries = { "" } })
end

function BezWho:OnNameSearch()
	local strText = Sanitize(self.wndMain:FindChild("FilterName"):GetText(), 30)
	if strText == "" then return end
	self:StartJob({ strKind = "name", tQueries = { strText }, strLabel = strText })
end

-----------------------------------------------------------------------------------------------
-- Gilde / Status aus anderen Quellen
-----------------------------------------------------------------------------------------------

function BezWho:SetGuild(strName, strGuild, strSrc)
	if not strName or strName == "" or strGuild == nil then return end
	local tOld = self.tGuild[strName]
	-- Addon-Angabe (vom Spieler selbst) hat Vorrang vor älteren Quellen
	if tOld and tOld.strSrc == "SrcAddon" and strSrc ~= "SrcAddon" and self.nNow - tOld.nAt < knStale then return end
	self.tGuild[strName] = { strGuild = strGuild, strSrc = strSrc, nAt = self.nNow }
end

function BezWho:RequestRoster()
	local ok, tGuilds = pcall(GuildLib.GetGuilds)
	if not ok or type(tGuilds) ~= "table" then return end
	local eGuild = GuildLib.GuildType_Guild or 1
	for _, guild in ipairs(tGuilds) do
		local okType, eType = pcall(guild.GetType, guild)
		if okType and eType == eGuild then
			pcall(guild.RequestMembers, guild)
		end
	end
end

function BezWho:OnGuildRoster(arMembers, guildOwner)
	if type(arMembers) ~= "table" or not guildOwner then return end
	local okType, eType = pcall(guildOwner.GetType, guildOwner)
	if not okType or eType ~= (GuildLib.GuildType_Guild or 1) then return end
	local okName, strGuild = pcall(guildOwner.GetName, guildOwner)
	if not okName or not strGuild then return end
	for _, m in ipairs(arMembers) do
		if m.strName then self:SetGuild(m.strName, strGuild, "SrcRoster") end
	end
	self:Redraw()
end

function BezWho:OnGuildChange()
	self:RequestRoster()
	self:QueueOwnInfo()
end

function BezWho:OnUnitCreated(unit)
	if not unit then return end
	local ok, bChar = pcall(unit.IsACharacter, unit)
	if not ok or not bChar then return end
	local okMe, bMe = pcall(unit.IsThePlayer, unit)
	if okMe and bMe then return end
	local okN, strName = pcall(unit.GetName, unit)
	local okG, strGuild = pcall(unit.GetGuildName, unit)
	if okN and okG and strName then
		self:SetGuild(strName, strGuild or "", "SrcNearby")
	end
end

function BezWho:OwnPresence()
	local ok, v = pcall(FriendshipLib.GetPersonalStatus)
	if not ok then return 0 end
	if type(v) == "number" then return v end
	if type(v) == "table" then return tonumber(v.nPresenceState) or 0 end
	return 0
end

function BezWho:OwnGuild()
	local unit = GameLib.GetPlayerUnit()
	if not unit then return "" end
	local ok, strGuild = pcall(unit.GetGuildName, unit)
	return (ok and strGuild) or ""
end

function BezWho:OnOwnStatusChanged()
	self:QueueOwnInfo()
end

-----------------------------------------------------------------------------------------------
-- Kanal BezWho
-----------------------------------------------------------------------------------------------

function BezWho:IsOurChannel(channel)
	if channel == nil then return false end
	local ok, strName = pcall(channel.GetName, channel)
	return ok and type(strName) == "string" and strName:lower() == kstrChannel:lower()
end

function BezWho:FindChannel()
	local ok, tChannels = pcall(ChatSystemLib.GetChannels)
	if not ok or type(tChannels) ~= "table" then return nil end
	for _, channel in ipairs(tChannels) do
		if self:IsOurChannel(channel) then return channel end
	end
	return nil
end

-- Wie BezLFG: JoinChannel(name, pw) funktioniert im Client 16042, /join als Rückfall.
local ktJoinVariants = {
	function() ChatSystemLib.JoinChannel(kstrChannel, "") end,
	function() ChatSystemLib.Command("/join " .. kstrChannel) end,
}

function BezWho:TryJoin()
	local channel = self:FindChannel()
	if channel then self:OnChannelReady(channel) return end
	if self.nJoinPendingUntil and self.nNow < self.nJoinPendingUntil then return end
	self.nJoinVariant = (self.nJoinVariant or 0) + 1
	local fn = ktJoinVariants[self.nJoinVariant]
	if not fn then return end
	self.nJoinPendingUntil = self.nNow + 6
	if not pcall(fn) then self.nJoinPendingUntil = self.nNow end
end

function BezWho:OnChatJoinResult()
	if not self.channel then self.nJoinPendingUntil = self.nNow end
end

function BezWho:OnChatJoin(channel)
	if self:IsOurChannel(channel) then self:OnChannelReady(channel) end
end

function BezWho:OnChatLeave(channel)
	if self:IsOurChannel(channel) then
		self.channel = nil
		self.nJoinVariant = 0
		self.nJoinPendingUntil = nil
	end
end

function BezWho:OnChannelReady(channel)
	local bFirst = self.channel == nil
	self.channel = channel
	self:HookChatLog()
	if bFirst then
		self:Enqueue("Q")
		self:QueueOwnInfo()
		self:RequestRoster()
	end
end

function BezWho:HookChatLog()
	local addonChat = Apollo.GetAddon("ChatLog")
	if addonChat == nil or addonChat.__BezWhoHooked then return end
	local fnOrig = addonChat.OnChatMessage
	if type(fnOrig) ~= "function" then return end
	local this = self
	addonChat.OnChatMessage = function(tChatLog, channel, tMessage, ...)
		if this:IsOurChannel(channel) then return end
		return fnOrig(tChatLog, channel, tMessage, ...)
	end
	addonChat.__BezWhoHooked = true
end

function BezWho:Enqueue(strBody)
	for i, s in ipairs(self.tQueue) do
		if s:sub(1, 1) == strBody:sub(1, 1) then self.tQueue[i] = strBody return end
	end
	table.insert(self.tQueue, strBody)
end

function BezWho:QueueOwnInfo()
	self:Enqueue(string.format("P|%s|%d", Sanitize(self:OwnGuild(), 40), self:OwnPresence()))
	self.nLastHeartbeat = self.nNow
	self.nAnswerAt = nil
end

function BezWho:FlushQueue()
	if #self.tQueue == 0 or self.channel == nil then return end
	if self.nNow - self.nLastSend < knSendGap then return end
	local strBody = table.remove(self.tQueue, 1)
	pcall(self.channel.Send, self.channel, kstrPrefix .. strBody)
	self.nLastSend = self.nNow
end

local function MessageText(tMessage)
	if type(tMessage) ~= "table" or type(tMessage.arMessageSegments) ~= "table" then return nil end
	local t = {}
	for _, seg in ipairs(tMessage.arMessageSegments) do
		if seg.strText then table.insert(t, seg.strText) end
	end
	return table.concat(t)
end

function BezWho:OnChatMessage(channel, tMessage)
	if type(tMessage) ~= "table" then return end
	local strSender = tMessage.strSender
	-- Status aus jeder Chatnachricht (Quelle 5)
	if strSender and strSender ~= "" and tMessage.nPresenceState ~= nil then
		self.tPresence[strSender] = { n = tMessage.nPresenceState, nAt = self.nNow }
	end
	if not self:IsOurChannel(channel) then return end
	if self.channel == nil then self:OnChannelReady(channel) end
	local strText = MessageText(tMessage)
	if not strText or not strSender or strSender == "" then return end
	if strText:sub(1, #kstrPrefix) ~= kstrPrefix then return end
	local strBody = strText:sub(#kstrPrefix + 1)
	local strOp = strBody:sub(1, 1)
	local bSelf = tMessage.bSelf
	if strOp == "P" then
		local t = Split(strBody, "|")
		self:SetGuild(strSender, Sanitize(t[2], 40), "SrcAddon")
		self.tPresence[strSender] = { n = tonumber(t[3]) or 0, nAt = self.nNow }
		local tPlayer = self.tPlayers[strSender]
		if tPlayer then
			tPlayer.bAddon = true
			tPlayer.nAddonAt = self.nNow
		end
		self.tAddonUsers = self.tAddonUsers or {}
		self.tAddonUsers[strSender] = self.nNow
		self:Redraw()
	elseif strOp == "Q" and not bSelf then
		if self.nAnswerAt == nil and self.nNow - self.nLastHeartbeat > 20 then
			self.nAnswerAt = self.nNow + math.random(1, 10)
		end
	end
end

-----------------------------------------------------------------------------------------------
-- Timer
-----------------------------------------------------------------------------------------------

function BezWho:OnTick()
	self.nNow = self.nNow + 1

	if self.channel == nil and GameLib.GetPlayerUnit() ~= nil and self.nNow >= 6 then
		self:TryJoin()
	end

	-- eigene Info
	if self.channel then
		if self.nAnswerAt and self.nNow >= self.nAnswerAt then
			self:QueueOwnInfo()
		elseif self.nNow - self.nLastHeartbeat >= knHeartbeat then
			self:QueueOwnInfo()
			self:RequestRoster()
		end
	end
	self:FlushQueue()

	-- laufende Suche
	local tJob = self.tJob
	if tJob then
		if tJob.bAwaiting and self.nNow - tJob.nSentAt >= knWhoTimeout then
			tJob.bAwaiting = false
			tJob.bComplete = false
			self:NextQuery()
		elseif not tJob.bAwaiting and tJob.nWaitUntil then
			local nLeft = tJob.nWaitUntil - self.nNow
			if nLeft <= 0 then
				self:NextQuery()
			elseif self.nNow % 5 == 0 then
				self:SetStatus(T("StWaitingCooldown", nLeft), kcrInfo)
			end
		elseif not tJob.bAwaiting and tJob.nNextAt and self.nNow >= tJob.nNextAt then
			tJob.nNextAt = nil
			self:NextQuery()
		end
	end

	-- veraltete Einträge
	if self.nNow % 30 == 0 then
		for strName, t in pairs(self.tPlayers) do
			local nLast = math.max(t.nSeen or 0, (self.tAddonUsers and self.tAddonUsers[strName]) or 0)
			t.bAddonRecent = self.tAddonUsers and self.tAddonUsers[strName] and (self.nNow - self.tAddonUsers[strName] < knHeartbeat * 2)
			if self.nNow - nLast > knStale then self.tPlayers[strName] = nil end
		end
		self:Redraw()
	end
end

-----------------------------------------------------------------------------------------------
-- Liste
-----------------------------------------------------------------------------------------------

function BezWho:ReadFilter()
	local w = self.wndMain
	local f = {}
	f.strName = Lower(Sanitize(w:FindChild("FilterName"):GetText()))
	f.nMin = tonumber(w:FindChild("LevelMin"):GetText())
	f.nMax = tonumber(w:FindChild("LevelMax"):GetText())
	f.strGuild = Lower(Sanitize(w:FindChild("FilterGuild"):GetText()))
	f.bNoGuild = w:FindChild("FilterNoGuild"):IsChecked()
	f.tClasses = {}
	f.bAnyClass = false
	for eClass, wnd in pairs(self.tClassChecks or {}) do
		if wnd:IsChecked() then
			f.tClasses[eClass] = true
			f.bAnyClass = true
		end
	end
	self.tClassFilter = f.tClasses
	return f
end

function BezWho:BuildRows()
	local f = self:ReadFilter()
	local tRows = {}
	for strName, p in pairs(self.tPlayers) do
		local g = self.tGuild[strName]
		local strGuild = g and g.strGuild or nil
		local bShow = true
		if f.strName ~= "" and not Lower(strName):find(f.strName, 1, true) then bShow = false end
		if bShow and f.nMin and (p.nLevel or 0) < f.nMin then bShow = false end
		if bShow and f.nMax and (p.nLevel or 0) > f.nMax then bShow = false end
		if bShow and f.bAnyClass and not f.tClasses[p.eClass] then bShow = false end
		if bShow then
			if f.bNoGuild then
				if strGuild and strGuild ~= "" then bShow = false end
			elseif f.strGuild ~= "" then
				if not strGuild or not Lower(strGuild):find(f.strGuild, 1, true) then bShow = false end
			end
		end
		if bShow then
			local tPres = self.tPresence[strName]
			table.insert(tRows, {
				strName = strName, p = p, strGuild = strGuild, strGuildSrc = g and g.strSrc,
				nPresence = tPres and tPres.n or 0,
				bAddon = self.tAddonUsers and self.tAddonUsers[strName] ~= nil,
			})
		end
	end
	local strSort, bAsc = self.strSort, self.bSortAsc
	local function key(r)
		if strSort == "Level" then return r.p.nLevel or 0 end
		if strSort == "Class" then return Lower(r.p.strClass or ClassName(r.p.eClass) or "") end
		if strSort == "Guild" then return Lower(r.strGuild or "~") end
		if strSort == "Status" then return r.nPresence or 0 end
		if strSort == "Zone" then return Lower(r.p.strZone or "~") end
		return Lower(r.strName)
	end
	table.sort(tRows, function(a, b)
		local ka, kb = key(a), key(b)
		if ka == kb then return Lower(a.strName) < Lower(b.strName) end
		if bAsc then return ka < kb else return ka > kb end
	end)
	return tRows
end

function BezWho:Redraw()
	if not self.wndMain or not self.wndMain:IsShown() then return end
	local wndList = self.wndMain:FindChild("PlayerList")
	local nScroll = wndList:GetVScrollPos()
	wndList:DestroyChildren()
	local tRows = self:BuildRows()
	local strMe = GameLib.GetPlayerUnit() and GameLib.GetPlayerUnit():GetName()
	for i, r in ipairs(tRows) do
		if i > knMaxRows then break end
		local wnd = Apollo.LoadForm(self.xmlDoc, "PlayerRow", wndList, self)
		wnd:SetData(r.strName)
		local wndName = wnd:FindChild("Name")
		wndName:SetText(r.strName)
		if r.bAddon then
			wndName:SetTextColor(kcrAddon)
			wndName:SetTooltip(T("TipAddon"))
		end
		wnd:FindChild("Level"):SetText(tostring(r.p.nLevel or "?"))
		wnd:FindChild("Class"):SetText(r.p.strClass or ClassName(r.p.eClass) or T("Unknown"))
		local wndGuild = wnd:FindChild("Guild")
		if r.strGuild and r.strGuild ~= "" then
			wndGuild:SetText(r.strGuild)
			wndGuild:SetTooltip(T("TipGuildSource", T(r.strGuildSrc or "SrcNearby")))
		else
			wndGuild:SetText(T("Unknown"))
		end
		local strStatus, crStatus = PresenceText(r.nPresence)
		local wndStatus = wnd:FindChild("Status")
		wndStatus:SetText(strStatus)
		wndStatus:SetTextColor(crStatus)
		local wndZone = wnd:FindChild("Zone")
		wndZone:SetText(r.p.strZone or T("Unknown"))
		if r.p.strZone then wndZone:SetTooltip(r.p.strZone) end
		local wndWhisper, wndInvite = wnd:FindChild("WhisperBtn"), wnd:FindChild("InviteBtn")
		wndWhisper:SetText(T("Whisper"))
		wndInvite:SetText(T("Invite"))
		local bSelf = r.strName == strMe
		wndWhisper:Enable(not bSelf)
		wndInvite:Enable(not bSelf)
	end
	wndList:ArrangeChildrenVert(0)
	wndList:SetVScrollPos(nScroll)

	local nTotal, nGuildKnown = 0, 0
	for strName in pairs(self.tPlayers) do
		nTotal = nTotal + 1
		local g = self.tGuild[strName]
		if g and g.strGuild and g.strGuild ~= "" then nGuildKnown = nGuildKnown + 1 end
	end
	local wndEmpty = self.wndMain:FindChild("Empty")
	wndEmpty:Show(#tRows == 0)
	wndEmpty:SetText(nTotal == 0 and T("Empty") or T("EmptyFiltered"))
	local strLast = T("Never")
	if self.nLastScanDone then
		local n = self.nNow - self.nLastScanDone
		strLast = n < 60 and T("AgoSec", n) or T("AgoMin", math.floor(n / 60))
	end
	self.wndMain:FindChild("Footer"):SetText(T("Footer", nTotal, #tRows, nGuildKnown, strLast))
end

function BezWho:OnFilterChanged()
	self:Redraw()
end

function BezWho:OnResetFilter()
	local w = self.wndMain
	w:FindChild("FilterName"):SetText("")
	w:FindChild("LevelMin"):SetText("")
	w:FindChild("LevelMax"):SetText("")
	w:FindChild("FilterGuild"):SetText("")
	w:FindChild("FilterNoGuild"):SetCheck(false)
	for _, wnd in pairs(self.tClassChecks or {}) do wnd:SetCheck(false) end
	self:Redraw()
end

function BezWho:OnSort(wndHandler)
	local strCol = wndHandler:GetData()
	if not strCol then return end
	if self.strSort == strCol then
		self.bSortAsc = not self.bSortAsc
	else
		self.strSort = strCol
		self.bSortAsc = strCol ~= "Level"
	end
	self:UpdateHeader()
	self:Redraw()
end

function BezWho:OnWhisper(wndHandler)
	local strName = wndHandler:GetParent():GetData()
	if strName then Event_FireGenericEvent("GenericEvent_ChatLogWhisper", strName) end
end

function BezWho:OnInvite(wndHandler)
	local strName = wndHandler:GetParent():GetData()
	if not strName then return end
	if pcall(GroupLib.Invite, strName) then
		self:SetStatus(T("StInvited", strName), kcrGood)
	else
		self:SetStatus(T("StInviteFailed", strName), kcrBad)
	end
end

function BezWho:SetStatus(strText, crColor)
	if not self.wndMain then return end
	local wnd = self.wndMain:FindChild("Status")
	wnd:SetText(strText or "")
	if crColor then wnd:SetTextColor(crColor) end
end

function BezWho:Print(strText)
	local strLine = "[" .. T("Title") .. "] " .. strText
	local eChannel = ChatSystemLib.ChatChannel_System or ChatSystemLib.ChatChannel_Debug
	if eChannel then
		pcall(ChatSystemLib.PostOnChannel, eChannel, strLine, "")
	else
		Print(strLine)
	end
end

function BezWho:OnToggle()
	if not self.wndMain then return end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self.wndMain:Invoke()
		self:Redraw()
	end
end

function BezWho:OnClose()
	self.wndMain:Close()
end

function BezWho:OnWindowClosed()
end

-- /bwho              Fenster
-- /bwho scan         Server scannen (öffnet das Fenster)
-- /bwho lang xx      Sprache de|en|fr|auto
function BezWho:OnSlashCommand(strCmd, strArgs)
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
	elseif strArgs == "scan" then
		if not self.wndMain:IsShown() then self:OnToggle() end
		self:OnScan()
	else
		self:OnToggle()
	end
end

local BezWhoInst = BezWho:new()
BezWhoInst:Init()
