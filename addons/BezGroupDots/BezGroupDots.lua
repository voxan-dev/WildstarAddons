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

function BezGroupDots:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = { bEnabled = true, strSize = "small", tColors = {} }
	o.tHooked = {}
	return o
end

function BezGroupDots:Init()
	Apollo.RegisterAddon(self, false, "", { "MiniMap" })
end

function BezGroupDots:OnLoad()
	Apollo.LoadSprites("BezGroupDotsSprites.xml", "BezGroupDots")
	Apollo.RegisterSlashCommand("bezdots", "OnSlashCommand", self)

	self.addonMiniMap = Apollo.GetAddon("MiniMap")
	if self.addonMiniMap == nil then
		self:Print("MiniMap addon not found, nothing to do.")
		return
	end
	self:InstallHooks()

	-- The minimap builds its windows later; redraw once it is surely up.
	self.timerRefresh = ApolloTimer.Create(5.0, false, "Refresh", self)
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
	local tMarker = mm and mm.tMinimapMarkerInfo and mm.tMinimapMarkerInfo.GroupMember
	if not self.tSettings.bEnabled or tMarker == nil or eClassId == nil then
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
		self:Print("This MiniMap version has neither DrawGroupMember nor HandleUnitCreated; dots are not possible.")
	end
end

-- Redraws all group members, e.g. after a setting changed.
function BezGroupDots:Refresh()
	local mm = self.addonMiniMap
	if mm == nil or mm.wndMiniMap == nil or not GroupLib.InGroup() then
		return
	end
	for idx = 2, GroupLib.GetMemberCount() do
		local unitMember = GroupLib.GetUnitForGroupMember(idx)
		if unitMember ~= nil and unitMember:IsValid() then
			if mm.HandleUnitCreated then
				mm:HandleUnitCreated(unitMember)
			end
		elseif mm.tGroupMembers and mm.tGroupMembers[idx] and mm.DrawGroupMember then
			mm:DrawGroupMember(mm.tGroupMembers[idx])
		end
	end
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
		self:Print("on")
	elseif strOpt == "off" then
		self.tSettings.bEnabled = false
		self:Refresh()
		self:Print("off (default icons)")
	elseif ktSizes[strOpt] then
		self.tSettings.strSize = strOpt
		self:Refresh()
		self:Print("size: " .. strOpt)
	elseif strOpt == "refresh" then
		self:Refresh()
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
			self:Print(ktClassDisplay[eClassId] .. ": " .. self:GetHex(eClassId) .. " (default)")
		elseif string.match(strValue, "^%x%x%x%x%x%x$") then
			self.tSettings.tColors[eClassId] = string.upper(strValue)
			self:Refresh()
			self:Print(ktClassDisplay[eClassId] .. ": " .. string.upper(strValue))
		else
			self:Print("color must be 6 hex digits, e.g. FF8A00")
		end
	else
		local tHooks = {}
		for k in pairs(self.tHooked) do tHooks[#tHooks + 1] = k end
		self:Print(string.format("%s, size %s, hooks: %s",
			self.tSettings.bEnabled and "on" or "off", self.tSettings.strSize,
			#tHooks > 0 and table.concat(tHooks, ", ") or "none"))
		self:Print("/bezdots on | off | small | medium | normal | refresh | colors | color <class> <RRGGBB|reset>")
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
