-----------------------------------------------------------------------------------------------
-- NexSuite-Modul "GroupDots" (frueher das Einzel-Addon NexGroupDots 1.3.1)
--
-- Zeigt Gruppen- und Raidmitglieder auf der Minimap als Punkte in ihrer Klassenfarbe statt als
-- Smiley-Icons. Haengt sich an zwei Methoden des Carbine-Addons MiniMap (DrawGroupMember und
-- HandleUnitCreated): kurz vor dem Aufruf bekommt der GroupMember-Marker den Punkt und die
-- Klassenfarbe, direkt danach wird er zurueckgesetzt. Alles andere (Namen, Tooltips, Filter,
-- Randpfeile) bleibt Carbines Code.
--
-- Was sich beim Umzug geaendert hat:
--   * Haken werden in OnEnable gesetzt und in OnDisable wieder entfernt (vorher: fuer immer ab
--     OnLoad). Dazu merkt sich das Modul, was vorher auf der MiniMap-Instanz stand.
--   * Fenster und Timer ueber self:LoadForm / self:CreateTimer, der Kern raeumt sie weg.
--   * Sprite heisst jetzt "NexSuiteDots:Dot", Grafik Textures/GroupDot.tga (der Name
--     "NexGroupDots" bleibt frei, falls das alte Addon noch geladen ist).
--   * Speicherformat unveraendert (Konto: nVersion 3, bEnabled, strSize, tColors), darum
--     uebernimmt die Bruecken-Version von NexGroupDots die Einstellungen ohne Umbau.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "GroupLib"
require "Unit"

local kstrDotSprite = "NexSuiteDots:Dot"

-- Default class colors as RRGGBB. Red, yellow and green are avoided on purpose: the minimap
-- already uses them for hostile, neutral and friendly NPCs. In game: /nexdots color <class> <RRGGBB>
local ktDefaultColors = {
	[GameLib.CodeEnumClass.Warrior]      = "FF4FA3", -- pink
	[GameLib.CodeEnumClass.Engineer]     = "FF8A00", -- orange
	[GameLib.CodeEnumClass.Esper]        = "2F7BFF", -- blue
	[GameLib.CodeEnumClass.Medic]        = "2EE6D6", -- turquoise
	[GameLib.CodeEnumClass.Stalker]      = "A64DFF", -- purple
	[GameLib.CodeEnumClass.Spellslinger] = "FFFFFF", -- white
}

-- Names accepted by /nexdots color (English, German and French)
local ktClassNames = {
	warrior = GameLib.CodeEnumClass.Warrior,           krieger = GameLib.CodeEnumClass.Warrior,
	engineer = GameLib.CodeEnumClass.Engineer,         techniker = GameLib.CodeEnumClass.Engineer,
	esper = GameLib.CodeEnumClass.Esper,
	medic = GameLib.CodeEnumClass.Medic,               sanitaeter = GameLib.CodeEnumClass.Medic,
	stalker = GameLib.CodeEnumClass.Stalker,           meuchler = GameLib.CodeEnumClass.Stalker,
	spellslinger = GameLib.CodeEnumClass.Spellslinger, arkanschuetze = GameLib.CodeEnumClass.Spellslinger,
	guerrier = GameLib.CodeEnumClass.Warrior,          ingenieur = GameLib.CodeEnumClass.Engineer,
	toubib = GameLib.CodeEnumClass.Medic,              rodeur = GameLib.CodeEnumClass.Stalker,
	arcanero = GameLib.CodeEnumClass.Spellslinger,
}
local ktClassDisplay = {
	[GameLib.CodeEnumClass.Warrior] = "warrior", [GameLib.CodeEnumClass.Engineer] = "engineer",
	[GameLib.CodeEnumClass.Esper] = "esper", [GameLib.CodeEnumClass.Medic] = "medic",
	[GameLib.CodeEnumClass.Stalker] = "stalker", [GameLib.CodeEnumClass.Spellslinger] = "spellslinger",
}
local kstrFallbackColor = "FFFFFF"

local ktSizes = { normal = true, medium = true, small = true }

local ktClassOrder = {
	GameLib.CodeEnumClass.Warrior, GameLib.CodeEnumClass.Engineer, GameLib.CodeEnumClass.Esper,
	GameLib.CodeEnumClass.Medic, GameLib.CodeEnumClass.Stalker, GameLib.CodeEnumClass.Spellslinger,
}

local ktStrings = {
	en = {
		Enabled = "Show group members as dots", Size = "Size:", Small = "Small", Medium = "Medium", Normal = "Zoom",
		Classes = "Click a class, then pick its color:", Hex = "Hex", Reset = "Default color",
		Classnames = { "Warrior", "Engineer", "Esper", "Medic", "Stalker", "Spellslinger" },
		On = "on", Off = "off (default icons)", SizeIs = "size: %s",
		Hooked = "hooked %s", NoMinimap = "no usable minimap found", NoneFound = "none found", None = "none",
		StatusLine = "%s, size %s, minimap: %s, hooks: %s", StOn = "on", StOff = "off",
		Seen = "seen: %s", OtherName = "If your minimap addon has another name: /nexdots minimap <AddonName>",
		ColorUsage = "usage: /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s: %s (default)", ColorSet = "%s: %s", ColorOwn = " (own)", ColorBad = "color must be 6 hex digits, e.g. FF8A00",
		NoDraw = "This minimap has neither DrawGroupMember nor HandleUnitCreated; dots are not possible.",
		GaveUp = "No usable minimap addon found (see /nexdots status). Dots stay off.",
		Help = "/nexdots (window) | on | off | small | medium | normal | refresh | rehook | minimap <AddonName> | colors | color <class> <RRGGBB|reset> | status",
	},
	de = {
		Enabled = "Gruppenmitglieder als Punkte zeigen", Size = "Größe:", Small = "Klein", Medium = "Mittel", Normal = "Zoom",
		Classes = "Klasse anklicken, dann Farbe wählen:", Hex = "Hex", Reset = "Standardfarbe",
		Classnames = { "Krieger", "Techniker", "Esper", "Sanitäter", "Meuchler", "Arkanschütze" },
		On = "an", Off = "aus (normale Icons)", SizeIs = "Größe: %s",
		Hooked = "eingehängt in %s", NoMinimap = "keine nutzbare Minimap gefunden", NoneFound = "keine gefunden", None = "keine",
		StatusLine = "%s, Größe %s, Minimap: %s, Haken: %s", StOn = "an", StOff = "aus",
		Seen = "gesehen: %s", OtherName = "Heißt dein Minimap-Addon anders: /nexdots minimap <AddonName>",
		ColorUsage = "Verwendung: /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s: %s (Standard)", ColorSet = "%s: %s", ColorOwn = " (eigene)", ColorBad = "Die Farbe braucht 6 Hex-Ziffern, z. B. FF8A00",
		NoDraw = "Diese Minimap hat weder DrawGroupMember noch HandleUnitCreated; Punkte sind nicht möglich.",
		GaveUp = "Kein nutzbares Minimap-Addon gefunden (siehe /nexdots status). Die Punkte bleiben aus.",
		Help = "/nexdots (Fenster) | on | off | small | medium | normal | refresh | rehook | minimap <AddonName> | colors | color <Klasse> <RRGGBB|reset> | status",
	},
	fr = {
		Enabled = "Afficher les membres du groupe en points", Size = "Taille :", Small = "Petite", Medium = "Moyenne", Normal = "Zoom",
		Classes = "Cliquez sur une classe, puis choisissez sa couleur :", Hex = "Hex", Reset = "Couleur par défaut",
		Classnames = { "Guerrier", "Ingénieur", "Esper", "Toubib", "Rôdeur", "Arcanero" },
		On = "activé", Off = "désactivé (icônes normales)", SizeIs = "taille : %s",
		Hooked = "accroché à %s", NoMinimap = "aucune minicarte utilisable trouvée", NoneFound = "aucune trouvée", None = "aucun",
		StatusLine = "%s, taille %s, minicarte : %s, crochets : %s", StOn = "activé", StOff = "désactivé",
		Seen = "vu : %s", OtherName = "Si votre addon de minicarte porte un autre nom : /nexdots minimap <NomAddon>",
		ColorUsage = "utilisation : /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s : %s (par défaut)", ColorSet = "%s : %s", ColorOwn = " (perso)", ColorBad = "la couleur doit comporter 6 chiffres hexadécimaux, p. ex. FF8A00",
		NoDraw = "Cette minicarte n'a ni DrawGroupMember ni HandleUnitCreated ; les points sont impossibles.",
		GaveUp = "Aucun addon de minicarte utilisable trouvé (voir /nexdots status). Les points restent désactivés.",
		Help = "/nexdots (fenêtre) | on | off | small | medium | normal | refresh | rehook | minimap <NomAddon> | colors | color <classe> <RRGGBB|reset> | status",
	},
}

local M = NexSuite:NewModule("GroupDots", {
	tTitle = { de = "Gruppenpunkte", en = "Group dots", fr = "Points de groupe" },
	tDesc = {
		de = "Gruppen- und Raidmitglieder auf der Minimap als Punkte in Klassenfarbe. /nexdots",
		en = "Group and raid members as class-colored dots on the minimap. /nexdots",
		fr = "Membres du groupe et du raid en points aux couleurs de leur classe sur la minicarte. /nexdots",
	},
	bDefaultEnabled = true,
	strXml = "Modules/GroupDots.xml",
	arSlash = { "nexdots" },
	tMenu = { de = "Gruppenpunkte", en = "Group dots", fr = "Points de groupe" },
	strMenuIcon = kstrDotSprite,
	strLegacyAddon = "NexGroupDots",
})

local karHooks = { "DrawGroupMember", "HandleUnitCreated" }

-- Namen von Minimaps, die Carbines ersetzen koennen. Die erste geladene mit den erwarteten
-- Methoden gewinnt; ein Name, den es nicht gibt, wird einfach uebersprungen.
-- /nexdots minimap <AddonName> traegt einen eigenen Namen nach.
local kastrMiniMapNames = { "MiniMap", "ForgeUI_MiniMap", "ForgeUI_Minimap", "CandyUI_MiniMap", "SimpleMiniMap" }
local knMaxHookTries = 10
local knHookRetrySeconds = 3.0

function M:OnInitialize()
	Apollo.LoadSprites("Modules/GroupDotsSprites.xml", "NexSuiteDots")
	self.L = ktStrings[NexSuite.strLang] or ktStrings.en
	self.tSettings = { bEnabled = true, strSize = "small", tColors = {} }
	self.tHooked = {}
end

function M:OnEnable()
	-- Haken sofort, falls eine Minimap schon da ist, sonst eine Weile weiter versuchen: eine
	-- Ersatz-Minimap kann nach uns fertig laden.
	self.nHookTries = 0
	if not self:TryHook() then
		self.timerHook = self:CreateTimer(knHookRetrySeconds, true, "OnHookTimer")
	end
end

function M:OnHookTimer()
	self.nHookTries = self.nHookTries + 1
	if self:TryHook() or self.nHookTries >= knMaxHookTries then
		if self.timerHook then self.timerHook:Stop() end
		if not self.addonMiniMap then
			self:Print(self.L.GaveUp)
		end
	end
end

-- Sucht ein Minimap-Addon mit den gehakten Methoden. Wirft nie; true sobald gehakt.
function M:TryHook()
	if self.addonMiniMap ~= nil then
		return true
	end
	local astrNames = {}
	if self.strUserMiniMap then astrNames[1] = self.strUserMiniMap end
	for _, strName in ipairs(kastrMiniMapNames) do astrNames[#astrNames + 1] = strName end
	self.tMiniMapReport = {}
	for _, strName in ipairs(astrNames) do
		local ok, addon = pcall(Apollo.GetAddon, strName)
		if ok and type(addon) == "table" then
			local bDraw = type(addon.DrawGroupMember) == "function"
			local bUnit = type(addon.HandleUnitCreated) == "function"
			local bMarker = type(addon.tMinimapMarkerInfo) == "table" and type(addon.tMinimapMarkerInfo.GroupMember) == "table"
			self.tMiniMapReport[#self.tMiniMapReport + 1] = string.format("%s (DrawGroupMember %s, HandleUnitCreated %s, GroupMember marker %s)",
				strName, bDraw and "yes" or "no", bUnit and "yes" or "no", bMarker and "yes" or "no")
			if (bDraw or bUnit) and bMarker then
				self.addonMiniMap = addon
				self.strMiniMapName = strName
				self:InstallHooks()
				-- Die Minimap baut ihre Fenster spaeter; einmal neu zeichnen, wenn sie sicher steht.
				self:CreateTimer(5.0, false, "Refresh")
				self:Refresh()
				return true
			end
		end
	end
	return false
end

function M:OnDisable()
	if self.timerHook then self.timerHook:Stop() end
	self:RemoveHooks()
	self:Refresh()          -- jetzt wieder mit den normalen Icons
	self.addonMiniMap = nil -- naechstes OnEnable soll wieder haken, nicht nur die alte Zuordnung annehmen
	self.strMiniMapName = nil
	self.wndMain = nil      -- Fenster und Timer raeumt der Kern weg
	self.tClassRows = nil
	self.timerColor = nil
end

function M:OnMenu()
	self:ToggleWindow()
end

local function HexToColor(strHex)
	local r, g, b = string.match(strHex or "", "^(%x%x)(%x%x)(%x%x)$")
	if r == nil then
		return CColor.new(1, 1, 1, 1)
	end
	return CColor.new(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, 1)
end

function M:GetHex(eClassId)
	return self.tSettings.tColors[eClassId] or ktDefaultColors[eClassId] or kstrFallbackColor
end

-- Runs fn while the MiniMap's GroupMember marker shows a dot in the given class color.
function M:WithDot(eClassId, fn, ...)
	local mm = self.addonMiniMap
	local tMarker = type(mm) == "table" and type(mm.tMinimapMarkerInfo) == "table" and mm.tMinimapMarkerInfo.GroupMember
	if not self.tSettings.bEnabled or type(tMarker) ~= "table" or eClassId == nil then
		return fn(...)
	end

	local tOld = {
		strIcon = tMarker.strIcon,
		crObject = tMarker.crObject,
		crEdge = tMarker.crEdge,
		bFixedSizeSmall = tMarker.bFixedSizeSmall,
		bFixedSizeMedium = tMarker.bFixedSizeMedium,
		bFixedSizeLarge = tMarker.bFixedSizeLarge,
		bAboveOverlay = tMarker.bAboveOverlay,
	}
	-- Only one size flag may be set. The stock GroupMember marker carries bFixedSizeLarge, which
	-- some code paths check first; it has to go, or members in unit range stay large.
	local tSize = { bFixedSizeSmall = nil, bFixedSizeMedium = nil, bFixedSizeLarge = nil }
	if self.tSettings.strSize == "small" then
		tSize.bFixedSizeSmall = true
	elseif self.tSettings.strSize == "medium" then
		tSize.bFixedSizeMedium = true
	end
	-- GetDefaultUnitInfo is looked up on the instance; shadow it for the duration of the call
	local fnOldDefault = rawget(mm, "GetDefaultUnitInfo")
	local fnClassDefault = mm.GetDefaultUnitInfo
	if type(fnClassDefault) ~= "function" then
		fnClassDefault = function() return nil end -- Ersatz-Minimaps haben das evtl. nicht
	end

	local crClass = HexToColor(self:GetHex(eClassId))
	tMarker.strIcon = kstrDotSprite
	tMarker.crObject = crClass
	tMarker.crEdge = crClass -- the edge arrow when the member is off the map takes the color too
	tMarker.bAboveOverlay = true -- draw above quest areas and other overlays
	mm.GetDefaultUnitInfo = function(tSelf, ...)
		local tInfo = fnClassDefault(tSelf, ...)
		if type(tInfo) == "table" then
			tInfo.bAboveOverlay = true
			if self.tSettings.strSize ~= "normal" then
				tInfo.bFixedSizeSmall = tSize.bFixedSizeSmall
				tInfo.bFixedSizeMedium = tSize.bFixedSizeMedium
				tInfo.bFixedSizeLarge = nil
			end
		end
		return tInfo
	end
	if self.tSettings.strSize ~= "normal" then
		tMarker.bFixedSizeSmall = tSize.bFixedSizeSmall
		tMarker.bFixedSizeMedium = tSize.bFixedSizeMedium
		tMarker.bFixedSizeLarge = nil
	end

	local tResult = { pcall(fn, ...) }

	-- restore key by key: pairs() would skip the fields that were nil before
	tMarker.strIcon = tOld.strIcon
	tMarker.crObject = tOld.crObject
	tMarker.crEdge = tOld.crEdge
	tMarker.bFixedSizeSmall = tOld.bFixedSizeSmall
	tMarker.bFixedSizeMedium = tOld.bFixedSizeMedium
	tMarker.bFixedSizeLarge = tOld.bFixedSizeLarge
	tMarker.bAboveOverlay = tOld.bAboveOverlay
	mm.GetDefaultUnitInfo = fnOldDefault

	if not tResult[1] then
		error(tResult[2], 0)
	end
	return unpack(tResult, 2)
end

-- Haken setzen (tHooked merkt sich die eigene Huelle je Methode). Was vorher direkt auf der Instanz stand (rawget, meist nil = Methode der Klasse),
-- wird gemerkt, damit RemoveHooks genau diesen Zustand wiederherstellt.
function M:InstallHooks()
	local mm = self.addonMiniMap
	local addon = self
	self.tSavedMethods = {}
	for _, strName in ipairs(karHooks) do self.tSavedMethods[strName] = { rawget(mm, strName) } end

	-- Mitglieder ausserhalb der Einheiten-Reichweite (Position aus Group_UpdatePosition)
	local fnDrawGroupMember = mm.DrawGroupMember
	if type(fnDrawGroupMember) == "function" then
		mm.DrawGroupMember = function(tSelf, tMember, ...)
			if not addon.bEnabled then return fnDrawGroupMember(tSelf, tMember, ...) end
			local eClassId
			if tMember ~= nil and tMember.nIndex ~= nil then
				local tInfo = GroupLib.GetGroupMember(tMember.nIndex)
				eClassId = tInfo and tInfo.eClassId
			end
			return addon:WithDot(eClassId, fnDrawGroupMember, tSelf, tMember, ...)
		end
		self.tHooked.DrawGroupMember = mm.DrawGroupMember
	end

	-- Mitglieder in Reichweite (echte Einheiten auf der Minimap)
	local fnHandleUnitCreated = mm.HandleUnitCreated
	if type(fnHandleUnitCreated) == "function" then
		mm.HandleUnitCreated = function(tSelf, unitNew, ...)
			if not addon.bEnabled then return fnHandleUnitCreated(tSelf, unitNew, ...) end
			local eClassId
			if unitNew ~= nil and unitNew:IsValid() and unitNew:IsInYourGroup() then
				eClassId = unitNew:GetClassId()
			end
			return addon:WithDot(eClassId, fnHandleUnitCreated, tSelf, unitNew, ...)
		end
		self.tHooked.HandleUnitCreated = mm.HandleUnitCreated
	end

	if not self.tHooked.DrawGroupMember and not self.tHooked.HandleUnitCreated then
		self:Print(self.L.NoDraw)
	end
end

function M:RemoveHooks()
	local mm = self.addonMiniMap
	if mm == nil or self.tSavedMethods == nil then return end
	for strName, tOld in pairs(self.tSavedMethods) do
		-- nur zuruecksetzen, wenn noch unser Haken obenauf liegt; hat sich ein anderes Addon
		-- danach eingehaengt, bleibt die Kette stehen und unser Haken reicht nur noch durch
		-- (bEnabled ist dann false)
		if self.tHooked[strName] and rawget(mm, strName) == self.tHooked[strName] then mm[strName] = tOld[1] end
	end
	self.tHooked = {}
	self.tSavedMethods = nil
end

function M:ToggleWindow()
	if self.wndMain == nil then
		if self.xmlDoc == nil then return end
		self:CreateWindow()
	end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:UpdateWindow()
		self.wndMain:Invoke()
	end
end

-- Alle Gruppenmitglieder neu zeichnen, z. B. nach einer Einstellung.
function M:Refresh()
	local mm = self.addonMiniMap
	if mm == nil or not GroupLib.InGroup() then
		return
	end
	for idx = 2, GroupLib.GetMemberCount() do
		local unitMember = GroupLib.GetUnitForGroupMember(idx)
		if unitMember ~= nil and unitMember:IsValid() then
			if mm.HandleUnitCreated then
				pcall(mm.HandleUnitCreated, mm, unitMember)
			end
		elseif mm.tGroupMembers and mm.tGroupMembers[idx] and mm.DrawGroupMember then
			pcall(mm.DrawGroupMember, mm, mm.tGroupMembers[idx])
		end
	end
end

-- feste Texte des Fensters und der Klassenzeilen (auch beim Sprachwechsel)
function M:LabelWindow()
	local L = self.L
	local w = self.wndMain
	w:FindChild("EnabledCheck"):SetText(L.Enabled)
	w:FindChild("SizeLabel"):SetText(L.Size)
	w:FindChild("SizeSmall"):SetText(L.Small)
	w:FindChild("SizeMedium"):SetText(L.Medium)
	w:FindChild("SizeNormal"):SetText(L.Normal)
	w:FindChild("ClassLabel"):SetText(L.Classes)
	w:FindChild("HexLabel"):SetText(L.Hex)
	w:FindChild("ResetBtn"):SetText(L.Reset)
	w:FindChild("Title"):SetText(self:Text(self.tTitle))
	for i, eClassId in ipairs(ktClassOrder) do
		local wndRow = self.tClassRows and self.tClassRows[eClassId]
		if wndRow then wndRow:SetText(L.Classnames[i]) end
	end
end

-- Der Kern meldet einen Sprachwechsel der Suite.
function M:OnLanguage(strLang)
	self.L = ktStrings[strLang] or ktStrings.en
	if self.wndMain then self:LabelWindow() end
end

function M:GetStrings() return ktStrings end

function M:CreateWindow()
	local L = self.L
	local w = self:LoadForm("GroupDotsForm")
	self.wndMain = w
	w:FindChild("SizeSmall"):SetData("small")
	w:FindChild("SizeMedium"):SetData("medium")
	w:FindChild("SizeNormal"):SetData("normal")

	local wndList = w:FindChild("ClassList")
	self.tClassRows = {}
	for i, eClassId in ipairs(ktClassOrder) do
		local wndRow = self:LoadForm("GroupDotsClassRow", wndList)
		wndRow:SetAnchorOffsets(0, (i - 1) * 32, 0, i * 32)
		wndRow:SetText(L.Classnames[i])
		wndRow:SetData(eClassId)
		self.tClassRows[eClassId] = wndRow
	end
	self.eSelectedClass = self.eSelectedClass or ktClassOrder[1]
	self:LabelWindow()
end

function M:UpdateWindow()
	local w = self.wndMain
	if w == nil then
		return
	end
	w:FindChild("EnabledCheck"):SetCheck(self.tSettings.bEnabled)
	w:FindChild("SizeSmall"):SetCheck(self.tSettings.strSize == "small")
	w:FindChild("SizeMedium"):SetCheck(self.tSettings.strSize == "medium")
	w:FindChild("SizeNormal"):SetCheck(self.tSettings.strSize == "normal")
	for eClassId, wndRow in pairs(self.tClassRows) do
		local cr = HexToColor(self:GetHex(eClassId))
		wndRow:FindChild("Swatch"):SetBGColor({ cr.r, cr.g, cr.b, 1 })
		wndRow:SetCheck(eClassId == self.eSelectedClass)
	end
	local strHex = self:GetHex(self.eSelectedClass)
	w:FindChild("HexEdit"):SetText(strHex)
	w:FindChild("ColorPicker"):SetColor(HexToColor(strHex))
end

-- Sets a class color from the window and redraws the minimap shortly after (the picker fires
-- ColorChanged continuously while dragging).
function M:SetClassColor(eClassId, strHex)
	if strHex == nil or strHex == ktDefaultColors[eClassId] then
		self.tSettings.tColors[eClassId] = nil
	else
		self.tSettings.tColors[eClassId] = strHex
	end
	local wndRow = self.tClassRows and self.tClassRows[eClassId]
	if wndRow then
		local cr = HexToColor(self:GetHex(eClassId))
		wndRow:FindChild("Swatch"):SetBGColor({ cr.r, cr.g, cr.b, 1 })
	end
	if self.timerColor == nil then
		self.timerColor = self:CreateTimer(0.3, false, "OnColorTimer")
	else
		self.timerColor:Start()
	end
end

function M:OnColorTimer()
	self:Refresh()
end

function M:OnClose()
	if self.wndMain then
		self.wndMain:Close()
	end
end

function M:OnWindowClosed()
end

function M:OnEnabledToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnabled = wndControl:IsChecked()
	self:Refresh()
end

function M:OnSizeToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local strSize = wndControl:GetData()
	if ktSizes[strSize] then
		self.tSettings.strSize = strSize
	end
	self:UpdateWindow() -- also re-checks the button if it was unchecked
	self:Refresh()
end

function M:OnClassSelected(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.eSelectedClass = wndControl:GetData()
	self:UpdateWindow()
end

function M:OnColorChanged(wndHandler, wndControl, crNewColor)
	if crNewColor == nil or self.eSelectedClass == nil then return end
	local strHex = string.format("%02X%02X%02X",
		math.floor(crNewColor.r * 255 + 0.5), math.floor(crNewColor.g * 255 + 0.5), math.floor(crNewColor.b * 255 + 0.5))
	self.wndMain:FindChild("HexEdit"):SetText(strHex)
	self:SetClassColor(self.eSelectedClass, strHex)
end

function M:OnHexEntered(wndHandler, wndControl)
	local strHex = string.upper(string.match(wndControl:GetText() or "", "^%s*#?(%x%x%x%x%x%x)%s*$") or "")
	if strHex == "" then
		wndControl:SetText(self:GetHex(self.eSelectedClass))
		return
	end
	self:SetClassColor(self.eSelectedClass, strHex)
	self:UpdateWindow()
end

function M:OnResetColor()
	self:SetClassColor(self.eSelectedClass, nil)
	self:UpdateWindow()
end

function M:OnSlash(strCmd, strArg)
	local strOpt = string.lower(strArg or "")
	if strOpt == "on" then
		self.tSettings.bEnabled = true
		self:Refresh()
		self:UpdateWindow()
		self:Print(self.L.On)
	elseif strOpt == "off" then
		self.tSettings.bEnabled = false
		self:Refresh()
		self:UpdateWindow()
		self:Print(self.L.Off)
	elseif ktSizes[strOpt] then
		self.tSettings.strSize = strOpt
		self:Refresh()
		self:UpdateWindow()
		self:Print(string.format(self.L.SizeIs, strOpt))
	elseif strOpt == "refresh" then
		self:Refresh()
	elseif strOpt == "rehook" or string.match(strOpt, "^minimap%s") then
		local strName = string.match(strArg or "", "^%s*[Mm][Ii][Nn][Ii][Mm][Aa][Pp]%s+(%S+)")
		if strName then self.strUserMiniMap = strName end
		self.nHookTries = 0
		if self:TryHook() then
			self:Print(string.format(self.L.Hooked, tostring(self.strMiniMapName)))
		else
			self:Print(self.L.NoMinimap)
		end
	elseif strOpt == "" then
		self:ToggleWindow()
	elseif strOpt == "colors" then
		for eClassId, strName in pairs(ktClassDisplay) do
			self:Print(string.format("%s: %s%s", strName, self:GetHex(eClassId),
				self.tSettings.tColors[eClassId] and self.L.ColorOwn or ""))
		end
	elseif string.match(strOpt, "^color%s") then
		local strClass, strValue = string.match(strOpt, "^color%s+(%S+)%s+#?(%S+)$")
		local eClassId = strClass and ktClassNames[strClass]
		if eClassId == nil then
			self:Print(self.L.ColorUsage)
		elseif strValue == "reset" then
			self.tSettings.tColors[eClassId] = nil
			self:Refresh()
			self:UpdateWindow()
			self:Print(string.format(self.L.ColorDefault, ktClassDisplay[eClassId], self:GetHex(eClassId)))
		elseif string.match(strValue, "^%x%x%x%x%x%x$") then
			self.tSettings.tColors[eClassId] = string.upper(strValue)
			self:Refresh()
			self:UpdateWindow()
			self:Print(string.format(self.L.ColorSet, ktClassDisplay[eClassId], string.upper(strValue)))
		else
			self:Print(self.L.ColorBad)
		end
	else -- "status" or anything unknown
		local tHooks = {}
		for k in pairs(self.tHooked) do tHooks[#tHooks + 1] = k end
		self:Print(string.format(self.L.StatusLine,
			self.tSettings.bEnabled and self.L.StOn or self.L.StOff, self.tSettings.strSize,
			self.strMiniMapName or self.L.NoneFound,
			#tHooks > 0 and table.concat(tHooks, ", ") or self.L.None))
		if self.addonMiniMap == nil then
			for _, strLine in ipairs(self.tMiniMapReport or {}) do self:Print(string.format(self.L.Seen, strLine)) end
			self:Print(self.L.OtherName)
		end
		self:Print(self.L.Help)
	end
end

function M:OnSave(eType)
	if eType ~= GameLib.CodeEnumAddonSaveLevel.Account then
		return nil
	end
	return { nVersion = 3, bEnabled = self.tSettings.bEnabled, strSize = self.tSettings.strSize, tColors = self.tSettings.tColors }
end

function M:OnRestore(eType, tData)
	if eType ~= GameLib.CodeEnumAddonSaveLevel.Account or type(tData) ~= "table" then
		return
	end
	if tData.bEnabled ~= nil then
		self.tSettings.bEnabled = tData.bEnabled and true or false
	end
	-- sizes saved by 1.0.0 are ignored: its default "normal" was far too big
	if (tData.nVersion or 1) >= 2 and ktSizes[tData.strSize] then
		self.tSettings.strSize = tData.strSize
	end
	if type(tData.tColors) == "table" then
		for eClassId, strHex in pairs(tData.tColors) do
			if ktClassDisplay[eClassId] and type(strHex) == "string" and string.match(strHex, "^%x%x%x%x%x%x$") then
				self.tSettings.tColors[eClassId] = strHex
			end
		end
	end
end

