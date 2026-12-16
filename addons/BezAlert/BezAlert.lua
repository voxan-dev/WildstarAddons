-----------------------------------------------------------------------------------------------
-- BezAlert: macht das WildStar-Symbol in der Windows-Taskleiste auffaellig, wenn etwas passiert,
-- waehrend du in einem anderen Fenster bist.
--
-- Der Kern ist ein einziger Aufruf: Apollo.AlertAppWindow(). Laut API-Doku laesst er das Symbol
-- des Clients in der Taskleiste blinken, aber nur, wenn das Spiel gerade NICHT den Fokus hat
-- (unter Windows macht das die Funktion FlashWindow: das Symbol blinkt und bleibt orange, bis
-- du das Fenster wieder anklickst). Ist das Spiel im Vordergrund, passiert nichts. Darum stoert
-- es auch nicht, wenn ein Ausloeser im normalen Spiel feuert (z. B. du greifst selbst an).
--
-- Ausloeser (je einzeln abschaltbar):
--   attack   du kommst in den Kampf oder bekommst Schaden von jemand anderem
--   whisper  Fluestern (auch Konto-Fluestern) von anderen
--   group    Gruppeneinladung
--   dungeon  Platz in der Gruppensuche gefunden (Dungeon, Abenteuer, PvP) oder Rollencheck
--   ready    Bereitschaftscheck der Gruppe
--
-- Dazu, ebenfalls je Ausloeser abschaltbar, ein farbiges, pulsierendes Banner oben im Bild,
-- damit du beim Zurueckkommen siehst, WARUM es geblinkt hat.
--
-- Befehle: /balert (Optionen), /balert test, /balert an, /balert aus
-----------------------------------------------------------------------------------------------

require "Window"
require "Apollo"
require "GameLib"
require "ChatSystemLib"

local kstrVersion = "1.0.0"

-- Reihenfolge = Reihenfolge im Optionsfenster.
-- strColor ohne Alpha (RRGGBB), bFlash/bBanner = Vorgaben, nCooldown = Sekunden zwischen zwei
-- Alarmen derselben Art (Kampf feuert sonst bei jedem Treffer).
local karTriggers = {
	{ strKey = "attack",  strColor = "ff3b3b", bFlash = true, bBanner = false, nCooldown = 20 },
	{ strKey = "whisper", strColor = "d65cff", bFlash = true, bBanner = true,  nCooldown = 2 },
	{ strKey = "group",   strColor = "2fe08a", bFlash = true, bBanner = true,  nCooldown = 2 },
	{ strKey = "dungeon", strColor = "ffaa1a", bFlash = true, bBanner = true,  nCooldown = 2 },
	{ strKey = "ready",   strColor = "3fc2ff", bFlash = true, bBanner = true,  nCooldown = 2 },
}
local ktTriggerByKey = {}
for _, t in ipairs(karTriggers) do ktTriggerByKey[t.strKey] = t end

local knBannerSeconds = 8      -- so lange bleibt das Banner stehen
local knPulseTick = 0.05       -- Takt fuer das Pulsieren
local knTestDelay = 5          -- Sekunden bis zum Testalarm (Zeit zum Wegklicken)

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 then return "en" elseif nId == 3 then return "fr" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
end

local ktStrings = {
	en = {
		title = "BezAlert",
		colFlash = "Taskbar", colBanner = "Banner",
		attack = "Attacked", whisper = "Whisper", group = "Group invite", dungeon = "Group finder", ready = "Ready check",
		descAttack = "You enter combat or take damage from someone else",
		descWhisper = "Someone whispers you (also account whispers)",
		descGroup = "Someone invites you to a group",
		descDungeon = "Your queue pops, or a role check starts",
		descReady = "Your group starts a ready check",
		bnAttack = "UNDER ATTACK", bnAttackBy = "UNDER ATTACK: %s",
		bnWhisper = "WHISPER FROM %s",
		bnGroup = "GROUP INVITE FROM %s",
		bnDungeon = "GROUP FINDER: YOUR GROUP IS READY", bnDungeonProgress = "GROUP FINDER: A SPOT IN A RUNNING GROUP",
		bnRoleCheck = "GROUP FINDER: ROLE CHECK",
		bnReady = "READY CHECK", bnReadyMsg = "READY CHECK: %s",
		bnTest = "BEZALERT TEST: THE TASKBAR ICON SHOULD BLINK NOW",
		someone = "someone",
		master = "BezAlert active",
		test = "Test in 5 s",
		testStarted = "Test alarm in %d seconds. Click into another window now.",
		on = "BezAlert on.", off = "BezAlert off. Turn it on again with /balert on.",
		noApi = "This client has no Apollo.AlertAppWindow, only the banner works.",
		hint = "The taskbar icon only blinks while the game is in the background.",
		help = "BezAlert %s: /balert (options), /balert test, /balert on, /balert off",
	},
	de = {
		title = "BezAlert",
		colFlash = "Taskleiste", colBanner = "Banner",
		attack = "Angriff", whisper = "Flüstern", group = "Gruppeneinladung", dungeon = "Gruppensuche", ready = "Bereitschaftscheck",
		descAttack = "Du kommst in den Kampf oder bekommst Schaden von jemand anderem",
		descWhisper = "Jemand flüstert dich an (auch Konto-Flüstern)",
		descGroup = "Jemand lädt dich in eine Gruppe ein",
		descDungeon = "Die Gruppensuche hat einen Platz, oder ein Rollencheck beginnt",
		descReady = "Deine Gruppe startet einen Bereitschaftscheck",
		bnAttack = "DU WIRST ANGEGRIFFEN", bnAttackBy = "ANGRIFF: %s",
		bnWhisper = "FLÜSTERN VON %s",
		bnGroup = "GRUPPENEINLADUNG VON %s",
		bnDungeon = "GRUPPENSUCHE: DEINE GRUPPE IST BEREIT", bnDungeonProgress = "GRUPPENSUCHE: PLATZ IN LAUFENDER GRUPPE",
		bnRoleCheck = "GRUPPENSUCHE: ROLLENCHECK",
		bnReady = "BEREITSCHAFTSCHECK", bnReadyMsg = "BEREITSCHAFTSCHECK: %s",
		bnTest = "BEZALERT-TEST: DAS TASKLEISTENSYMBOL SOLLTE JETZT BLINKEN",
		someone = "jemand",
		master = "BezAlert aktiv",
		test = "Test in 5 s",
		testStarted = "Testalarm in %d Sekunden. Jetzt in ein anderes Fenster klicken.",
		on = "BezAlert an.", off = "BezAlert aus. Wieder an mit /balert an.",
		noApi = "Dieser Client hat kein Apollo.AlertAppWindow, nur das Banner funktioniert.",
		hint = "Das Symbol blinkt nur, solange das Spiel im Hintergrund ist.",
		help = "BezAlert %s: /balert (Optionen), /balert test, /balert an, /balert aus",
	},
}

local BezAlert = {}

function BezAlert:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = o:DefaultSettings()
	o.tLastFired = {}
	o.nBannerLeft = 0
	o.nPulse = 0
	return o
end

function BezAlert:DefaultSettings()
	local t = { bEnabled = true, tFlash = {}, tBanner = {} }
	for _, tr in ipairs(karTriggers) do
		t.tFlash[tr.strKey] = tr.bFlash
		t.tBanner[tr.strKey] = tr.bBanner
	end
	return t
end

function BezAlert:Init()
	-- true: Knopf unter Esc -> "Konfigurieren" ruft OnConfigure
	Apollo.RegisterAddon(self, true, "BezAlert", {})
end

function BezAlert:L(strKey)
	local t = ktStrings[self.strLang] or ktStrings.en
	return t[strKey] or ktStrings.en[strKey] or strKey
end

function BezAlert:Print(str)
	Print("BezAlert: " .. str)
end

-----------------------------------------------------------------------------------------------
-- Laden
-----------------------------------------------------------------------------------------------

function BezAlert:OnLoad()
	self.strLang = DetectLanguage()
	self.xmlDoc = XmlDoc.CreateFromFile("BezAlert.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function BezAlert:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end

	-- Die Ereignisse. Jedes ruft am Ende nur self:Fire(Art, Text) auf.
	Apollo.RegisterEventHandler("UnitEnteredCombat", "OnUnitEnteredCombat", self)
	Apollo.RegisterEventHandler("CombatLogDamage", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("ChatMessage", "OnChatMessage", self)
	Apollo.RegisterEventHandler("Group_Invited", "OnGroupInvited", self)
	Apollo.RegisterEventHandler("MatchingGameReady", "OnMatchingGameReady", self)
	Apollo.RegisterEventHandler("MatchingRoleCheckStarted", "OnMatchingRoleCheckStarted", self)
	Apollo.RegisterEventHandler("Group_ReadyCheck", "OnGroupReadyCheck", self)

	Apollo.RegisterSlashCommand("balert", "OnSlash", self)
	Apollo.RegisterSlashCommand("bezalert", "OnSlash", self)

	self.bHasApi = type(Apollo.AlertAppWindow) == "function"

	self.wndBanner = Apollo.LoadForm(self.xmlDoc, "BezAlertBanner", "FixedHudStratumHigh", self)
	if self.wndBanner then self.wndBanner:Show(false, true) end
	self.timerPulse = ApolloTimer.Create(knPulseTick, true, "OnPulse", self)
	self.timerPulse:Stop()
end

-----------------------------------------------------------------------------------------------
-- Speichern (Konto-Ebene: gleiche Einstellungen fuer alle Charaktere)
-----------------------------------------------------------------------------------------------

function BezAlert:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	return { nVersion = 1, tSettings = self.tSettings }
end

function BezAlert:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return end
	if type(tData) ~= "table" or type(tData.tSettings) ~= "table" then return end
	local tIn = tData.tSettings
	local t = self:DefaultSettings()
	if tIn.bEnabled ~= nil then t.bEnabled = tIn.bEnabled == true end
	-- nur bekannte Schluessel uebernehmen, neue Ausloeser behalten ihre Vorgabe
	for _, tr in ipairs(karTriggers) do
		if type(tIn.tFlash) == "table" and tIn.tFlash[tr.strKey] ~= nil then t.tFlash[tr.strKey] = tIn.tFlash[tr.strKey] == true end
		if type(tIn.tBanner) == "table" and tIn.tBanner[tr.strKey] ~= nil then t.tBanner[tr.strKey] = tIn.tBanner[tr.strKey] == true end
	end
	self.tSettings = t
end

-----------------------------------------------------------------------------------------------
-- Der Alarm
-----------------------------------------------------------------------------------------------

-- Wie ein Funktionszeiger-Aufruf in C, nur mit Sicherheitsnetz: pcall faengt einen Fehler ab,
-- falls der Client die Funktion doch nicht kennt oder sie etwas wirft.
function BezAlert:FlashTaskbar()
	if not self.bHasApi then return false end
	local ok = pcall(Apollo.AlertAppWindow)
	return ok
end

function BezAlert:Fire(strKey, strBanner, bForce)
	local tr = ktTriggerByKey[strKey]
	if tr == nil then return end
	if not bForce then
		if not self.tSettings.bEnabled then return end
		local nNow = os.clock()
		local nLast = self.tLastFired[strKey]
		if nLast and nNow - nLast < tr.nCooldown then return end
		self.tLastFired[strKey] = nNow
	end
	if bForce or self.tSettings.tFlash[strKey] then self:FlashTaskbar() end
	if bForce or self.tSettings.tBanner[strKey] then self:ShowBanner(tr, strBanner) end
end

-----------------------------------------------------------------------------------------------
-- Ereignisse
-----------------------------------------------------------------------------------------------

local function UnitId(unit)
	if unit == nil then return nil end
	local ok, nId = pcall(unit.GetId, unit)
	return ok and nId or nil
end

local function UnitName(unit)
	if unit == nil then return nil end
	local ok, str = pcall(unit.GetName, unit)
	return ok and str or nil
end

function BezAlert:IsPlayer(unit)
	local unitPlayer = GameLib.GetPlayerUnit()
	local nPlayer = UnitId(unitPlayer)
	return nPlayer ~= nil and UnitId(unit) == nPlayer
end

-- Spieler kommt in den Kampf (egal wer angefangen hat; im Vordergrund blinkt ohnehin nichts)
function BezAlert:OnUnitEnteredCombat(unit, bInCombat)
	if bInCombat and self:IsPlayer(unit) then
		self:Fire("attack", self:L("bnAttack"))
	end
end

-- Schaden am Spieler von jemand anderem (fuer den Fall, dass du schon im Kampf warst,
-- z. B. AFK neben einem Gegner, der dich weiter schlaegt)
function BezAlert:OnCombatLogDamage(tArgs)
	if type(tArgs) ~= "table" then return end
	if not self:IsPlayer(tArgs.unitTarget) then return end
	if tArgs.unitCaster == nil or self:IsPlayer(tArgs.unitCaster) or self:IsPlayer(tArgs.unitCasterOwner) then return end
	local strName = UnitName(tArgs.unitCasterOwner) or UnitName(tArgs.unitCaster)
	self:Fire("attack", strName and string.format(self:L("bnAttackBy"), strName) or self:L("bnAttack"))
end

function BezAlert:OnChatMessage(channel, tInfo)
	if channel == nil or type(tInfo) ~= "table" or tInfo.bSelf then return end
	local ok, eType = pcall(channel.GetType, channel)
	if not ok then return end
	if eType == ChatSystemLib.ChatChannel_Whisper or eType == ChatSystemLib.ChatChannel_AccountWhisper then
		self:Fire("whisper", string.format(self:L("bnWhisper"), tInfo.strSender or self:L("someone")))
	end
end

function BezAlert:OnGroupInvited(strInviter)
	local strName = type(strInviter) == "string" and strInviter ~= "" and strInviter or self:L("someone")
	self:Fire("group", string.format(self:L("bnGroup"), strName))
end

function BezAlert:OnMatchingGameReady(bInProgress)
	self:Fire("dungeon", self:L(bInProgress and "bnDungeonProgress" or "bnDungeon"))
end

function BezAlert:OnMatchingRoleCheckStarted()
	self:Fire("dungeon", self:L("bnRoleCheck"))
end

function BezAlert:OnGroupReadyCheck(nMemberIdx, strMessage)
	if type(strMessage) == "string" and strMessage ~= "" then
		self:Fire("ready", string.format(self:L("bnReadyMsg"), strMessage))
	else
		self:Fire("ready", self:L("bnReady"))
	end
end

-----------------------------------------------------------------------------------------------
-- Banner: grosser farbiger Streifen oben in der Mitte, pulsiert, verschwindet nach ein paar
-- Sekunden oder per Klick.
-----------------------------------------------------------------------------------------------

function BezAlert:ShowBanner(tr, strText)
	local wnd = self.wndBanner
	if wnd == nil then return end
	self.strBannerColor = tr.strColor
	wnd:FindChild("Text"):SetText(strText or self:L(tr.strKey))
	wnd:FindChild("Accent"):SetBGColor("ff" .. tr.strColor)
	wnd:FindChild("AccentRight"):SetBGColor("ff" .. tr.strColor)
	wnd:FindChild("Glow"):SetBGColor("60" .. tr.strColor)
	wnd:Show(true, false)
	self.nBannerLeft = knBannerSeconds
	self.nPulse = 0
	self.timerPulse:Start()
end

function BezAlert:HideBanner()
	if self.wndBanner then self.wndBanner:Show(false, false) end
	self.timerPulse:Stop()
	self.nBannerLeft = 0
end

-- Pulsieren: die Deckkraft des Leuchtens folgt einer Sinuskurve (wie sin() aus math.h).
function BezAlert:OnPulse()
	self.nBannerLeft = self.nBannerLeft - knPulseTick
	if self.nBannerLeft <= 0 then
		self:HideBanner()
		return
	end
	self.nPulse = self.nPulse + knPulseTick
	local nAlpha = math.floor(70 + 110 * (0.5 + 0.5 * math.sin(self.nPulse * 8)))
	self.wndBanner:FindChild("Glow"):SetBGColor(string.format("%02x%s", nAlpha, self.strBannerColor or "ffffff"))
end

function BezAlert:OnBannerClick()
	self:HideBanner()
end

-----------------------------------------------------------------------------------------------
-- Optionsfenster
-----------------------------------------------------------------------------------------------

function BezAlert:OnConfigure()
	self:OpenOptions()
end

function BezAlert:OpenOptions()
	if self.wndOptions == nil or not self.wndOptions:IsValid() then
		self.wndOptions = Apollo.LoadForm(self.xmlDoc, "BezAlertOptions", nil, self)
		if self.wndOptions == nil then return end
		local wnd = self.wndOptions
		wnd:FindChild("Title"):SetText(self:L("title"))
		wnd:FindChild("HeadFlash"):SetText(self:L("colFlash"))
		wnd:FindChild("HeadBanner"):SetText(self:L("colBanner"))
		wnd:FindChild("MasterCheck"):SetText(self:L("master"))
		wnd:FindChild("BtnTest"):SetText(self:L("test"))
		wnd:FindChild("Hint"):SetText(self.bHasApi and self:L("hint") or self:L("noApi"))
		wnd:FindChild("Footer"):SetText("BezAlert " .. kstrVersion .. " · /balert")
		local wndList = wnd:FindChild("TriggerList")
		for _, tr in ipairs(karTriggers) do
			local wndRow = Apollo.LoadForm(self.xmlDoc, "BezAlertRow", wndList, self)
			wndRow:FindChild("Swatch"):SetBGColor("ff" .. tr.strColor)
			wndRow:FindChild("Name"):SetText(self:L(tr.strKey))
			wndRow:FindChild("Name"):SetTextColor("ff" .. tr.strColor)
			wndRow:FindChild("Desc"):SetText(self:L("desc" .. tr.strKey:sub(1, 1):upper() .. tr.strKey:sub(2)))
			wndRow:FindChild("FlashCheck"):SetData(tr.strKey)
			wndRow:FindChild("BannerCheck"):SetData(tr.strKey)
		end
		wndList:ArrangeChildrenVert(0)
	end
	self:RefreshOptions()
	self.wndOptions:Show(true)
	self.wndOptions:ToFront()
end

function BezAlert:RefreshOptions()
	local wnd = self.wndOptions
	if wnd == nil or not wnd:IsValid() then return end
	wnd:FindChild("MasterCheck"):SetCheck(self.tSettings.bEnabled)
	for _, wndRow in ipairs(wnd:FindChild("TriggerList"):GetChildren()) do
		local wndFlash, wndBanner = wndRow:FindChild("FlashCheck"), wndRow:FindChild("BannerCheck")
		local strKey = wndFlash:GetData()
		wndFlash:SetCheck(self.tSettings.tFlash[strKey] == true)
		wndBanner:SetCheck(self.tSettings.tBanner[strKey] == true)
		wndRow:SetOpacity(self.tSettings.bEnabled and 1 or 0.45)
	end
end

function BezAlert:OnFlashCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.tFlash[wndHandler:GetData()] = wndHandler:IsChecked()
end

function BezAlert:OnBannerCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.tBanner[wndHandler:GetData()] = wndHandler:IsChecked()
end

function BezAlert:OnMasterCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnabled = wndHandler:IsChecked()
	self:RefreshOptions()
end

function BezAlert:OnTestButton()
	self:StartTest()
end

function BezAlert:OnOptionsClose()
	if self.wndOptions and self.wndOptions:IsValid() then self.wndOptions:Show(false) end
end

-----------------------------------------------------------------------------------------------
-- Test und Slash-Befehle
-----------------------------------------------------------------------------------------------

function BezAlert:StartTest()
	self:Print(string.format(self:L("testStarted"), knTestDelay))
	self.timerTest = ApolloTimer.Create(knTestDelay, false, "OnTestTimer", self)
end

function BezAlert:OnTestTimer()
	self:Fire("whisper", self:L("bnTest"), true)
end

function BezAlert:OnSlash(strCmd, strArgs)
	local strArg = string.lower((strArgs or ""):match("^%s*(%S*)") or "")
	if strArg == "" then
		self:OpenOptions()
	elseif strArg == "test" then
		self:StartTest()
	elseif strArg == "an" or strArg == "on" then
		self.tSettings.bEnabled = true
		self:RefreshOptions()
		self:Print(self:L("on"))
	elseif strArg == "aus" or strArg == "off" then
		self.tSettings.bEnabled = false
		self:RefreshOptions()
		self:Print(self:L("off"))
	else
		self:Print(string.format(self:L("help"), kstrVersion))
	end
end

local BezAlertInst = BezAlert:new()
BezAlertInst:Init()
