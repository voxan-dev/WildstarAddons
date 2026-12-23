-----------------------------------------------------------------------------------------------
-- NexAlert: macht das WildStar-Symbol in der Windows-Taskleiste auffaellig, wenn etwas passiert,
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
-- Befehle: /nalert (Optionen), /nalert test, /nalert an, /nalert aus, /nalert lang [auto|de|en|fr]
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
		title = "NexAlert",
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
		bnTest = "NEXALERT TEST: THE TASKBAR ICON SHOULD BLINK NOW",
		someone = "someone",
		master = "NexAlert active",
		test = "Test in 5 s",
		testStarted = "Test alarm in %d seconds. Click into another window now.",
		on = "NexAlert on.", off = "NexAlert off. Turn it on again with /nalert on.",
		noApi = "This client has no Apollo.AlertAppWindow, only the banner works.",
		hint = "The taskbar icon only blinks while the game is in the background.",
		help = "NexAlert %s: /nalert (options), /nalert test, /nalert on, /nalert off, /nalert lang [auto|de|en|fr]",
		bannerSub = "NexAlert · Click to close",
		langBtn = "Language: %s", langAuto = "Auto",
		langInfo = "Language: %s", langSet = "Language set to %s.",
		langUsage = "Usage: /nalert lang [auto|de|en|fr]",
	},
	de = {
		title = "NexAlert",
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
		bnTest = "NEXALERT-TEST: DAS TASKLEISTENSYMBOL SOLLTE JETZT BLINKEN",
		someone = "jemand",
		master = "NexAlert aktiv",
		test = "Test in 5 s",
		testStarted = "Testalarm in %d Sekunden. Jetzt in ein anderes Fenster klicken.",
		on = "NexAlert an.", off = "NexAlert aus. Wieder an mit /nalert an.",
		noApi = "Dieser Client hat kein Apollo.AlertAppWindow, nur das Banner funktioniert.",
		hint = "Das Symbol blinkt nur, solange das Spiel im Hintergrund ist.",
		help = "NexAlert %s: /nalert (Optionen), /nalert test, /nalert an, /nalert aus, /nalert lang [auto|de|en|fr]",
		bannerSub = "NexAlert · Klick schließt",
		langBtn = "Sprache: %s", langAuto = "Auto",
		langInfo = "Sprache: %s", langSet = "Sprache gesetzt: %s.",
		langUsage = "Verwendung: /nalert lang [auto|de|en|fr]",
	},
	fr = {
		title = "NexAlert",
		colFlash = "Barre des tâches", colBanner = "Bannière",
		attack = "Attaque", whisper = "Chuchotement", group = "Invitation de groupe", dungeon = "Recherche de groupe", ready = "Vérification de préparation",
		descAttack = "Vous entrez en combat ou subissez des dégâts d'un autre joueur ou monstre",
		descWhisper = "Quelqu'un vous chuchote un message (y compris les chuchotements de compte)",
		descGroup = "Quelqu'un vous invite dans un groupe",
		descDungeon = "Votre recherche de groupe aboutit, ou une vérification des rôles commence",
		descReady = "Votre groupe lance une vérification de préparation",
		bnAttack = "VOUS ÊTES ATTAQUÉ", bnAttackBy = "ATTAQUE : %s",
		bnWhisper = "CHUCHOTEMENT DE %s",
		bnGroup = "INVITATION DE GROUPE DE %s",
		bnDungeon = "RECHERCHE DE GROUPE : VOTRE GROUPE EST PRÊT", bnDungeonProgress = "RECHERCHE DE GROUPE : UNE PLACE DANS UN GROUPE EN COURS",
		bnRoleCheck = "RECHERCHE DE GROUPE : VÉRIFICATION DES RÔLES",
		bnReady = "VÉRIFICATION DE PRÉPARATION", bnReadyMsg = "VÉRIFICATION DE PRÉPARATION : %s",
		bnTest = "TEST NEXALERT : L'ICÔNE DE LA BARRE DES TÂCHES DEVRAIT CLIGNOTER MAINTENANT",
		someone = "quelqu'un",
		master = "NexAlert actif",
		test = "Test dans 5 s",
		testStarted = "Alarme de test dans %d secondes. Cliquez maintenant dans une autre fenêtre.",
		on = "NexAlert activé.", off = "NexAlert désactivé. Réactivez-le avec /nalert on.",
		noApi = "Ce client n'a pas d'Apollo.AlertAppWindow, seule la bannière fonctionne.",
		hint = "L'icône ne clignote que tant que le jeu est en arrière-plan.",
		help = "NexAlert %s : /nalert (options), /nalert test, /nalert on, /nalert off, /nalert lang [auto|de|en|fr]",
		bannerSub = "NexAlert · Cliquez pour fermer",
		langBtn = "Langue : %s", langAuto = "Auto",
		langInfo = "Langue : %s", langSet = "Langue réglée sur %s.",
		langUsage = "Utilisation : /nalert lang [auto|de|en|fr]",
	},
}

-- Anzeigenamen der Sprachen (immer in der eigenen Sprache)
local ktLangNames = { de = "Deutsch", en = "English", fr = "Français" }
local kaLangCycle = { "auto", "de", "en", "fr" }

local NexAlert = {}

function NexAlert:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = o:DefaultSettings()
	o.tLastFired = {}
	o.nBannerLeft = 0
	o.nPulse = 0
	o.strLangSetting = "auto"
	o.strLang = "en"
	return o
end

function NexAlert:DefaultSettings()
	local t = { bEnabled = true, tFlash = {}, tBanner = {} }
	for _, tr in ipairs(karTriggers) do
		t.tFlash[tr.strKey] = tr.bFlash
		t.tBanner[tr.strKey] = tr.bBanner
	end
	return t
end

function NexAlert:Init()
	-- true: Knopf unter Esc -> "Konfigurieren" ruft OnConfigure
	Apollo.RegisterAddon(self, true, "NexAlert", {})
end

-- nur fuer den Smoke-Test: Zugriff auf die Textetabellen
function NexAlert:GetStrings() return ktStrings end

function NexAlert:L(strKey)
	local t = ktStrings[self.strLang] or ktStrings.en
	return t[strKey] or ktStrings.en[strKey] or strKey
end

-- Sprache aus Einstellung ableiten: "auto" folgt dem Client, sonst de|en|fr.
function NexAlert:ApplyLanguageSetting()
	if ktStrings[self.strLangSetting] then
		self.strLang = self.strLangSetting
	else
		self.strLang = DetectLanguage()
	end
end

function NexAlert:LangLabel(strSetting)
	if strSetting == "auto" then
		return self:L("langAuto") .. " (" .. (ktLangNames[self.strLang] or self.strLang) .. ")"
	end
	return ktLangNames[strSetting] or strSetting
end

function NexAlert:Print(str)
	Print("NexAlert: " .. str)
end

-----------------------------------------------------------------------------------------------
-- Laden
-----------------------------------------------------------------------------------------------

function NexAlert:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexAlert.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexAlert:OnDocLoaded()
	if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end

	-- Die Ereignisse. Jedes ruft am Ende nur self:Fire(Art, Text) auf.
	Apollo.RegisterEventHandler("UnitEnteredCombat", "OnUnitEnteredCombat", self)
	Apollo.RegisterEventHandler("CombatLogDamage", "OnCombatLogDamage", self)
	Apollo.RegisterEventHandler("ChatMessage", "OnChatMessage", self)
	Apollo.RegisterEventHandler("Group_Invited", "OnGroupInvited", self)
	Apollo.RegisterEventHandler("MatchingGameReady", "OnMatchingGameReady", self)
	Apollo.RegisterEventHandler("MatchingRoleCheckStarted", "OnMatchingRoleCheckStarted", self)
	Apollo.RegisterEventHandler("Group_ReadyCheck", "OnGroupReadyCheck", self)

	Apollo.RegisterSlashCommand("nalert", "OnSlash", self)
	Apollo.RegisterSlashCommand("nexalert", "OnSlash", self)

	self.bHasApi = type(Apollo.AlertAppWindow) == "function"

	self.wndBanner = Apollo.LoadForm(self.xmlDoc, "NexAlertBanner", "FixedHudStratumHigh", self)
	if self.wndBanner then self.wndBanner:Show(false, true) end
	self.timerPulse = ApolloTimer.Create(knPulseTick, true, "OnPulse", self)
	self.timerPulse:Stop()
end

-----------------------------------------------------------------------------------------------
-- Speichern (Konto-Ebene: gleiche Einstellungen fuer alle Charaktere)
-----------------------------------------------------------------------------------------------

function NexAlert:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	return { nVersion = 1, tSettings = self.tSettings, strLang = self.strLangSetting }
end

function NexAlert:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Account then return end
	if type(tData) ~= "table" then return end
	-- Sprache zuerst: alte Speicherstaende haben sie nicht, dann bleibt es bei "auto"
	if type(tData.strLang) == "string" and (tData.strLang == "auto" or ktStrings[tData.strLang]) then
		self.strLangSetting = tData.strLang
		self:ApplyLanguageSetting()
	end
	if type(tData.tSettings) ~= "table" then return end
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
function NexAlert:FlashTaskbar()
	if not self.bHasApi then return false end
	local ok = pcall(Apollo.AlertAppWindow)
	return ok
end

function NexAlert:Fire(strKey, strBanner, bForce)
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

function NexAlert:IsPlayer(unit)
	local unitPlayer = GameLib.GetPlayerUnit()
	local nPlayer = UnitId(unitPlayer)
	return nPlayer ~= nil and UnitId(unit) == nPlayer
end

-- Spieler kommt in den Kampf (egal wer angefangen hat; im Vordergrund blinkt ohnehin nichts)
function NexAlert:OnUnitEnteredCombat(unit, bInCombat)
	if bInCombat and self:IsPlayer(unit) then
		self:Fire("attack", self:L("bnAttack"))
	end
end

-- Schaden am Spieler von jemand anderem (fuer den Fall, dass du schon im Kampf warst,
-- z. B. AFK neben einem Gegner, der dich weiter schlaegt)
function NexAlert:OnCombatLogDamage(tArgs)
	if type(tArgs) ~= "table" then return end
	if not self:IsPlayer(tArgs.unitTarget) then return end
	if tArgs.unitCaster == nil or self:IsPlayer(tArgs.unitCaster) or self:IsPlayer(tArgs.unitCasterOwner) then return end
	local strName = UnitName(tArgs.unitCasterOwner) or UnitName(tArgs.unitCaster)
	self:Fire("attack", strName and string.format(self:L("bnAttackBy"), strName) or self:L("bnAttack"))
end

function NexAlert:OnChatMessage(channel, tInfo)
	if channel == nil or type(tInfo) ~= "table" or tInfo.bSelf then return end
	local ok, eType = pcall(channel.GetType, channel)
	if not ok then return end
	if eType == ChatSystemLib.ChatChannel_Whisper or eType == ChatSystemLib.ChatChannel_AccountWhisper then
		self:Fire("whisper", string.format(self:L("bnWhisper"), tInfo.strSender or self:L("someone")))
	end
end

function NexAlert:OnGroupInvited(strInviter)
	local strName = type(strInviter) == "string" and strInviter ~= "" and strInviter or self:L("someone")
	self:Fire("group", string.format(self:L("bnGroup"), strName))
end

function NexAlert:OnMatchingGameReady(bInProgress)
	self:Fire("dungeon", self:L(bInProgress and "bnDungeonProgress" or "bnDungeon"))
end

function NexAlert:OnMatchingRoleCheckStarted()
	self:Fire("dungeon", self:L("bnRoleCheck"))
end

function NexAlert:OnGroupReadyCheck(nMemberIdx, strMessage)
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

function NexAlert:ShowBanner(tr, strText)
	local wnd = self.wndBanner
	if wnd == nil then return end
	self.strBannerColor = tr.strColor
	wnd:FindChild("Text"):SetText(strText or self:L(tr.strKey))
	wnd:FindChild("Accent"):SetBGColor("ff" .. tr.strColor)
	wnd:FindChild("AccentRight"):SetBGColor("ff" .. tr.strColor)
	wnd:FindChild("Glow"):SetBGColor("60" .. tr.strColor)
	local wndSub = wnd:FindChild("Sub")
	if wndSub then wndSub:SetText(self:L("bannerSub")) end
	wnd:Show(true, false)
	self.nBannerLeft = knBannerSeconds
	self.nPulse = 0
	self.timerPulse:Start()
end

function NexAlert:HideBanner()
	if self.wndBanner then self.wndBanner:Show(false, false) end
	self.timerPulse:Stop()
	self.nBannerLeft = 0
end

-- Pulsieren: die Deckkraft des Leuchtens folgt einer Sinuskurve (wie sin() aus math.h).
function NexAlert:OnPulse()
	self.nBannerLeft = self.nBannerLeft - knPulseTick
	if self.nBannerLeft <= 0 then
		self:HideBanner()
		return
	end
	self.nPulse = self.nPulse + knPulseTick
	local nAlpha = math.floor(70 + 110 * (0.5 + 0.5 * math.sin(self.nPulse * 8)))
	self.wndBanner:FindChild("Glow"):SetBGColor(string.format("%02x%s", nAlpha, self.strBannerColor or "ffffff"))
end

function NexAlert:OnBannerClick()
	self:HideBanner()
end

-----------------------------------------------------------------------------------------------
-- Optionsfenster
-----------------------------------------------------------------------------------------------

function NexAlert:OnConfigure()
	self:OpenOptions()
end

function NexAlert:OpenOptions()
	if self.wndOptions == nil or not self.wndOptions:IsValid() then
		self.wndOptions = Apollo.LoadForm(self.xmlDoc, "NexAlertOptions", nil, self)
		if self.wndOptions == nil then return end
		local wnd = self.wndOptions
		wnd:FindChild("Title"):SetText(self:L("title"))
		wnd:FindChild("HeadFlash"):SetText(self:L("colFlash"))
		wnd:FindChild("HeadBanner"):SetText(self:L("colBanner"))
		wnd:FindChild("MasterCheck"):SetText(self:L("master"))
		wnd:FindChild("BtnTest"):SetText(self:L("test"))
		wnd:FindChild("BtnLang"):SetText(string.format(self:L("langBtn"), self:LangLabel(self.strLangSetting)))
		wnd:FindChild("Hint"):SetText(self.bHasApi and self:L("hint") or self:L("noApi"))
		wnd:FindChild("Footer"):SetText("NexAlert " .. kstrVersion .. " · /nalert")
		local wndList = wnd:FindChild("TriggerList")
		for _, tr in ipairs(karTriggers) do
			local wndRow = Apollo.LoadForm(self.xmlDoc, "NexAlertRow", wndList, self)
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

function NexAlert:RefreshOptions()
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

function NexAlert:OnFlashCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.tFlash[wndHandler:GetData()] = wndHandler:IsChecked()
end

function NexAlert:OnBannerCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.tBanner[wndHandler:GetData()] = wndHandler:IsChecked()
end

function NexAlert:OnMasterCheck(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnabled = wndHandler:IsChecked()
	self:RefreshOptions()
end

function NexAlert:OnTestButton()
	self:StartTest()
end

-- Sprache setzen und sofort wirken lassen: Optionsfenster neu aufbauen, Banner-Text kommt
-- beim naechsten Anzeigen aus der neuen Sprache.
function NexAlert:SetLanguage(strSetting)
	self.strLangSetting = strSetting
	self:ApplyLanguageSetting()
	local bOpen = self.wndOptions ~= nil and self.wndOptions:IsValid() and self.wndOptions:IsShown()
	if self.wndOptions ~= nil and self.wndOptions:IsValid() then
		self.wndOptions:Destroy()
	end
	self.wndOptions = nil
	if bOpen then self:OpenOptions() end
end

-- Knopf im Optionsfenster: auto -> de -> en -> fr -> auto
function NexAlert:OnLangButton()
	local nIdx = 1
	for i, str in ipairs(kaLangCycle) do
		if str == self.strLangSetting then nIdx = i end
	end
	self:SetLanguage(kaLangCycle[nIdx % #kaLangCycle + 1])
end

function NexAlert:OnOptionsClose()
	if self.wndOptions and self.wndOptions:IsValid() then self.wndOptions:Show(false) end
end

-----------------------------------------------------------------------------------------------
-- Test und Slash-Befehle
-----------------------------------------------------------------------------------------------

function NexAlert:StartTest()
	self:Print(string.format(self:L("testStarted"), knTestDelay))
	self.timerTest = ApolloTimer.Create(knTestDelay, false, "OnTestTimer", self)
end

function NexAlert:OnTestTimer()
	self:Fire("whisper", self:L("bnTest"), true)
end

function NexAlert:OnSlash(strCmd, strArgs)
	local strArg, strArg2 = string.lower(strArgs or ""):match("^%s*(%S*)%s*(%S*)")
	strArg = strArg or ""
	if strArg == "lang" or strArg == "sprache" or strArg == "langue" then
		if strArg2 == "" then
			self:Print(string.format(self:L("langInfo"), self:LangLabel(self.strLangSetting)))
			self:Print(self:L("langUsage"))
		elseif strArg2 == "auto" or ktStrings[strArg2] then
			self:SetLanguage(strArg2)
			self:Print(string.format(self:L("langSet"), self:LangLabel(self.strLangSetting)))
		else
			self:Print(self:L("langUsage"))
		end
	elseif strArg == "" then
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

local NexAlertInst = NexAlert:new()
NexAlertInst:Init()
