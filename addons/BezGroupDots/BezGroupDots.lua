-----------------------------------------------------------------------------------------------
-- BezGroupDots
-- Shows group and raid members on the minimap as dots in their class color instead of the
-- default smiley icons. Works by wrapping two methods of Carbine's MiniMap addon
-- (DrawGroupMember and HandleUnitCreated): just before they run, the GroupMember marker
-- gets the dot sprite and the member's class color, and right after it is put back.
-- Everything else (labels, tooltips, filters, edge arrows) stays Carbine's own code.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "GroupLib"
require "Unit"
require "ChatSystemLib"

local BezGroupDots = {}

local kstrDotSprite = "BezGroupDots:Dot"

-- Default class colors as RRGGBB. Red, yellow and green are avoided on purpose: the minimap
-- already uses them for hostile, neutral and friendly NPCs. In game: /bezdots color <class> <RRGGBB>
local ktDefaultColors = {
	[GameLib.CodeEnumClass.Warrior]      = "FF4FA3", -- pink
	[GameLib.CodeEnumClass.Engineer]     = "FF8A00", -- orange
	[GameLib.CodeEnumClass.Esper]        = "2F7BFF", -- blue
	[GameLib.CodeEnumClass.Medic]        = "2EE6D6", -- turquoise
	[GameLib.CodeEnumClass.Stalker]      = "A64DFF", -- purple
	[GameLib.CodeEnumClass.Spellslinger] = "FFFFFF", -- white
}

-- Names accepted by /bezdots color (English and German)
local ktClassNames = {
	warrior = GameLib.CodeEnumClass.Warrior,           krieger = GameLib.CodeEnumClass.Warrior,
	engineer = GameLib.CodeEnumClass.Engineer,         techniker = GameLib.CodeEnumClass.Engineer,
	esper = GameLib.CodeEnumClass.Esper,
	medic = GameLib.CodeEnumClass.Medic,               sanitaeter = GameLib.CodeEnumClass.Medic,
	stalker = GameLib.CodeEnumClass.Stalker,           meuchler = GameLib.CodeEnumClass.Stalker,
	spellslinger = GameLib.CodeEnumClass.Spellslinger, arkanschuetze = GameLib.CodeEnumClass.Spellslinger,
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
	},
	de = {
		Enabled = "Gruppenmitglieder als Punkte zeigen", Size = "Größe:", Small = "Klein", Medium = "Mittel", Normal = "Zoom",
		Classes = "Klasse anklicken, dann Farbe wählen:", Hex = "Hex", Reset = "Standardfarbe",
		Classnames = { "Krieger", "Techniker", "Esper", "Sanitäter", "Meuchler", "Arkanschütze" },
	},
}

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 or nId == 3 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
end

function BezGroupDots:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = { bEnabled = true, strSize = "small", tColors = {} }
	o.tHooked = {}
	return o
end

-- Carbine's MiniMap is a soft dependency: it only makes sure we load after it. If another addon
-- replaces the minimap, the "MiniMap" package does not exist and WildStar would show
-- "Error in MiniMap: Package not found" and refuse to load us. OnDependencyError below
-- answers true ("load anyway"); the hooks are then looked for later (see TryHook).
function BezGroupDots:Init()
	Apollo.RegisterAddon(self, false, "", { "MiniMap" })
end

function BezGroupDots:OnDependencyError(strDep, strError)
	if strDep == "MiniMap" then
		self.bMiniMapMissing = true
		return true
	end
	return false
end

-- Addon names of minimaps that can stand in for Carbine's. The first one that is loaded and
-- has the expected methods wins. Unverified guesses for replacement addons are harmless: a name
-- that does not exist is simply skipped. /bezdots minimap <AddonName> adds your own.
local kastrMiniMapNames = { "MiniMap", "ForgeUI_MiniMap", "ForgeUI_Minimap", "CandyUI_MiniMap", "SimpleMiniMap" }
local knMaxHookTries = 10
local knHookRetrySeconds = 3.0

function BezGroupDots:OnLoad()
	Apollo.LoadSprites("BezGroupDotsSprites.xml", "BezGroupDots")
	self.L = ktStrings[DetectLanguage()] or ktStrings.en
	self.xmlDoc = XmlDoc.CreateFromFile("BezGroupDots.xml")
	Apollo.RegisterSlashCommand("bezdots", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("BezGroupDots_Toggle", "ToggleWindow", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	self:OnInterfaceMenuListHasLoaded() -- in case the menu was already there

	-- Hook now if a minimap is already there, otherwise keep trying for a while: a replacement
	-- minimap may finish loading after us.
	self.nHookTries = 0
	if not self:TryHook() then
		self.timerHook = ApolloTimer.Create(knHookRetrySeconds, true, "OnHookTimer", self)
	end
end

function BezGroupDots:OnHookTimer()
	self.nHookTries = self.nHookTries + 1
	if self:TryHook() or self.nHookTries >= knMaxHookTries then
		if self.timerHook then self.timerHook:Stop() end
		if not self.addonMiniMap then
			self:Print("No usable minimap addon found (see /bezdots status). Dots stay off.")
		end
	end
end

-- Looks for a minimap addon with the methods we wrap. Never raises; returns true once hooked.
function BezGroupDots:TryHook()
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
-- Hooks
-----------------------------------------------------------------------------------------------

local function HexToColor(strHex)
	local r, g, b = string.match(strHex or "", "^(%x%x)(%x%x)(%x%x)$")
	if r == nil then
		return CColor.new(1, 1, 1, 1)
	end
	return CColor.new(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, 1)
end

function BezGroupDots:GetHex(eClassId)
	return self.tSettings.tColors[eClassId] or ktDefaultColors[eClassId] or kstrFallbackColor
end

-- Runs fn while the MiniMap's GroupMember marker shows a dot in the given class color.
function BezGroupDots:WithDot(eClassId, fn, ...)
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
		fnClassDefault = function() return nil end -- replacement minimaps may lack it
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

function BezGroupDots:InstallHooks()
	local mm = self.addonMiniMap
	local addon = self

	-- Members out of unit range (position from Group_UpdatePosition).
	local fnDrawGroupMember = mm.DrawGroupMember
	if type(fnDrawGroupMember) == "function" then
		mm.DrawGroupMember = function(tSelf, tMember, ...)
			local eClassId
			if tMember ~= nil and tMember.nIndex ~= nil then
				local tInfo = GroupLib.GetGroupMember(tMember.nIndex)
				eClassId = tInfo and tInfo.eClassId
			end
			return addon:WithDot(eClassId, fnDrawGroupMember, tSelf, tMember, ...)
		end
		self.tHooked.DrawGroupMember = true
	end

	-- Members in unit range (real units on the minimap).
	local fnHandleUnitCreated = mm.HandleUnitCreated
	if type(fnHandleUnitCreated) == "function" then
		mm.HandleUnitCreated = function(tSelf, unitNew, ...)
			local eClassId
			if unitNew ~= nil and unitNew:IsValid() and unitNew:IsInYourGroup() then
				eClassId = unitNew:GetClassId()
			end
			return addon:WithDot(eClassId, fnHandleUnitCreated, tSelf, unitNew, ...)
		end
		self.tHooked.HandleUnitCreated = true
	end

	if not self.tHooked.DrawGroupMember and not self.tHooked.HandleUnitCreated then
		self:Print("This minimap has neither DrawGroupMember nor HandleUnitCreated; dots are not possible.")
	end
end

-- Redraws all group members, e.g. after a setting changed.
function BezGroupDots:Refresh()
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

-----------------------------------------------------------------------------------------------
-- Settings window (/bezdots)
-----------------------------------------------------------------------------------------------

function BezGroupDots:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "BezGroupDots", { "BezGroupDots_Toggle", "", kstrDotSprite })
end

function BezGroupDots:ToggleWindow()
	if self.wndMain == nil then
		if self.xmlDoc == nil or not self.xmlDoc:IsLoaded() then
			self:Print("window not loaded yet")
			return
		end
		self:CreateWindow()
	end
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:UpdateWindow()
		self.wndMain:Invoke()
	end
end

function BezGroupDots:CreateWindow()
	local L = self.L
	local w = Apollo.LoadForm(self.xmlDoc, "BezGroupDotsForm", nil, self)
	self.wndMain = w
	w:FindChild("EnabledCheck"):SetText(L.Enabled)
	w:FindChild("SizeLabel"):SetText(L.Size)
	w:FindChild("SizeSmall"):SetText(L.Small)
	w:FindChild("SizeSmall"):SetData("small")
	w:FindChild("SizeMedium"):SetText(L.Medium)
	w:FindChild("SizeMedium"):SetData("medium")
	w:FindChild("SizeNormal"):SetText(L.Normal)
	w:FindChild("SizeNormal"):SetData("normal")
	w:FindChild("ClassLabel"):SetText(L.Classes)
	w:FindChild("HexLabel"):SetText(L.Hex)
	w:FindChild("ResetBtn"):SetText(L.Reset)

	local wndList = w:FindChild("ClassList")
	self.tClassRows = {}
	for i, eClassId in ipairs(ktClassOrder) do
		local wndRow = Apollo.LoadForm(self.xmlDoc, "ClassRow", wndList, self)
		wndRow:SetAnchorOffsets(0, (i - 1) * 32, 0, i * 32)
		wndRow:SetText(L.Classnames[i])
		wndRow:SetData(eClassId)
		self.tClassRows[eClassId] = wndRow
	end
	self.eSelectedClass = self.eSelectedClass or ktClassOrder[1]
end

function BezGroupDots:UpdateWindow()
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
function BezGroupDots:SetClassColor(eClassId, strHex)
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

function BezGroupDots:OnColorTimer()
	self:Refresh()
end

function BezGroupDots:OnClose()
	if self.wndMain then
		self.wndMain:Close()
	end
end

function BezGroupDots:OnWindowClosed()
end

function BezGroupDots:OnEnabledToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.tSettings.bEnabled = wndControl:IsChecked()
	self:Refresh()
end

function BezGroupDots:OnSizeToggle(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local strSize = wndControl:GetData()
	if ktSizes[strSize] then
		self.tSettings.strSize = strSize
	end
	self:UpdateWindow() -- also re-checks the button if it was unchecked
	self:Refresh()
end

function BezGroupDots:OnClassSelected(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.eSelectedClass = wndControl:GetData()
	self:UpdateWindow()
end

function BezGroupDots:OnColorChanged(wndHandler, wndControl, crNewColor)
	if crNewColor == nil or self.eSelectedClass == nil then return end
	local strHex = string.format("%02X%02X%02X",
		math.floor(crNewColor.r * 255 + 0.5), math.floor(crNewColor.g * 255 + 0.5), math.floor(crNewColor.b * 255 + 0.5))
	self.wndMain:FindChild("HexEdit"):SetText(strHex)
	self:SetClassColor(self.eSelectedClass, strHex)
end

function BezGroupDots:OnHexEntered(wndHandler, wndControl)
	local strHex = string.upper(string.match(wndControl:GetText() or "", "^%s*#?(%x%x%x%x%x%x)%s*$") or "")
	if strHex == "" then
		wndControl:SetText(self:GetHex(self.eSelectedClass))
		return
	end
	self:SetClassColor(self.eSelectedClass, strHex)
	self:UpdateWindow()
end

function BezGroupDots:OnResetColor()
	self:SetClassColor(self.eSelectedClass, nil)
	self:UpdateWindow()
end

-----------------------------------------------------------------------------------------------
-- Slash command and saved settings
-----------------------------------------------------------------------------------------------

function BezGroupDots:Print(strText)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "BezGroupDots: " .. strText, "")
end

function BezGroupDots:OnSlashCommand(strCmd, strArg)
	local strOpt = string.lower(strArg or "")
	if strOpt == "on" then
		self.tSettings.bEnabled = true
		self:Refresh()
		self:UpdateWindow()
		self:Print("on")
	elseif strOpt == "off" then
		self.tSettings.bEnabled = false
		self:Refresh()
		self:UpdateWindow()
		self:Print("off (default icons)")
	elseif ktSizes[strOpt] then
		self.tSettings.strSize = strOpt
		self:Refresh()
		self:UpdateWindow()
		self:Print("size: " .. strOpt)
	elseif strOpt == "refresh" then
		self:Refresh()
	elseif strOpt == "rehook" or string.match(strOpt, "^minimap%s") then
		local strName = string.match(strArg or "", "^%s*[Mm][Ii][Nn][Ii][Mm][Aa][Pp]%s+(%S+)")
		if strName then self.strUserMiniMap = strName end
		self.nHookTries = 0
		if self:TryHook() then
			self:Print("hooked " .. tostring(self.strMiniMapName))
		else
			self:Print("no usable minimap found")
		end
	elseif strOpt == "" then
		self:ToggleWindow()
	elseif strOpt == "colors" then
		for eClassId, strName in pairs(ktClassDisplay) do
			self:Print(string.format("%s: %s%s", strName, self:GetHex(eClassId),
				self.tSettings.tColors[eClassId] and " (own)" or ""))
		end
	elseif string.match(strOpt, "^color%s") then
		local strClass, strValue = string.match(strOpt, "^color%s+(%S+)%s+#?(%S+)$")
		local eClassId = strClass and ktClassNames[strClass]
		if eClassId == nil then
			self:Print("usage: /bezdots color <warrior|engineer|esper|medic|stalker|spellslinger> <RRGGBB|reset>")
		elseif strValue == "reset" then
			self.tSettings.tColors[eClassId] = nil
			self:Refresh()
			self:UpdateWindow()
			self:Print(ktClassDisplay[eClassId] .. ": " .. self:GetHex(eClassId) .. " (default)")
		elseif string.match(strValue, "^%x%x%x%x%x%x$") then
			self.tSettings.tColors[eClassId] = string.upper(strValue)
			self:Refresh()
			self:UpdateWindow()
			self:Print(ktClassDisplay[eClassId] .. ": " .. string.upper(strValue))
		else
			self:Print("color must be 6 hex digits, e.g. FF8A00")
		end
	else -- "status" or anything unknown
		local tHooks = {}
		for k in pairs(self.tHooked) do tHooks[#tHooks + 1] = k end
		self:Print(string.format("%s, size %s, minimap: %s, hooks: %s",
			self.tSettings.bEnabled and "on" or "off", self.tSettings.strSize,
			self.strMiniMapName or "none found",
			#tHooks > 0 and table.concat(tHooks, ", ") or "none"))
		if self.addonMiniMap == nil then
			if self.bMiniMapMissing then
				self:Print("The standard MiniMap addon is not loaded (another addon replaces it).")
			end
			for _, strLine in ipairs(self.tMiniMapReport or {}) do self:Print("seen: " .. strLine) end
			self:Print("If your minimap addon has another name: /bezdots minimap <AddonName>")
		end
		self:Print("/bezdots (window) | on | off | small | medium | normal | refresh | rehook | minimap <AddonName> | colors | color <class> <RRGGBB|reset> | status")
	end
end

function BezGroupDots:OnSave(eType)
	if eType ~= GameLib.CodeEnumAddonSaveLevel.Account then
		return nil
	end
	return { nVersion = 3, bEnabled = self.tSettings.bEnabled, strSize = self.tSettings.strSize, tColors = self.tSettings.tColors }
end

function BezGroupDots:OnRestore(eType, tData)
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

local BezGroupDotsInst = BezGroupDots:new()
BezGroupDotsInst:Init()
