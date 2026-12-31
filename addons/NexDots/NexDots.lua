-----------------------------------------------------------------------------------------------
-- NexDots (formerly NexGroupDots, then the NexSuite module "GroupDots")
--
-- Shows other players on the minimap as dots in their class color instead of icons:
--   * group and raid members (this includes your team in battlegrounds and arenas)
--   * friends and account friends who are not in your group
--   * enemy players as diamonds, so they never look like a team mate
--
-- It does not replace the minimap. It wraps two methods of the minimap addon (DrawGroupMember
-- and HandleUnitCreated): while they run, the marker entries GroupMember, Friend and Hostile
-- are swapped for copies with our sprite and the class color; right after they are put back.
-- GuardMiniMap has two more player markers (FlaggedPC, UnflaggedPC), they are handled the same way.
-- Only existing markers are recolored. The addon never adds a player the minimap would not show.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "GroupLib"
require "Unit"
require "ChatSystemLib"

local NexDots = {}

local kstrDotSprite = "NexDots:Dot"
local kstrEnemySprite = "NexDots:Diamond"
local kstrNoSprite = "" -- draws no symbol, but keeps the arrow at the edge of the map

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
		Friends = "Friends as dots too (outside the group)", Enemies = "Enemy players as diamonds (PvP)", Language = "Language: %s",
		LangUsage = "usage: /nexdots lang <auto|de|en|fr>", OldFound = "the old version is still installed (%s). Please delete the folder NexGroupDots and update NexSuite, otherwise both draw on the minimap.",
		Imported = "settings taken over from the old version.",
		Friend = "friends: %s, enemies: %s", NoTarget = "no player targeted.", Target = "%s: type %s, group %s, friend %s, account friend %s, hostile %s, markers: %s",
		Enabled = "Show class-colored dots", Size = "Size:", Small = "Small", Medium = "Medium", Normal = "Zoom",
		Classes = "Click a class, then pick its color:", Hex = "Hex", Reset = "Default color",
		Classnames = { "Warrior", "Engineer", "Esper", "Medic", "Stalker", "Spellslinger" },
		On = "on", Off = "off (default icons)", SizeIs = "size: %s",
		Hooked = "hooked %s", NoMinimap = "no usable minimap found", NoneFound = "none found", None = "none",
		StatusLine = "%s, size %s, minimap: %s, hooks: %s", StOn = "on", StOff = "off",
		Seen = "seen: %s", OtherName = "If your minimap addon has another name: /nexdots minimap <AddonName>",
		ColorUsage = "usage: /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s: %s (default)", ColorSet = "%s: %s", ColorOwn = " (own)", ColorBad = "color must be 6 hex digits, e.g. FF8A00",
		GaveUp = "No usable minimap addon found (see /nexdots status). Dots stay off.",
		Help = "/nexdots (window) | on | off | friends | enemies | lang <auto|de|en|fr> | target | small | medium | normal | refresh | rehook | minimap <AddonName> | colors | color <class> <RRGGBB|reset> | status",
	},
	de = {
		Friends = "Freunde auch als Punkte (außerhalb der Gruppe)", Enemies = "Gegnerische Spieler als Rauten (PvP)", Language = "Sprache: %s",
		LangUsage = "Verwendung: /nexdots lang <auto|de|en|fr>", OldFound = "Die alte Version ist noch installiert (%s). Bitte den Ordner NexGroupDots löschen und NexSuite aktualisieren, sonst zeichnen beide auf der Minimap.",
		Imported = "Einstellungen der alten Version übernommen.",
		Friend = "Freunde: %s, Gegner: %s", NoTarget = "Kein Spieler im Ziel.", Target = "%s: Typ %s, Gruppe %s, Freund %s, Account-Freund %s, feindlich %s, Marker: %s",
		Enabled = "Punkte in Klassenfarbe zeigen", Size = "Größe:", Small = "Klein", Medium = "Mittel", Normal = "Zoom",
		Classes = "Klasse anklicken, dann Farbe wählen:", Hex = "Hex", Reset = "Standardfarbe",
		Classnames = { "Krieger", "Techniker", "Esper", "Sanitäter", "Meuchler", "Arkanschütze" },
		On = "an", Off = "aus (normale Icons)", SizeIs = "Größe: %s",
		Hooked = "eingehängt in %s", NoMinimap = "keine nutzbare Minimap gefunden", NoneFound = "keine gefunden", None = "keine",
		StatusLine = "%s, Größe %s, Minimap: %s, Haken: %s", StOn = "an", StOff = "aus",
		Seen = "gesehen: %s", OtherName = "Heißt dein Minimap-Addon anders: /nexdots minimap <AddonName>",
		ColorUsage = "Verwendung: /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s: %s (Standard)", ColorSet = "%s: %s", ColorOwn = " (eigene)", ColorBad = "Die Farbe braucht 6 Hex-Ziffern, z. B. FF8A00",
		GaveUp = "Kein nutzbares Minimap-Addon gefunden (siehe /nexdots status). Die Punkte bleiben aus.",
		Help = "/nexdots (Fenster) | on | off | friends | enemies | lang <auto|de|en|fr> | target | small | medium | normal | refresh | rehook | minimap <AddonName> | colors | color <Klasse> <RRGGBB|reset> | status",
	},
	fr = {
		Friends = "Amis aussi en points (hors du groupe)", Enemies = "Joueurs ennemis en losanges (JcJ)", Language = "Langue : %s",
		LangUsage = "utilisation : /nexdots lang <auto|de|en|fr>", OldFound = "l'ancienne version est encore installée (%s). Supprimez le dossier NexGroupDots et mettez NexSuite à jour, sinon les deux dessinent sur la minicarte.",
		Imported = "réglages de l'ancienne version repris.",
		Friend = "amis : %s, ennemis : %s", NoTarget = "aucun joueur ciblé.", Target = "%s : type %s, groupe %s, ami %s, ami de compte %s, hostile %s, marqueurs : %s",
		Enabled = "Afficher les points de classe", Size = "Taille :", Small = "Petite", Medium = "Moyenne", Normal = "Zoom",
		Classes = "Cliquez sur une classe, puis choisissez sa couleur :", Hex = "Hex", Reset = "Couleur par défaut",
		Classnames = { "Guerrier", "Ingénieur", "Esper", "Toubib", "Rôdeur", "Arcanero" },
		On = "activé", Off = "désactivé (icônes normales)", SizeIs = "taille : %s",
		Hooked = "accroché à %s", NoMinimap = "aucune minicarte utilisable trouvée", NoneFound = "aucune trouvée", None = "aucun",
		StatusLine = "%s, taille %s, minicarte : %s, crochets : %s", StOn = "activé", StOff = "désactivé",
		Seen = "vu : %s", OtherName = "Si votre addon de minicarte porte un autre nom : /nexdots minimap <NomAddon>",
		ColorUsage = "utilisation : /nexdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>",
		ColorDefault = "%s : %s (par défaut)", ColorSet = "%s : %s", ColorOwn = " (perso)", ColorBad = "la couleur doit comporter 6 chiffres hexadécimaux, p. ex. FF8A00",
		GaveUp = "Aucun addon de minicarte utilisable trouvé (voir /nexdots status). Les points restent désactivés.",
		Help = "/nexdots (fenêtre) | on | off | friends | enemies | lang <auto|de|en|fr> | target | small | medium | normal | refresh | rehook | minimap <NomAddon> | colors | color <classe> <RRGGBB|reset> | status",
	},
}

-- Language: "auto" = the client's language
local karLangOrder = { "auto", "de", "en", "fr" }
local ktLangName = { auto = "Auto", de = "Deutsch", en = "English", fr = "Français" }

local function DetectLanguage()
	-- GetConsoleVariable may return no value at all, so never pass the call on directly
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 then return "en" elseif nId == 3 then return "fr" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	if ok2 and strCancel == "Annuler" then return "fr" end
	return "en"
end

-- Minimaps that can stand in for Carbine's. The first loaded one with the expected methods wins;
-- a name that does not exist is skipped. /nexdots minimap <AddonName> adds your own.
local kastrMiniMapNames = { "MiniMap", "ForgeUI_MiniMap", "ForgeUI_Minimap", "CandyUI_Minimap", "CandyUI_MiniMap", "SimpleMiniMap", "GuardMiniMap" }
local knMaxHookTries = 10
local knHookRetrySeconds = 3.0

function NexDots:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = { bEnabled = true, bFriends = true, bEnemies = true, strSize = "small", strLang = "auto", tColors = {} }
	o.tHooked = {}
	o.L = ktStrings.en
	return o
end

-- MiniMap is a soft dependency: it only makes sure we load after it. If another addon replaces
-- the minimap, that package does not exist; OnDependencyError then answers "load anyway".
function NexDots:Init()
	Apollo.RegisterAddon(self, false, "", { "MiniMap" })
end

function NexDots:OnDependencyError(strDep, strError)
	return strDep == "MiniMap"
end

function NexDots:OnLoad()
	Apollo.LoadSprites("NexDotsSprites.xml", "NexDots")
	self:ApplyLanguage()
	self.xmlDoc = XmlDoc.CreateFromFile("NexDots.xml")
	Apollo.RegisterSlashCommand("nexdots", "OnSlash", self)
	Apollo.RegisterEventHandler("NexDots_Toggle", "ToggleWindow", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	self:OnInterfaceMenuListHasLoaded() -- in case the menu was already there

	-- Hook now if a minimap is already there, otherwise keep trying for a while.
	self.nHookTries = 0
	if not self:TryHook() then
		self.timerHook = ApolloTimer.Create(knHookRetrySeconds, true, "OnHookTimer", self)
	end
	-- by then all addons have restored their settings
	self.timerOld = ApolloTimer.Create(8.0, false, "CheckOldVersion", self)
end

function NexDots:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexDots", { "NexDots_Toggle", "", kstrDotSprite })
end

function NexDots:Print(strText)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "NexDots: " .. strText, "")
end

function NexDots:GetStrings() return ktStrings end

function NexDots:ApplyLanguage()
	local strLang = self.tSettings.strLang
	if not ktStrings[strLang] then strLang = DetectLanguage() end
	self.L = ktStrings[strLang] or ktStrings.en
	if self.wndMain then self:LabelWindow() end
end

-- Settings of the old version: the client stores them under the old addon's name, so we can only
-- take them over while NexSuite (or the old NexGroupDots folder) is still loaded. Own saved
-- settings always win.
function NexDots:CheckOldVersion()
	local eAccount = GameLib.CodeEnumAddonSaveLevel.Account
	local okSuite, suite = pcall(Apollo.GetAddon, "NexSuite")
	local okOld, old = pcall(Apollo.GetAddon, "NexGroupDots")
	suite = okSuite and type(suite) == "table" and suite or nil
	old = okOld and type(old) == "table" and old or nil

	local modOld = suite and type(suite.tModules) == "table" and suite.tModules.GroupDots or nil
	if not self.bRestored then
		local tSaved = suite and type(suite.tSaved) == "table" and suite.tSaved[eAccount] or nil
		local tData = modOld and modOld.tSettings or tSaved and tSaved.GroupDots
			or old and (old.tSettings or type(old.tKeep) == "table" and old.tKeep[eAccount]) or nil
		if type(tData) == "table" then
			-- live settings of an old version carry no nVersion; their format is version 3
			self:OnRestore(eAccount, { nVersion = tData.nVersion or 3, bEnabled = tData.bEnabled, strSize = tData.strSize, tColors = tData.tColors })
			self:Print(self.L.Imported)
			self:Refresh()
			self:UpdateWindow()
		end
	end
	if old or modOld then
		self:Print(string.format(self.L.OldFound, old and "NexGroupDots" or "NexSuite"))
	end
end

function NexDots:OnHookTimer()
	self.nHookTries = self.nHookTries + 1
	if self:TryHook() or self.nHookTries >= knMaxHookTries then
		if self.timerHook then self.timerHook:Stop() end
		if not self.addonMiniMap then
			self:Print(self.L.GaveUp)
		end
	end
end

-- Looks for a minimap addon with the methods we wrap. Never raises; returns true once hooked.
function NexDots:TryHook()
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
				-- The minimap builds its windows later; redraw once it is surely up.
				self.timerRefresh = ApolloTimer.Create(5.0, false, "Refresh", self)
				return true
			end
		end
	end
	return false
end

-----------------------------------------------------------------------------------------------
-- Drawing
-----------------------------------------------------------------------------------------------

local function HexToColor(strHex)
	local r, g, b = string.match(strHex or "", "^(%x%x)(%x%x)(%x%x)$")
	if r == nil then
		return CColor.new(1, 1, 1, 1)
	end
	return CColor.new(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, 1)
end

function NexDots:GetHex(eClassId)
	return self.tSettings.tColors[eClassId] or ktDefaultColors[eClassId] or kstrFallbackColor
end

-- Which markers of this unit become a class symbol? Returns { [marker name] = sprite }, class;
-- false instead of a sprite leaves that marker out, so every player gets exactly one symbol.
-- nil when the unit keeps its normal icons.
function NexDots:GetSprites(unit)
	if unit == nil or not unit:IsValid() then return nil end
	local tHas = {}
	for _, strMarker in pairs(unit:GetMiniMapMarkers() or {}) do tHas[strMarker] = true end
	if unit:IsInYourGroup() then
		-- A friend inside the group carries both markers; one symbol per player is enough.
		return {
			GroupMember = kstrDotSprite, Friend = not tHas.GroupMember and kstrDotSprite,
			FlaggedPC = kstrDotSprite, UnflaggedPC = kstrDotSprite,
		}, unit:GetClassId()
	end
	if unit:GetType() ~= "Player" then return nil end

	local tSprites = {}
	local bHostile = false
	if self.tSettings.bEnemies then
		local unitPlayer = GameLib.GetPlayerUnit()
		bHostile = unitPlayer ~= nil and unit:GetDispositionTo(unitPlayer) == Unit.CodeEnumDisposition.Hostile
		if bHostile then tSprites.Hostile = kstrEnemySprite end
	end
	if self.tSettings.bFriends and (unit:IsFriend() or unit:IsAccountFriend()) then
		tSprites.Friend = bHostile and kstrEnemySprite or kstrDotSprite
		if tSprites.Hostile and tHas.Hostile then tSprites.Friend = false end
	end
	-- GuardMiniMap, option "enemy players": draws one of these two instead of all other markers.
	-- Neutral players (not attackable) keep its yellow icon unless they are friends.
	tSprites.FlaggedPC = tSprites.Hostile or tSprites.Friend or nil
	tSprites.UnflaggedPC = tSprites.FlaggedPC
	if next(tSprites) == nil then return nil end
	return tSprites, unit:GetClassId()
end

-- Runs fn while the given markers show our sprite in the class color.
function NexDots:WithSprites(tSprites, eClassId, fn, ...)
	local mm = self.addonMiniMap
	local tMarkers = mm.tMinimapMarkerInfo
	if not self.tSettings.bEnabled or tSprites == nil or eClassId == nil or type(tMarkers) ~= "table" then
		return fn(...)
	end

	local crClass = HexToColor(self:GetHex(eClassId))
	local strSize = self.tSettings.strSize
	-- Only one size flag may be set. The stock GroupMember marker carries bFixedSizeLarge, which
	-- some code paths check first; it has to go, or members in unit range stay large.
	local function SetSize(t)
		t.bFixedSizeSmall = strSize == "small" or nil
		t.bFixedSizeMedium = strSize == "medium" or nil
		if strSize ~= "normal" then t.bFixedSizeLarge = nil end
	end

	local tOld = {}
	for strMarker, strSprite in pairs(tSprites) do
		local tMarker = tMarkers[strMarker]
		if type(tMarker) == "table" and not strSprite then
			tOld[strMarker] = tMarker
			tMarkers[strMarker] = nil    -- the minimap skips markers it does not know
		elseif type(tMarker) == "table" then
			local tCopy = {}
			for k, v in pairs(tMarker) do tCopy[k] = v end
			tCopy.strIcon = strSprite
			tCopy.crObject = strSprite == kstrNoSprite and CColor.new(1, 1, 1, 0) or crClass
			tCopy.crEdge = crClass       -- the arrow at the edge of the map takes the color too
			tCopy.bAboveOverlay = true   -- draw above quest areas and other overlays
			SetSize(tCopy)
			tOld[strMarker] = tMarker
			tMarkers[strMarker] = tCopy
		end
	end

	-- GetDefaultUnitInfo is looked up on the instance; shadow it for the duration of the call
	local fnOldDefault = rawget(mm, "GetDefaultUnitInfo")
	local fnDefault = mm.GetDefaultUnitInfo
	if type(fnDefault) == "function" then
		mm.GetDefaultUnitInfo = function(tSelf, ...)
			local tInfo = fnDefault(tSelf, ...)
			if type(tInfo) == "table" then
				tInfo.bAboveOverlay = true
				if strSize ~= "normal" then SetSize(tInfo) end
			end
			return tInfo
		end
	end

	local tResult = { pcall(fn, ...) }

	for strMarker, tMarker in pairs(tOld) do tMarkers[strMarker] = tMarker end
	mm.GetDefaultUnitInfo = fnOldDefault

	if not tResult[1] then
		error(tResult[2], 0)
	end
	return unpack(tResult, 2)
end

-- Does the minimap already show this group member as a unit in range?
function NexDots:IsDrawnAsUnit(nIndex)
	local unit = GroupLib.GetUnitForGroupMember(nIndex)
	if unit == nil or not unit:IsValid() or not unit:IsVisibleOnCurrentZoneMinimap() then return false end
	for _, strMarker in pairs(unit:GetMiniMapMarkers() or {}) do
		if strMarker == "GroupMember" then return true end
	end
	return false
end

function NexDots:InstallHooks()
	local mm = self.addonMiniMap
	local addon = self

	-- Group and raid members out of unit range (position from Group_UpdatePosition)
	local fnDrawGroupMember = mm.DrawGroupMember
	if type(fnDrawGroupMember) == "function" then
		mm.DrawGroupMember = function(tSelf, tMember, ...)
			local tInfo = tMember ~= nil and tMember.nIndex ~= nil and GroupLib.GetGroupMember(tMember.nIndex) or nil
			local strSprite = kstrDotSprite
			if addon.bDrawingAll and tInfo then
				local ok, bInRange = pcall(addon.IsDrawnAsUnit, addon, tMember.nIndex)
				if ok and bInRange then strSprite = kstrNoSprite end
			end
			return addon:WithSprites({ GroupMember = strSprite }, tInfo and tInfo.eClassId, fnDrawGroupMember, tSelf, tMember, ...)
		end
		self.tHooked.DrawGroupMember = true
	end

	-- GuardMiniMap also draws members in range here, at their last reported position: a second dot
	-- that lags behind the real one. Only during this loop such members get no symbol; when a
	-- member leaves the range, the minimap calls DrawGroupMember directly and needs the dot.
	local fnDrawGroupMembers = mm.DrawGroupMembers
	if type(fnDrawGroupMembers) == "function" and type(fnDrawGroupMember) == "function" then
		mm.DrawGroupMembers = function(...)
			addon.bDrawingAll = true
			local ok, strError = pcall(fnDrawGroupMembers, ...)
			addon.bDrawingAll = false
			if not ok then error(strError, 0) end
		end
	end

	-- Players in range (real units on the minimap)
	local fnHandleUnitCreated = mm.HandleUnitCreated
	if type(fnHandleUnitCreated) == "function" then
		mm.HandleUnitCreated = function(tSelf, unitNew, ...)
			-- our own mistakes must never keep the minimap from drawing the unit
			local ok, tSprites, eClassId = pcall(addon.GetSprites, addon, unitNew)
			if not ok then tSprites, eClassId = nil, nil end
			return addon:WithSprites(tSprites, eClassId, fnHandleUnitCreated, tSelf, unitNew, ...)
		end
		self.tHooked.HandleUnitCreated = true
	end
end

-- Redraws all players, e.g. after a setting changed.
function NexDots:Refresh()
	local mm = self.addonMiniMap
	if mm == nil then
		return
	end
	-- players in range; collect first, because drawing changes tUnitsShown
	if mm.HandleUnitCreated then
		local arUnits, tSeen = {}, {}
		local function Collect(unit)
			if unit ~= nil and unit:IsValid() and not tSeen[unit:GetId()] then
				tSeen[unit:GetId()] = true
				arUnits[#arUnits + 1] = unit
			end
		end
		for _, tShown in pairs(type(mm.tUnitsShown) == "table" and mm.tUnitsShown or {}) do
			local unit = tShown.unitObject
			if unit ~= nil and unit:IsValid() and unit:GetType() == "Player" then Collect(unit) end
		end
		-- GuardMiniMap keeps the bare units in a list of its own
		for _, unit in pairs(type(mm.tUnitsAll) == "table" and mm.tUnitsAll or {}) do
			if unit:IsValid() and unit:GetType() == "Player" then Collect(unit) end
		end
		if GroupLib.InGroup() then
			for idx = 2, GroupLib.GetMemberCount() do Collect(GroupLib.GetUnitForGroupMember(idx)) end
		end
		for _, unit in ipairs(arUnits) do pcall(mm.HandleUnitCreated, mm, unit) end
	end
	-- group members out of range
	if mm.DrawGroupMembers and mm.tGroupMembers and GroupLib.InGroup() then
		pcall(mm.DrawGroupMembers, mm)
	elseif mm.DrawGroupMember and mm.tGroupMembers and GroupLib.InGroup() then
		for idx = 2, GroupLib.GetMemberCount() do
			local unitMember = GroupLib.GetUnitForGroupMember(idx)
			if (unitMember == nil or not unitMember:IsValid()) and mm.tGroupMembers[idx] then
				pcall(mm.DrawGroupMember, mm, mm.tGroupMembers[idx])
			end
		end
	end
end

-----------------------------------------------------------------------------------------------
-- Settings window (/nexdots)
-----------------------------------------------------------------------------------------------

function NexDots:ToggleWindow()
	if self.wndMain == nil then
		if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then return end
		self:CreateWindow()
	end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:UpdateWindow()
		self.wndMain:Invoke()
	end
end

-- fixed texts, also after a language change
function NexDots:LabelWindow()
	local L = self.L
	local w = self.wndMain
	w:FindChild("Title"):SetText("NexDots")
	w:FindChild("EnabledCheck"):SetText(L.Enabled)
	w:FindChild("FriendsCheck"):SetText(L.Friends)
	w:FindChild("EnemiesCheck"):SetText(L.Enemies)
	w:FindChild("SizeLabel"):SetText(L.Size)
	w:FindChild("SizeSmall"):SetText(L.Small)
	w:FindChild("SizeMedium"):SetText(L.Medium)
	w:FindChild("SizeNormal"):SetText(L.Normal)
	w:FindChild("ClassLabel"):SetText(L.Classes)
	w:FindChild("HexLabel"):SetText(L.Hex)
	w:FindChild("ResetBtn"):SetText(L.Reset)
	w:FindChild("LangBtn"):SetText(string.format(L.Language, ktLangName[self.tSettings.strLang] or ktLangName.auto))
	for i, eClassId in ipairs(ktClassOrder) do
		self.tClassRows[eClassId]:SetText(L.Classnames[i])
	end
end

function NexDots:CreateWindow()
	local w = Apollo.LoadForm(self.xmlDoc, "NexDotsForm", nil, self)
	self.wndMain = w
	w:FindChild("SizeSmall"):SetData("small")
	w:FindChild("SizeMedium"):SetData("medium")
	w:FindChild("SizeNormal"):SetData("normal")

	local wndList = w:FindChild("ClassList")
	self.tClassRows = {}
	for i, eClassId in ipairs(ktClassOrder) do
		local wndRow = Apollo.LoadForm(self.xmlDoc, "NexDotsClassRow", wndList, self)
		wndRow:SetAnchorOffsets(0, (i - 1) * 32, 0, i * 32)
		wndRow:SetData(eClassId)
		self.tClassRows[eClassId] = wndRow
	end
	self.eSelectedClass = self.eSelectedClass or ktClassOrder[1]
	self:LabelWindow()
end

function NexDots:UpdateWindow()
	local w = self.wndMain
	if w == nil then
		return
	end
	w:FindChild("EnabledCheck"):SetCheck(self.tSettings.bEnabled)
	w:FindChild("FriendsCheck"):SetCheck(self.tSettings.bFriends)
	w:FindChild("EnemiesCheck"):SetCheck(self.tSettings.bEnemies)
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
function NexDots:SetClassColor(eClassId, strHex)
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
		self.timerColor = ApolloTimer.Create(0.3, false, "OnColorTimer", self)
	else
		self.timerColor:Start()
	end
end

function NexDots:OnColorTimer()
	self:Refresh()
end

function NexDots:OnClose()
	if self.wndMain then
		self.wndMain:Close()
	end
end

function NexDots:OnWindowClosed()
end

function NexDots:OnEnabledToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnabled = wndControl:IsChecked()
	self:Refresh()
end

function NexDots:OnFriendsToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bFriends = wndControl:IsChecked()
	self:Refresh()
end

function NexDots:OnEnemiesToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnemies = wndControl:IsChecked()
	self:Refresh()
end

function NexDots:OnLangBtn()
	local nNext = 1
	for i, strLang in ipairs(karLangOrder) do
		if strLang == self.tSettings.strLang then nNext = i % #karLangOrder + 1 end
	end
	self.tSettings.strLang = karLangOrder[nNext]
	self:ApplyLanguage()
end

function NexDots:OnSizeToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local strSize = wndControl:GetData()
	if ktSizes[strSize] then
		self.tSettings.strSize = strSize
	end
	self:UpdateWindow() -- also re-checks the button if it was unchecked
	self:Refresh()
end

function NexDots:OnClassSelected(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.eSelectedClass = wndControl:GetData()
	self:UpdateWindow()
end

function NexDots:OnColorChanged(wndHandler, wndControl, crNewColor)
	if crNewColor == nil or self.eSelectedClass == nil then return end
	local strHex = string.format("%02X%02X%02X",
		math.floor(crNewColor.r * 255 + 0.5), math.floor(crNewColor.g * 255 + 0.5), math.floor(crNewColor.b * 255 + 0.5))
	self.wndMain:FindChild("HexEdit"):SetText(strHex)
	self:SetClassColor(self.eSelectedClass, strHex)
end

function NexDots:OnHexEntered(wndHandler, wndControl)
	local strHex = string.upper(string.match(wndControl:GetText() or "", "^%s*#?(%x%x%x%x%x%x)%s*$") or "")
	if strHex == "" then
		wndControl:SetText(self:GetHex(self.eSelectedClass))
		return
	end
	self:SetClassColor(self.eSelectedClass, strHex)
	self:UpdateWindow()
end

function NexDots:OnResetColor()
	self:SetClassColor(self.eSelectedClass, nil)
	self:UpdateWindow()
end

-- What the client reports about the targeted player; helps when someone shows up with a wrong icon.
function NexDots:PrintTarget()
	local unit = GameLib.GetTargetUnit()
	if unit == nil or not unit:IsValid() or unit:GetType() ~= "Player" then
		self:Print(self.L.NoTarget)
		return
	end
	local unitPlayer = GameLib.GetPlayerUnit()
	local bHostile = unitPlayer ~= nil and unit:GetDispositionTo(unitPlayer) == Unit.CodeEnumDisposition.Hostile
	local tMarkers = unit:GetMiniMapMarkers()
	local arMarkers = {}
	for _, strMarker in ipairs(type(tMarkers) == "table" and tMarkers or {}) do arMarkers[#arMarkers + 1] = tostring(strMarker) end
	self:Print(string.format(self.L.Target, tostring(unit:GetName()), tostring(unit:GetType()), tostring(unit:IsInYourGroup()),
		tostring(unit:IsFriend()), tostring(unit:IsAccountFriend()), tostring(bHostile),
		#arMarkers > 0 and table.concat(arMarkers, ", ") or self.L.None))
end

function NexDots:PrintWho()
	local L = self.L
	self:Print(string.format(L.Friend, self.tSettings.bFriends and L.StOn or L.StOff, self.tSettings.bEnemies and L.StOn or L.StOff))
end

function NexDots:OnSlash(strCmd, strArg)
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
	elseif strOpt == "friends" or strOpt == "enemies" then -- toggles
		local strKey = strOpt == "friends" and "bFriends" or "bEnemies"
		self.tSettings[strKey] = not self.tSettings[strKey]
		self:Refresh()
		self:UpdateWindow()
		self:PrintWho()
	elseif strOpt == "target" then
		self:PrintTarget()
	elseif strOpt == "lang" or string.match(strOpt, "^lang%s") then
		local strLang = string.match(strOpt, "^lang%s+(%S+)%s*$")
		if strLang and ktLangName[strLang] then
			self.tSettings.strLang = strLang
			self:ApplyLanguage()
			self:Print(string.format(self.L.Language, ktLangName[strLang]))
		else
			self:Print(self.L.LangUsage)
		end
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
		self:PrintWho()
		if self.addonMiniMap == nil then
			for _, strLine in ipairs(self.tMiniMapReport or {}) do self:Print(string.format(self.L.Seen, strLine)) end
			self:Print(self.L.OtherName)
		end
		self:Print(self.L.Help)
	end
end

function NexDots:OnSave(eType)
	if eType ~= GameLib.CodeEnumAddonSaveLevel.Account then
		return nil
	end
	return {
		nVersion = 4, bEnabled = self.tSettings.bEnabled, bFriends = self.tSettings.bFriends, bEnemies = self.tSettings.bEnemies,
		strSize = self.tSettings.strSize, strLang = self.tSettings.strLang, tColors = self.tSettings.tColors,
	}
end

function NexDots:OnRestore(eType, tData)
	if eType ~= GameLib.CodeEnumAddonSaveLevel.Account or type(tData) ~= "table" then
		return
	end
	self.bRestored = true
	for _, strKey in ipairs({ "bEnabled", "bFriends", "bEnemies" }) do
		if tData[strKey] ~= nil then self.tSettings[strKey] = tData[strKey] and true or false end
	end
	if ktLangName[tData.strLang] then
		self.tSettings.strLang = tData.strLang
		self:ApplyLanguage()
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

local NexDotsInst = NexDots:new()
NexDotsInst:Init()
