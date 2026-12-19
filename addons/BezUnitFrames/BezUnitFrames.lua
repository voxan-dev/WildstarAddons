-----------------------------------------------------------------------------------------------
-- BezUnitFrames: classic, configurable unit frames for WildStar.
-----------------------------------------------------------------------------------------------
require "Window"
require "GameLib"
require "ChatSystemLib"

local BezUnitFrames = {}
local kstrPlayerColor = "FF72B83F"
local kstrTargetColor = "FFB94A43"
local kstrResourceColor = "FF45A9CE"
local kstrPsiColor = "FFB66AFF"
local kstrCastColor = "FFD5A64A"
local ktClassResource = {
	[GameLib.CodeEnumClass.Warrior] = { 1, "KINETIC ENERGY", "FFFFA23A" },
	[GameLib.CodeEnumClass.Engineer] = { 1, "VOLATILITY", "FFED6B47" },
	[GameLib.CodeEnumClass.Esper] = { 1, "PSI POINTS", kstrPsiColor },
	[GameLib.CodeEnumClass.Medic] = { 1, "ACTUATORS", "FF4FE0BD" },
	[GameLib.CodeEnumClass.Stalker] = { 3, "SUIT POWER", "FFB94A43" },
	[GameLib.CodeEnumClass.Spellslinger] = { 4, "SPELL POWER", "FF58C9F0" },
}

local ktDefaults = {
	bLocked = true, bPlayer = true, bTarget = true, bTargetOfTarget = true,
	bPlayerCast = true, bTargetCast = true, bResource = true,
	tAnchors = {},
}

function BezUnitFrames:Init()
	Apollo.RegisterAddon(self, false, "BezUnitFrames")
end

function BezUnitFrames:OnLoad()
	self.tSettings = self.tSettings or {}
	for key, value in pairs(ktDefaults) do
		if self.tSettings[key] == nil then self.tSettings[key] = value end
	end
	self.xmlDoc = XmlDoc.CreateFromFile("BezUnitFrames.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
	Apollo.RegisterSlashCommand("bezuf", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("bezunitframes", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("BezUnitFrames_Toggle", "ToggleOptions", self)
	self:OnInterfaceMenuListHasLoaded()
end

function BezUnitFrames:OnDocLoaded()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end
	self.wndPlayer = Apollo.LoadForm(self.xmlDoc, "BezUF_Player", "InWorldHudStratum", self)
	self.wndTarget = Apollo.LoadForm(self.xmlDoc, "BezUF_Target", "InWorldHudStratum", self)
	self.wndToT = Apollo.LoadForm(self.xmlDoc, "BezUF_ToT", "InWorldHudStratum", self)
	self.wndPlayerCast = Apollo.LoadForm(self.xmlDoc, "BezUF_PlayerCast", "InWorldHudStratum", self)
	self.wndTargetCast = Apollo.LoadForm(self.xmlDoc, "BezUF_TargetCast", "InWorldHudStratum", self)
	self.wndResource = Apollo.LoadForm(self.xmlDoc, "BezUF_Resource", "InWorldHudStratum", self)
	self.wndOptions = Apollo.LoadForm(self.xmlDoc, "BezUF_Options", nil, self)
	self.wndOptions:Show(false, true)

	self.wndPlayer:FindChild("Health"):SetBarColor(kstrPlayerColor)
	self.wndTarget:FindChild("Health"):SetBarColor(kstrTargetColor)
	self.wndToT:FindChild("Health"):SetBarColor(kstrTargetColor)
	self.wndPlayerCast:FindChild("Progress"):SetBarColor(kstrCastColor)
	self.wndTargetCast:FindChild("Progress"):SetBarColor(kstrCastColor)
	self.wndResource:FindChild("Progress"):SetBarColor(kstrResourceColor)
	for i = 1, 5 do
		local pip = self.wndResource:FindChild("PsiSegments"):FindChild("PSI" .. i):FindChild("PipFill")
		pip:SetMax(1)
		pip:SetBarColor(kstrPsiColor)
	end
	self:ApplySettings()
	self:RestoreAnchors()

	Apollo.RegisterEventHandler("CharacterCreated", "OnUpdate", self)
	Apollo.RegisterEventHandler("TargetUnitChanged", "OnTargetChanged", self)
	Apollo.RegisterEventHandler("AlternateTargetUnitChanged", "OnTargetChanged", self)
	self.timerUpdate = ApolloTimer.Create(0.1, true, "OnUpdate", self)
	self:OnUpdate()
end

local function ValidUnit(unit)
	return unit ~= nil and (not unit.IsValid or unit:IsValid())
end

local function UpdateUnitFrame(frame, unit)
	if not frame then return end
	if not ValidUnit(unit) then frame:Show(false, true); return end
	local maximum = unit:GetMaxHealth() or 0
	if maximum <= 0 then frame:Show(false, true); return end
	local health = unit:GetHealth() or 0
	local level = unit.GetLevel and unit:GetLevel() or nil
	local name = unit:GetName() or "Unit"
	frame:FindChild("Name"):SetText(level and (name .. "  -  " .. tostring(level)) or name)
	frame:FindChild("Health"):SetMax(maximum)
	frame:FindChild("Health"):SetProgress(health)
	frame:FindChild("HealthText"):SetText(string.format("%d / %d", math.floor(health), math.floor(maximum)))
	local shield = unit.GetShieldCapacity and unit:GetShieldCapacity() or 0
	local shieldMax = unit.GetShieldCapacityMax and unit:GetShieldCapacityMax() or 0
	local shieldText = frame:FindChild("ShieldText")
	if shieldMax > 0 then
		shieldText:SetText(string.format("Shield  %d / %d", math.floor(shield), math.floor(shieldMax)))
	else
		shieldText:SetText("")
	end
	frame:Show(true, true)
end

local function UpdateCastFrame(frame, unit)
	if not frame then return end
	if not ValidUnit(unit) or not unit.GetCastDuration then frame:Show(false, true); return end
	local duration = unit:GetCastDuration() or 0
	local elapsed = unit:GetCastElapsed() or 0
	if duration <= 0 or elapsed >= duration then frame:Show(false, true); return end
	frame:FindChild("Progress"):SetMax(duration)
	frame:FindChild("Progress"):SetProgress(elapsed)
	frame:FindChild("Text"):SetText(string.format("Casting  %.1f / %.1f", elapsed, duration))
	frame:Show(true, true)
end

function BezUnitFrames:OnUpdate()
	local player = GameLib.GetPlayerUnit()
	if not ValidUnit(player) then return end
	local target = GameLib.GetTargetUnit()
	local targetTarget = ValidUnit(target) and target:GetTarget() or nil
	if self.tSettings.bPlayer then UpdateUnitFrame(self.wndPlayer, player) else self.wndPlayer:Show(false, true) end
	if self.tSettings.bTarget then UpdateUnitFrame(self.wndTarget, target) else self.wndTarget:Show(false, true) end
	if self.tSettings.bTargetOfTarget then UpdateUnitFrame(self.wndToT, targetTarget) else self.wndToT:Show(false, true) end
	if self.tSettings.bPlayerCast then UpdateCastFrame(self.wndPlayerCast, player) else self.wndPlayerCast:Show(false, true) end
	if self.tSettings.bTargetCast then UpdateCastFrame(self.wndTargetCast, target) else self.wndTargetCast:Show(false, true) end
	local resource = self.wndResource
	local classId = player.GetClassId and player:GetClassId() or nil
	local classResource = ktClassResource[classId]
	if self.tSettings.bResource and classResource then
		local resourceId = classResource[1]
		local current = player:GetResource(resourceId) or 0
		local maximum = player:GetMaxResource(resourceId) or 0
		local segments = resource:FindChild("PsiSegments")
		if classId == GameLib.CodeEnumClass.Esper and maximum > 0 then
			resource:FindChild("Progress"):Show(false, true)
			segments:Show(true, true)
			resource:FindChild("PsiText"):SetText(string.format("%s  %d / %d", classResource[2], math.floor(current), math.floor(maximum)))
			for i = 1, 5 do
				segments:FindChild("PSI" .. i):FindChild("PipFill"):SetProgress(current >= i and 1 or 0)
			end
		elseif maximum > 0 then
			segments:Show(false, true)
			local progress = resource:FindChild("Progress")
			progress:Show(true, true)
			progress:SetBarColor(classResource[3])
			progress:SetMax(maximum)
			progress:SetProgress(current)
			resource:FindChild("Text"):SetText(string.format("%s  %d / %d", classResource[2], math.floor(current), math.floor(maximum)))
		else
			resource:Show(false, true)
		end
		if maximum > 0 then resource:Show(true, true) end
	elseif self.tSettings.bResource and player.GetMaxFocus then
		local max = player:GetMaxFocus() or 0
		if max > 0 then
			resource:FindChild("PsiSegments"):Show(false, true)
			resource:FindChild("Progress"):Show(true, true)
			resource:FindChild("Progress"):SetBarColor(kstrResourceColor)
			resource:FindChild("Progress"):SetMax(max)
			resource:FindChild("Progress"):SetProgress(player:GetFocus() or 0)
			resource:FindChild("Text"):SetText(string.format("FOCUS  %d / %d", math.floor(player:GetFocus() or 0), math.floor(max)))
			resource:Show(true, true)
		else resource:Show(false, true) end
	else resource:Show(false, true) end
end

function BezUnitFrames:OnTargetChanged()
	self:OnUpdate()
end

function BezUnitFrames:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "BezUnitFrames", { "BezUnitFrames_Toggle", "", "" })
end

function BezUnitFrames:ToggleOptions()
	if self.wndOptions:IsShown() then self.wndOptions:Close() else self:UpdateOptions(); self.wndOptions:Invoke() end
end

function BezUnitFrames:UpdateOptions()
	local w = self.wndOptions
	w:FindChild("PlayerCheck"):SetCheck(self.tSettings.bPlayer)
	w:FindChild("TargetCheck"):SetCheck(self.tSettings.bTarget)
	w:FindChild("ToTCheck"):SetCheck(self.tSettings.bTargetOfTarget)
	w:FindChild("PlayerCastCheck"):SetCheck(self.tSettings.bPlayerCast)
	w:FindChild("TargetCastCheck"):SetCheck(self.tSettings.bTargetCast)
	w:FindChild("ResourceCheck"):SetCheck(self.tSettings.bResource)
	w:FindChild("LockButton"):SetText(self.tSettings.bLocked and "Frames unlocked" or "Frames locked")
end

function BezUnitFrames:ApplySettings()
	local shown = { Player = self.tSettings.bPlayer, Target = self.tSettings.bTarget, ToT = self.tSettings.bTargetOfTarget,
		PlayerCast = self.tSettings.bPlayerCast, TargetCast = self.tSettings.bTargetCast, Resource = self.tSettings.bResource }
	for name, enabled in pairs(shown) do
		local wnd = self["wnd" .. name]
		if wnd and not enabled then wnd:Show(false, true) end
	end
	local frames = { self.wndPlayer, self.wndTarget, self.wndToT, self.wndPlayerCast, self.wndTargetCast, self.wndResource }
	for _, frame in ipairs(frames) do
		if frame then
			frame:SetStyle("Moveable", not self.tSettings.bLocked)
			frame:SetStyle("RequireMetaKeyToMove", self.tSettings.bLocked)
		end
	end
end

function BezUnitFrames:OnOptionChanged(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local keys = {
		PlayerCheck = "bPlayer", TargetCheck = "bTarget", ToTCheck = "bTargetOfTarget",
		PlayerCastCheck = "bPlayerCast", TargetCastCheck = "bTargetCast", ResourceCheck = "bResource",
	}
	local key = keys[wndControl:GetName()]
	if key then self.tSettings[key] = wndControl:IsChecked(); self:OnUpdate() end
end

function BezUnitFrames:OnLockToggle()
	self.tSettings.bLocked = not self.tSettings.bLocked
	self:ApplySettings()
	self:UpdateOptions()
	self:Print(self.tSettings.bLocked and "Frames locked." or "Frames unlocked. Drag the frames to reposition them.")
end

function BezUnitFrames:OnCloseOptions()
	self.wndOptions:Close()
end

function BezUnitFrames:OnSlashCommand(_, arg)
	local command = string.lower(arg or "")
	if command == "lock" then
		self.tSettings.bLocked = true; self:ApplySettings(); self:Print("Frames locked.")
	elseif command == "unlock" then
		self.tSettings.bLocked = false; self:ApplySettings(); self:Print("Frames unlocked. Drag the frames to reposition them.")
	elseif command == "reset" then
		self.tSettings.tAnchors = {}; self:ResetPositions(); self:Print("Frame positions reset.")
	else self:ToggleOptions() end
end

function BezUnitFrames:ResetPositions()
	local defaults = {
		{ self.wndPlayer, 38, -174, 358, -94 }, { self.wndTarget, -358, -174, -38, -94 },
		{ self.wndToT, -358, -245, -38, -198 }, { self.wndPlayerCast, 38, -198, 358, -176 },
		{ self.wndTargetCast, -358, -198, -38, -176 }, { self.wndResource, 38, -98, 358, -54 },
	}
	for _, row in ipairs(defaults) do row[1]:SetAnchorOffsets(row[2], row[3], row[4], row[5]) end
end

function BezUnitFrames:RestoreAnchors()
	local frames = { "Player", "Target", "ToT", "PlayerCast", "TargetCast", "Resource" }
	for _, name in ipairs(frames) do
		local offsets = self.tSettings.tAnchors[name]
		if offsets then self["wnd" .. name]:SetAnchorOffsets(unpack(offsets)) end
	end
end

function BezUnitFrames:OnSave(level)
	if level ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	if self.wndPlayer then
		local frames = { "Player", "Target", "ToT", "PlayerCast", "TargetCast", "Resource" }
		for _, name in ipairs(frames) do self.tSettings.tAnchors[name] = { self["wnd" .. name]:GetAnchorOffsets() } end
	end
	self.tSettings.nVersion = 1
	return self.tSettings
end

function BezUnitFrames:OnRestore(level, data)
	if level ~= GameLib.CodeEnumAddonSaveLevel.Account then return end
	if type(data) == "table" then
		self.tSettings = data
		for key, value in pairs(ktDefaults) do
			if self.tSettings[key] == nil then self.tSettings[key] = value end
		end
	end
end

function BezUnitFrames:Print(message)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "BezUnitFrames: " .. message, "")
end

local BezUnitFramesInst = BezUnitFrames
BezUnitFramesInst:Init()
