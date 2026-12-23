-----------------------------------------------------------------------------------------------
-- NexUnitFrames: classic, configurable unit frames for WildStar.
-- Player, target and target-of-target frames, cast bars with spell names, every buff and
-- debuff on player and target, and the class resource bar.
-----------------------------------------------------------------------------------------------
require "Window"
require "GameLib"
require "ChatSystemLib"
require "Unit"

local NexUnitFrames = {}
local Locale = NexUnitFramesLocale   -- Locale.lua steht in der toc.xml vor diesem Skript

-- Aktive Sprache. Standard Englisch, bis ApplyLanguageSetting() die richtige wählt.
local tL = Locale.tStrings.en
local strLang = "en"

local function SetLanguage(str)
	if not Locale.tStrings[str] then str = "en" end
	strLang = str
	tL = Locale.tStrings[str]
end

-- Text zu einem Schlüssel; fehlt er in der Sprache, gilt Englisch, sonst der Schlüssel selbst.
local function L(strKey, ...)
	local str = tL[strKey] or Locale.tStrings.en[strKey] or strKey
	if select("#", ...) > 0 then return string.format(str, ...) end
	return str
end

local kstrPlayerColor = "FF72B83F"
local kstrTargetColor = "FFB94A43"
local kstrResourceColor = "FF45A9CE"
local kstrPsiColor = "FFB66AFF"
local kstrCastColor = "FFD5A64A"
local kstrTargetCastColor = "FFFF9A3C"

-- Cast bar colours by what the cast means for you.
local ktCastLook = {
	player = { "FFD5A64A", "FFFFFFFF" },      -- your own cast
	normal = { "FFFF9A3C", "FFFFFFFF" },      -- enemy cast, can be interrupted
	backlash = { "FFFF4F5E", "FFFFFFFF" },    -- interrupt telegraph: break its armor
	evade = { "FF3FA9FF", "FFFFFFFF" },       -- evade telegraph: dodge it
	locked = { "FF6F7C88", "FFD3DDE6" },      -- infinite interrupt armor
	vulnerable = { "FFE040FF", "FFFFFFFF" },  -- target is vulnerable (Moment of Opportunity)
	done = { "FF7CE8A0", "FF0B1A12" },        -- short afterglow when a cast ends
}
local knMinScale, knMaxScale = 0.5, 2.0
local knWheelStep = 0.05
-- Shown in a frame while the frames are unlocked and it has nothing to show, so it can be placed.
local ktPlaceholder = {  -- Schlüssel in Locale.lua
	Target = "PhTarget", ToT = "PhToT",
	PlayerCast = "PhPlayerCast", TargetCast = "PhTargetCast",
}

-- Text fields that follow the two font choices, with their original fonts from the XML.
local ktFontFields = {
	Name = {
		{ "Player", "Name", "CRB_InterfaceMedium_B" }, { "Target", "Name", "CRB_InterfaceMedium_B" },
		{ "ToT", "Name", "CRB_InterfaceSmall_B" },
		{ "PlayerCast", "SpellName", "CRB_InterfaceMedium_BO" }, { "TargetCast", "SpellName", "CRB_InterfaceMedium_BO" },
	},
	Number = {
		{ "Player", "HealthText", "CRB_InterfaceSmall_B" }, { "Target", "HealthText", "CRB_InterfaceSmall_B" },
		{ "ToT", "HealthText", "CRB_InterfaceTiny_B" },
		{ "Player", "ShieldText", "CRB_InterfaceSmall" }, { "Target", "ShieldText", "CRB_InterfaceSmall" },
		{ "ToT", "ShieldText", "CRB_InterfaceTiny" },
		{ "PlayerCast", "Time", "CRB_InterfaceSmall_BO" }, { "TargetCast", "Time", "CRB_InterfaceSmall_BO" },
		{ "Resource", "Text", "CRB_InterfaceSmall_B" }, { "Resource", "PsiText", "CRB_InterfaceTiny_B" },
	},
}
-- Used only if the client does not answer Apollo.GetGameFonts().
local ktFallbackFonts = { "CRB_InterfaceTiny", "CRB_InterfaceTiny_BB", "CRB_InterfaceSmall", "CRB_InterfaceSmall_B",
	"CRB_InterfaceSmall_BO", "CRB_InterfaceMedium", "CRB_InterfaceMedium_B", "CRB_InterfaceMedium_BO",
	"CRB_InterfaceLarge", "CRB_InterfaceLarge_B", "CRB_HeaderTiny", "CRB_HeaderSmall", "CRB_HeaderMedium",
	"CRB_HeaderLarge", "CRB_HeaderHuge", "CRB_HeaderGigantic", "CRB_Pixel", "CRB_FloaterSmall", "CRB_FloaterLarge",
	"CRB_Button", "CRB_Dialog", "Nameplates", "Subtitle", "Thick" }
local knAfterglowTicks = 5 -- 0.5 s at the 0.1 s update rate
local ktFrameNames = { "Player", "Target", "ToT", "PlayerCast", "TargetCast", "Resource",
	"PlayerBuffs", "PlayerDebuffs", "TargetBuffs", "TargetDebuffs" }
local ktClassResource = {
	[GameLib.CodeEnumClass.Warrior] = { 1, "ResWarrior", "FFFFA23A" },
	[GameLib.CodeEnumClass.Engineer] = { 1, "ResEngineer", "FFED6B47" },
	[GameLib.CodeEnumClass.Esper] = { 1, "ResEsper", kstrPsiColor },
	[GameLib.CodeEnumClass.Medic] = { 1, "ResMedic", "FF4FE0BD" },
	[GameLib.CodeEnumClass.Stalker] = { 3, "ResStalker", "FFB94A43" },
	[GameLib.CodeEnumClass.Spellslinger] = { 4, "ResSpellslinger", "FF58C9F0" },
}

local ktDefaults = {
	bLocked = true, bPlayer = true, bTarget = true, bTargetOfTarget = true,
	bPlayerCast = true, bTargetCast = true, bResource = true,
	bPlayerAuras = true, bTargetAuras = true,
	nScale = 1.0,     -- all frames together (slider)
	tScales = {},     -- per frame, Ctrl + mouse wheel; multiplies nScale
	strNameFont = nil, strNumberFont = nil, -- nil = the original font of each field
	tAnchors = {},
	strLang = "auto", -- "auto" (client language), "de", "en" or "fr"
}

function NexUnitFrames:Init()
	Apollo.RegisterAddon(self, false, "NexUnitFrames")
end

-- Picks the language from the setting (auto = language of the client).
function NexUnitFrames:ApplyLanguageSetting()
	local str = self.tSettings and self.tSettings.strLang
	if str == nil or str == "auto" or not Locale.tStrings[str] then
		SetLanguage(Locale.Detect())
	else
		SetLanguage(str)
	end
end

function NexUnitFrames:OnLoad()
	self.tSettings = self.tSettings or {}
	for key, value in pairs(ktDefaults) do
		if self.tSettings[key] == nil then self.tSettings[key] = value end
	end
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexUnitFrames.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
	Apollo.RegisterSlashCommand("nexuf", "OnSlashCommand", self)
	Apollo.RegisterSlashCommand("nexunitframes", "OnSlashCommand", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("NexUnitFrames_Toggle", "ToggleOptions", self)
	self:OnInterfaceMenuListHasLoaded()
end

function NexUnitFrames:OnDocLoaded()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end
	self.wndPlayer = Apollo.LoadForm(self.xmlDoc, "NexUF_Player", "InWorldHudStratum", self)
	self.wndTarget = Apollo.LoadForm(self.xmlDoc, "NexUF_Target", "InWorldHudStratum", self)
	self.wndToT = Apollo.LoadForm(self.xmlDoc, "NexUF_ToT", "InWorldHudStratum", self)
	self.wndPlayerCast = Apollo.LoadForm(self.xmlDoc, "NexUF_PlayerCast", "InWorldHudStratum", self)
	self.wndTargetCast = Apollo.LoadForm(self.xmlDoc, "NexUF_TargetCast", "InWorldHudStratum", self)
	self.wndResource = Apollo.LoadForm(self.xmlDoc, "NexUF_Resource", "InWorldHudStratum", self)
	self.wndPlayerBuffs = Apollo.LoadForm(self.xmlDoc, "NexUF_PlayerBuffs", "InWorldHudStratum", self)
	self.wndPlayerDebuffs = Apollo.LoadForm(self.xmlDoc, "NexUF_PlayerDebuffs", "InWorldHudStratum", self)
	self.wndTargetBuffs = Apollo.LoadForm(self.xmlDoc, "NexUF_TargetBuffs", "InWorldHudStratum", self)
	self.wndTargetDebuffs = Apollo.LoadForm(self.xmlDoc, "NexUF_TargetDebuffs", "InWorldHudStratum", self)
	self.tCast = { PlayerCast = {}, TargetCast = {} }
	self.wndOptions = Apollo.LoadForm(self.xmlDoc, "NexUF_Options", nil, self)
	self.wndOptions:Show(false, true)
	self.wndFontPicker = Apollo.LoadForm(self.xmlDoc, "NexUF_FontPicker", nil, self)
	if self.wndFontPicker then self.wndFontPicker:Show(false, true) end

	self.wndPlayer:FindChild("Health"):SetBarColor(kstrPlayerColor)
	self.wndTarget:FindChild("Health"):SetBarColor(kstrTargetColor)
	self.wndToT:FindChild("Health"):SetBarColor(kstrTargetColor)
	self.wndPlayerCast:FindChild("Progress"):SetBarColor(kstrCastColor)
	self.wndTargetCast:FindChild("Progress"):SetBarColor(kstrTargetCastColor)
	self.wndResource:FindChild("Progress"):SetBarColor(kstrResourceColor)
	for i = 1, 5 do
		local pip = self.wndResource:FindChild("PsiSegments"):FindChild("PSI" .. i):FindChild("PipFill")
		pip:SetMax(1)
		pip:SetBarColor(kstrPsiColor)
	end
	self:ApplyLanguageSetting()
	self:ApplyTexts()
	self:ApplySettings()
	self:ApplyFonts()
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

local function ShowUnitPlaceholder(frame, strLabel)
	frame:FindChild("Name"):SetText(L("DragMe", strLabel))
	frame:FindChild("Health"):SetMax(1)
	frame:FindChild("Health"):SetProgress(1)
	frame:FindChild("HealthText"):SetText(L("WheelSize"))
	frame:FindChild("ShieldText"):SetText("")
	frame:Show(true, true)
end

local function UpdateUnitFrame(frame, unit, strPlaceholder)
	if not frame then return end
	if not ValidUnit(unit) then
		if strPlaceholder then ShowUnitPlaceholder(frame, strPlaceholder) else frame:Show(false, true) end
		return
	end
	local maximum = unit:GetMaxHealth() or 0
	if maximum <= 0 then frame:Show(false, true); return end
	local health = unit:GetHealth() or 0
	local level = unit.GetLevel and unit:GetLevel() or nil
	local name = unit:GetName() or L("UnitFallback")
	frame:FindChild("Name"):SetText(level and (name .. "  -  " .. tostring(level)) or name)
	frame:FindChild("Health"):SetMax(maximum)
	frame:FindChild("Health"):SetProgress(health)
	frame:FindChild("HealthText"):SetText(string.format("%d / %d", math.floor(health), math.floor(maximum)))
	local shield = unit.GetShieldCapacity and unit:GetShieldCapacity() or 0
	local shieldMax = unit.GetShieldCapacityMax and unit:GetShieldCapacityMax() or 0
	local shieldText = frame:FindChild("ShieldText")
	if shieldMax > 0 then
		shieldText:SetText(L("Shield", math.floor(shield), math.floor(shieldMax)))
	else
		shieldText:SetText("")
	end
	frame:Show(true, true)
end

-- Reads what a unit is casting right now. Returns nil when nothing is shown, otherwise a table
-- with the spell name, elapsed and total time in milliseconds and a look from ktCastLook.
local function ReadCast(unit, bEnemyView)
	if not ValidUnit(unit) or not unit.GetCastDuration then return nil end
	if bEnemyView and unit.GetCCStateTimeRemaining and Unit and Unit.CodeEnumCCState then
		local vulnerable = unit:GetCCStateTimeRemaining(Unit.CodeEnumCCState.Vulnerability) or 0
		if vulnerable > 0 then
			-- Like the original target frame: the bar drains while the window lasts.
			local total = math.max(4000, vulnerable * 1000)
			return { strName = L("Vulnerable"), nElapsed = total - vulnerable * 1000, nDuration = total, nRemaining = vulnerable * 1000, strLook = "vulnerable", bDrain = true }
		end
	end
	local duration = unit:GetCastDuration() or 0 -- milliseconds
	local elapsed = unit:GetCastElapsed() or 0
	local active = duration > 0 and elapsed < duration
	local shown = unit.ShouldShowCastBar and unit:ShouldShowCastBar() or false
	if not active and not shown then return nil end
	if duration <= 0 then return nil end
	local look = bEnemyView and "normal" or "player"
	if bEnemyView then
		local eType = unit.GetCastBarType and unit:GetCastBarType() or nil
		local tTypes = Unit and Unit.CodeEnumCastBarType
		if tTypes and eType == tTypes.Telegraph_Backlash then look = "backlash"
		elseif tTypes and eType == tTypes.Telegraph_Evade then look = "evade" end
		if unit.GetInterruptArmorMax and unit:GetInterruptArmorMax() == -1 then look = "locked" end
	end
	local name = unit.GetCastName and unit:GetCastName() or ""
	if name == "" then name = L("Casting") end
	return { strName = name, nElapsed = math.min(elapsed, duration), nDuration = duration,
		nRemaining = math.max(0, duration - elapsed), strLook = look }
end

local function FormatSeconds(ms)
	return string.format("%.1fs", ms / 1000)
end

-- Interrupt armor badge on the enemy cast bar: how many interrupts are still needed.
local function UpdateBadge(badge, unit, bEnemyView)
	if not badge then return end
	if not bEnemyView or not unit.GetInterruptArmorMax then badge:Show(false, true); return end
	local maximum = unit:GetInterruptArmorMax() or 0
	local value = unit.GetInterruptArmorValue and unit:GetInterruptArmorValue() or 0
	if maximum == -1 then
		badge:SetText(L("Locked")); badge:SetBGColor("FF3A434C")
	elseif maximum > 0 and value > 0 then
		badge:SetText(L("IA", value)); badge:SetBGColor("FF1B4F6B")
	elseif maximum > 0 then
		badge:SetText(L("Break")); badge:SetBGColor("FF1F7A45")
	else
		badge:Show(false, true); return
	end
	badge:Show(true, true)
end

-- Sets text (and colour) on a child window if it exists. Older layouts (1.1.0 XML) have no
-- SpellName/Time/Badge children, so every lookup is guarded.
local function SetChildText(frame, name, text, color)
	local wnd = frame:FindChild(name)
	if not wnd then return false end
	if color then wnd:SetTextColor(color) end
	wnd:SetText(text)
	return true
end

local function ShowCastText(frame, name, time, color)
	if not SetChildText(frame, "SpellName", name, color) then
		-- Old layout: one centred text field.
		SetChildText(frame, "Text", time ~= "" and (name .. "  " .. time) or name, color)
		return
	end
	SetChildText(frame, "Time", time)
end

-- tState remembers the last cast so a finished cast stays readable for half a second.
local function UpdateCastFrame(frame, unit, tState, bEnemyView, strPlaceholder)
	if not frame then return end
	local progress = frame:FindChild("Progress")
	if not progress then frame:Show(false, true); return end
	local badge = frame:FindChild("Badge")
	local cast = ReadCast(unit, bEnemyView)
	if cast then
		local look = ktCastLook[cast.strLook] or ktCastLook.normal
		tState.strName = cast.strName
		tState.nAfterglow = cast.bDrain and 0 or knAfterglowTicks
		progress:SetBarColor(look[1])
		progress:SetMax(cast.nDuration)
		progress:SetProgress(cast.bDrain and cast.nRemaining or cast.nElapsed)
		ShowCastText(frame, cast.strName, FormatSeconds(cast.nRemaining), look[2])
		UpdateBadge(badge, unit, bEnemyView and not cast.bDrain)
		frame:Show(true, true)
		return
	end
	if tState.nAfterglow and tState.nAfterglow > 0 and tState.strName then
		-- The cast just ended: keep the name on a full bar for a moment.
		tState.nAfterglow = tState.nAfterglow - 1
		local look = ktCastLook.done
		progress:SetBarColor(look[1])
		progress:SetMax(1)
		progress:SetProgress(1)
		ShowCastText(frame, tState.strName, "", look[2])
		if badge then badge:Show(false, true) end
		frame:Show(true, true)
		return
	end
	tState.strName = nil
	if strPlaceholder then
		-- Unlocked and not casting: a sample bar to drag around.
		progress:SetBarColor("884EBCCF")
		progress:SetMax(1)
		progress:SetProgress(0.65)
		ShowCastText(frame, L("DragMe", strPlaceholder), L("WheelShort"), "FFF1FBFF")
		if badge then badge:Show(false, true) end
		frame:Show(true, true)
		return
	end
	frame:Show(false, true)
end

-- Buff and debuff rows. The client's BuffContainerWindow draws every aura of the unit with
-- icon, stack count, time left and tooltip; we only hand it the unit.
local function UpdateAuraFrame(frame, unit, bUnlocked)
	if not frame then return end
	local auras = frame:FindChild("Auras")
	if not auras then frame:Show(false, true); return end
	if ValidUnit(unit) then
		-- Hand the unit over only when it changes; the container then keeps itself up to date.
		local id = unit.GetId and unit:GetId() or unit
		if frame:GetData() ~= id then
			auras:SetUnit(unit)
			frame:SetData(id)
		end
		frame:Show(true, true)
	else
		frame:SetData(nil)
		frame:Show(bUnlocked, true)
	end
end

function NexUnitFrames:OnUpdate()
	local player = GameLib.GetPlayerUnit()
	if not ValidUnit(player) then return end
	local target = GameLib.GetTargetUnit()
	local targetTarget = ValidUnit(target) and target:GetTarget() or nil
	local bUnlocked = not self.tSettings.bLocked
	local function Placeholder(name) return bUnlocked and ktPlaceholder[name] and L(ktPlaceholder[name]) or nil end
	if self.tSettings.bPlayer then UpdateUnitFrame(self.wndPlayer, player) else self.wndPlayer:Show(false, true) end
	if self.tSettings.bTarget then UpdateUnitFrame(self.wndTarget, target, Placeholder("Target")) else self.wndTarget:Show(false, true) end
	if self.tSettings.bTargetOfTarget then UpdateUnitFrame(self.wndToT, targetTarget, Placeholder("ToT")) else self.wndToT:Show(false, true) end
	if self.tSettings.bPlayerCast then UpdateCastFrame(self.wndPlayerCast, player, self.tCast.PlayerCast, false, Placeholder("PlayerCast")) else self.wndPlayerCast:Show(false, true) end
	local bEnemyView = ValidUnit(target) and target ~= player
	if self.tSettings.bTargetCast then UpdateCastFrame(self.wndTargetCast, target, self.tCast.TargetCast, bEnemyView, Placeholder("TargetCast")) else self.wndTargetCast:Show(false, true) end
	if self.tSettings.bPlayerAuras then
		UpdateAuraFrame(self.wndPlayerBuffs, player, bUnlocked)
		UpdateAuraFrame(self.wndPlayerDebuffs, player, bUnlocked)
	else
		self.wndPlayerBuffs:Show(false, true); self.wndPlayerDebuffs:Show(false, true)
	end
	if self.tSettings.bTargetAuras then
		UpdateAuraFrame(self.wndTargetBuffs, target, bUnlocked)
		UpdateAuraFrame(self.wndTargetDebuffs, target, bUnlocked)
	else
		self.wndTargetBuffs:Show(false, true); self.wndTargetDebuffs:Show(false, true)
	end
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
			resource:FindChild("PsiText"):SetText(string.format("%s  %d / %d", L(classResource[2]), math.floor(current), math.floor(maximum)))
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
			resource:FindChild("Text"):SetText(string.format("%s  %d / %d", L(classResource[2]), math.floor(current), math.floor(maximum)))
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
			resource:FindChild("Text"):SetText(string.format("%s  %d / %d", L("Focus"), math.floor(player:GetFocus() or 0), math.floor(max)))
			resource:Show(true, true)
		else resource:Show(false, true) end
	else resource:Show(false, true) end
end

function NexUnitFrames:OnTargetChanged()
	if self.tCast then self.tCast.TargetCast = {} end
	if self.wndTargetBuffs then self.wndTargetBuffs:SetData(nil); self.wndTargetDebuffs:SetData(nil) end
	self:OnUpdate()
end

-- Tooltip for a buff or debuff icon, built by the client's Tooltip helper like the original frames.
function NexUnitFrames:OnGenerateBuffTooltip(wndHandler, wndControl, tType, splBuff)
	if wndHandler == wndControl or Tooltip == nil or splBuff == nil then return end
	Tooltip.GetBuffTooltipForm(self, wndControl, splBuff, { bFutureSpell = false })
end

function NexUnitFrames:OnInterfaceMenuListHasLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexUnitFrames", { "NexUnitFrames_Toggle", "", "" })
end

-- Static texts that the XML only holds in English: set at run time in the chosen language.
local ktOptionChecks = { "PlayerCheck", "TargetCheck", "ToTCheck", "PlayerAurasCheck", "TargetAurasCheck",
	"PlayerCastCheck", "TargetCastCheck", "ResourceCheck" }
local ktAuraLabels = { PlayerDebuffs = "LblPlayerDebuffs", PlayerBuffs = "LblPlayerBuffs",
	TargetDebuffs = "LblTargetDebuffs", TargetBuffs = "LblTargetBuffs" }
local kstrHelpCommands = "/nexuf  |  /nexuf lock  |  /nexuf unlock  |  /nexuf reset  |  /nexuf scale 120  |  /nexuf scale reset  |  /nexuf fonts  |  /nexuf fonts reset  |  /nexuf lang"

function NexUnitFrames:ApplyTexts()
	local w = self.wndOptions
	if w then
		for _, name in ipairs(ktOptionChecks) do
			local wnd = w:FindChild(name)
			if wnd then wnd:SetText(L(name)) end
		end
		local help = w:FindChild("Help")
		if help then help:SetText(kstrHelpCommands .. "  |  " .. L("HelpWheel")) end
	end
	for strFrame, strKey in pairs(ktAuraLabels) do
		local frame = self["wnd" .. strFrame]
		local label = frame and frame:FindChild("Label")
		if label then label:SetText(L(strKey)) end
	end
	local picker = self.wndFontPicker
	if picker then
		picker:FindChild("Title"):SetText(L(self.strFontGroup == "Number" and "PickerNumber" or "PickerName"))
		local search = picker:FindChild("Search")
		if search then pcall(search.SetPrompt, search, L("PickerSearch")) end
	end
	self:UpdateLangButton()
end

function NexUnitFrames:UpdateLangButton()
	local btn = self.wndOptions and self.wndOptions:FindChild("LangButton")
	if not btn then return end
	local str = self.tSettings.strLang == "auto" and L("LangAuto") or string.upper(self.tSettings.strLang)
	btn:SetText(L("LangLabel", str))
end

-- Relabels everything after a language change.
function NexUnitFrames:Relabel()
	self:ApplyTexts()
	if self.wndOptions then self:UpdateOptions() end
	if self.wndFontPicker and self.wndFontPicker:IsShown() then
		self:FillFontList(self.wndFontPicker:FindChild("Search"):GetText())
	end
	if self.wndPlayer then self:OnUpdate() end
end

function NexUnitFrames:SetLanguageSetting(str)
	if str ~= "auto" and not Locale.tStrings[str] then return end
	self.tSettings.strLang = str
	self:ApplyLanguageSetting()
	self:Relabel()
end

-- Button in the options window: auto -> de -> en -> fr -> auto
local ktLangOrder = { "auto", "de", "en", "fr" }
function NexUnitFrames:OnLangToggle()
	local nIdx = 1
	for i, str in ipairs(ktLangOrder) do
		if str == self.tSettings.strLang then nIdx = i end
	end
	self:SetLanguageSetting(ktLangOrder[nIdx % #ktLangOrder + 1])
end

function NexUnitFrames:ToggleOptions()
	if self.wndOptions:IsShown() then self.wndOptions:Close() else self:UpdateOptions(); self.wndOptions:Invoke() end
end

function NexUnitFrames:UpdateOptions()
	local w = self.wndOptions
	w:FindChild("PlayerCheck"):SetCheck(self.tSettings.bPlayer)
	w:FindChild("TargetCheck"):SetCheck(self.tSettings.bTarget)
	w:FindChild("ToTCheck"):SetCheck(self.tSettings.bTargetOfTarget)
	local slider = w:FindChild("ScaleSlider")
	if slider then
		slider:SetMinMax(knMinScale * 100, knMaxScale * 100, 5)
		slider:SetValue(math.floor(self.tSettings.nScale * 100 + 0.5))
	end
	self:UpdateScaleLabel()
	self:UpdateFontButtons()
	if w:FindChild("PlayerAurasCheck") then w:FindChild("PlayerAurasCheck"):SetCheck(self.tSettings.bPlayerAuras) end
	if w:FindChild("TargetAurasCheck") then w:FindChild("TargetAurasCheck"):SetCheck(self.tSettings.bTargetAuras) end
	w:FindChild("PlayerCastCheck"):SetCheck(self.tSettings.bPlayerCast)
	w:FindChild("TargetCastCheck"):SetCheck(self.tSettings.bTargetCast)
	w:FindChild("ResourceCheck"):SetCheck(self.tSettings.bResource)
	w:FindChild("LockButton"):SetText(L(self.tSettings.bLocked and "FramesUnlocked" or "FramesLocked"))
end

function NexUnitFrames:ApplySettings()
	local shown = { Player = self.tSettings.bPlayer, Target = self.tSettings.bTarget, ToT = self.tSettings.bTargetOfTarget,
		PlayerCast = self.tSettings.bPlayerCast, TargetCast = self.tSettings.bTargetCast, Resource = self.tSettings.bResource }
	for name, enabled in pairs(shown) do
		local wnd = self["wnd" .. name]
		if wnd and not enabled then wnd:Show(false, true) end
	end
	for _, name in ipairs(ktFrameNames) do
		local frame = self["wnd" .. name]
		if frame then
			frame:SetStyle("Moveable", not self.tSettings.bLocked)
			frame:SetStyle("RequireMetaKeyToMove", self.tSettings.bLocked)
			if frame.SetScale then frame:SetScale(self:GetFrameScale(name)) end
		end
	end
	-- Aura rows are invisible until they hold an icon, so show where they are while unlocked.
	for _, name in ipairs({ "PlayerBuffs", "PlayerDebuffs", "TargetBuffs", "TargetDebuffs" }) do
		local frame = self["wnd" .. name]
		if frame then
			for _, child in ipairs({ "Backdrop", "Stripe", "Label" }) do
				local wnd = frame:FindChild(child)
				if wnd then wnd:Show(not self.tSettings.bLocked, true) end
			end
			frame:SetStyle("IgnoreMouse", self.tSettings.bLocked)
		end
	end
	if self.wndPlayer then self:OnUpdate() end
end

function NexUnitFrames:OnOptionChanged(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local keys = {
		PlayerCheck = "bPlayer", TargetCheck = "bTarget", ToTCheck = "bTargetOfTarget",
		PlayerCastCheck = "bPlayerCast", TargetCastCheck = "bTargetCast", ResourceCheck = "bResource",
		PlayerAurasCheck = "bPlayerAuras", TargetAurasCheck = "bTargetAuras",
	}
	local key = keys[wndControl:GetName()]
	if key then self.tSettings[key] = wndControl:IsChecked(); self:OnUpdate() end
end

-- Scale of all frames, cast bars and aura rows together (50 % to 200 %).
function NexUnitFrames:SetScale(nScale)
	nScale = tonumber(nScale) or 1
	nScale = math.max(knMinScale, math.min(knMaxScale, nScale))
	self.tSettings.nScale = math.floor(nScale * 100 + 0.5) / 100
	self:ApplySettings()
	self:UpdateScaleLabel()
end

function NexUnitFrames:GetFrameScale(name)
	local own = type(self.tSettings.tScales) == "table" and tonumber(self.tSettings.tScales[name]) or 1
	return self.tSettings.nScale * own
end

-- Ctrl + mouse wheel over a frame changes the size of that frame only.
function NexUnitFrames:OnFrameMouseWheel(wndHandler, wndControl, nX, nY, fScrollAmount)
	if not (Apollo.IsControlKeyDown and Apollo.IsControlKeyDown()) then return false end
	local strName
	for _, name in ipairs(ktFrameNames) do
		if self["wnd" .. name] == wndHandler then strName = name; break end
	end
	if not strName then return false end
	if type(self.tSettings.tScales) ~= "table" then self.tSettings.tScales = {} end
	local own = tonumber(self.tSettings.tScales[strName]) or 1
	local step = (tonumber(fScrollAmount) or 0) > 0 and knWheelStep or -knWheelStep
	own = math.max(knMinScale, math.min(knMaxScale, own + step))
	own = math.floor(own * 100 + 0.5) / 100
	self.tSettings.tScales[strName] = (own ~= 1) and own or nil
	wndHandler:SetScale(self:GetFrameScale(strName))
	return true
end

function NexUnitFrames:UpdateScaleLabel()
	local label = self.wndOptions and self.wndOptions:FindChild("ScaleLabel")
	if label then label:SetText(L("Scale", math.floor(self.tSettings.nScale * 100 + 0.5))) end
end

function NexUnitFrames:OnScaleChanged(wndHandler, wndControl, fNewValue)
	if wndHandler ~= wndControl then return end
	self:SetScale((tonumber(fNewValue) or 100) / 100)
end

-----------------------------------------------------------------------------------------------
-- Fonts: every font of the client can be picked for names and for numbers.
-----------------------------------------------------------------------------------------------
function NexUnitFrames:ApplyFonts()
	for strGroup, tFields in pairs(ktFontFields) do
		local strChosen = self.tSettings["str" .. strGroup .. "Font"]
		for _, row in ipairs(tFields) do
			local frame = self["wnd" .. row[1]]
			local wnd = frame and frame:FindChild(row[2])
			if wnd then wnd:SetFont(strChosen or row[3]) end
		end
	end
end

function NexUnitFrames:UpdateFontButtons()
	local w = self.wndOptions
	if not w then return end
	for _, strGroup in ipairs({ "Name", "Number" }) do
		local btn = w:FindChild(strGroup .. "FontButton")
		if btn then btn:SetText(L(strGroup .. "Font", self.tSettings["str" .. strGroup .. "Font"] or L("FontDefault"))) end
	end
end

-- All client fonts as { strName, nSize }, sorted by name, without duplicates.
function NexUnitFrames:GetFontList()
	if self.tFontList then return self.tFontList end
	local list, seen = {}, {}
	local ok, fonts = pcall(function() return Apollo.GetGameFonts() end)
	if ok and type(fonts) == "table" then
		for _, font in pairs(fonts) do
			local name = type(font) == "table" and font.name or nil
			if type(name) == "string" and name ~= "" and not seen[name] then
				seen[name] = true
				list[#list + 1] = { name, tonumber(font.size) or 0 }
			end
		end
	end
	if #list == 0 then
		for _, name in ipairs(ktFallbackFonts) do list[#list + 1] = { name, 0 } end
	end
	table.sort(list, function(a, b) return a[1]:lower() < b[1]:lower() end)
	self.tFontList = list
	return list
end

function NexUnitFrames:OnOpenFontPicker(wndHandler, wndControl)
	if not self.wndFontPicker then return end
	self.strFontGroup = (wndControl:GetName() == "NumberFontButton") and "Number" or "Name"
	self.wndFontPicker:FindChild("Title"):SetText(L(self.strFontGroup == "Number" and "PickerNumber" or "PickerName"))
	self.wndFontPicker:FindChild("Search"):SetText("")
	self:FillFontList("")
	self.wndFontPicker:Invoke()
end

function NexUnitFrames:FillFontList(strFilter)
	local list = self.wndFontPicker:FindChild("List")
	list:DestroyChildren()
	strFilter = (strFilter or ""):lower()
	local strSample = self.strFontGroup == "Number" and "12,345 / 20,000" or "Wrathbone - 50"
	local strCurrent = self.tSettings["str" .. self.strFontGroup .. "Font"]
	local nShown = 0
	local function AddRow(strFont, strLabel, nSize)
		local row = Apollo.LoadForm(self.xmlDoc, "NexUF_FontRow", list, self)
		if not row then return end
		row:SetData(strFont or false)
		local bCurrent = (strFont or false) == (strCurrent or false)
		row:SetText((bCurrent and " >  " or "    ") .. strLabel)
		if strFont then row:SetFont(strFont) end
		-- Big fonts get taller rows so the preview fits.
		local nHeight = math.max(34, math.min(96, (nSize or 0) + 18))
		row:SetAnchorOffsets(0, 0, 0, nHeight)
		nShown = nShown + 1
	end
	if strFilter == "" then AddRow(nil, L("PickerDefault"), 0) end
	for _, font in ipairs(self:GetFontList()) do
		if strFilter == "" or font[1]:lower():find(strFilter, 1, true) then
			AddRow(font[1], font[1] .. "   " .. strSample, font[2])
		end
	end
	list:ArrangeChildrenVert(0)
	self.wndFontPicker:FindChild("Count"):SetText(L("FontCount", #self:GetFontList()))
end

function NexUnitFrames:OnFontSearchChanged(wndHandler, wndControl, strText)
	self:FillFontList(strText or wndControl:GetText())
end

function NexUnitFrames:OnFontRowPicked(wndHandler, wndControl)
	local font = wndControl:GetData()
	self.tSettings["str" .. (self.strFontGroup or "Name") .. "Font"] = font or nil
	self:ApplyFonts()
	self:UpdateFontButtons()
	self:FillFontList(self.wndFontPicker:FindChild("Search"):GetText())
end

function NexUnitFrames:OnCloseFontPicker()
	if self.wndFontPicker then self.wndFontPicker:Close() end
end

function NexUnitFrames:OnLockToggle()
	self.tSettings.bLocked = not self.tSettings.bLocked
	self:ApplySettings()
	self:UpdateOptions()
	self:Print(L(self.tSettings.bLocked and "PrLocked" or "PrUnlocked"))
end

function NexUnitFrames:OnCloseOptions()
	self.wndOptions:Close()
	self:OnCloseFontPicker()
end

function NexUnitFrames:OnSlashCommand(_, arg)
	local command = string.lower(arg or "")
	local strLangArg = command:match("^lang%s*(%a*)$") or command:match("^sprache%s*(%a*)$") or command:match("^langue%s*(%a*)$")
	if strLangArg then
		if strLangArg == "" then
			-- no argument: just show the current language
		elseif strLangArg == "auto" or Locale.tStrings[strLangArg] then
			self:SetLanguageSetting(strLangArg)
		else
			self:Print(L("PrLangUsage"))
			return
		end
		local strSetting = self.tSettings.strLang
		self:Print(L("PrLang", strSetting == "auto" and ("auto → " .. strLang) or strLang))
	elseif command == "lock" then
		self.tSettings.bLocked = true; self:ApplySettings(); self:Print(L("PrLocked"))
	elseif command == "unlock" then
		self.tSettings.bLocked = false; self:ApplySettings(); self:Print(L("PrUnlocked"))
	elseif command == "scale reset" then
		self.tSettings.tScales = {}; self:ApplySettings(); self:Print(L("PrScalesReset"))
	elseif command:match("^scale") then
		local value = tonumber(command:match("^scale%s+(%d+)"))
		if value then
			self:SetScale(value / 100)
			self:Print(L("PrScale", math.floor(self.tSettings.nScale * 100 + 0.5)))
		else
			self:Print(L("PrScaleUsage"))
		end
	elseif command == "fonts" or command == "fonts numbers" then
		self:UpdateOptions(); self.wndOptions:Invoke()
		self:OnOpenFontPicker(nil, self.wndOptions:FindChild(command == "fonts" and "NameFontButton" or "NumberFontButton"))
	elseif command == "fonts reset" then
		self.tSettings.strNameFont, self.tSettings.strNumberFont = nil, nil
		self:ApplyFonts(); self:UpdateFontButtons(); self:Print(L("PrFontsReset"))
	elseif command == "reset" then
		self.tSettings.tAnchors = {}; self.tSettings.tScales = {}
		self:ResetPositions(); self:ApplySettings(); self:Print(L("PrReset"))
	else self:ToggleOptions() end
end

function NexUnitFrames:ResetPositions()
	local defaults = {
		{ self.wndPlayer, 38, -174, 358, -94 }, { self.wndTarget, -358, -174, -38, -94 },
		{ self.wndToT, -584, -174, -366, -127 }, { self.wndPlayerCast, 38, -206, 358, -178 },
		{ self.wndTargetCast, -358, -206, -38, -178 }, { self.wndResource, 38, -98, 358, -54 },
		{ self.wndPlayerDebuffs, 38, -274, 358, -210 }, { self.wndPlayerBuffs, 38, -342, 358, -278 },
		{ self.wndTargetDebuffs, -358, -274, -38, -210 }, { self.wndTargetBuffs, -358, -342, -38, -278 },
	}
	for _, row in ipairs(defaults) do row[1]:SetAnchorOffsets(row[2], row[3], row[4], row[5]) end
end

function NexUnitFrames:RestoreAnchors()
	for _, name in ipairs(ktFrameNames) do
		local offsets = self.tSettings.tAnchors[name]
		if offsets and self["wnd" .. name] then self["wnd" .. name]:SetAnchorOffsets(unpack(offsets)) end
	end
end

function NexUnitFrames:OnSave(level)
	if level ~= GameLib.CodeEnumAddonSaveLevel.Account then return nil end
	if self.wndPlayer then
		for _, name in ipairs(ktFrameNames) do
			if self["wnd" .. name] then self.tSettings.tAnchors[name] = { self["wnd" .. name]:GetAnchorOffsets() } end
		end
	end
	self.tSettings.nVersion = 2
	return self.tSettings
end

function NexUnitFrames:OnRestore(level, data)
	if level ~= GameLib.CodeEnumAddonSaveLevel.Account then return end
	if type(data) == "table" then
		self.tSettings = data
		for key, value in pairs(ktDefaults) do
			if self.tSettings[key] == nil then self.tSettings[key] = value end
		end
		-- old saves have no language; junk falls back to "auto"
		local strSaved = self.tSettings.strLang
		if strSaved ~= "auto" and not (type(strSaved) == "string" and Locale.tStrings[strSaved]) then
			self.tSettings.strLang = "auto"
		end
		self:ApplyLanguageSetting()
		if self.wndOptions then self:Relabel() end
		if (tonumber(data.nVersion) or 1) < 2 and type(self.tSettings.tAnchors) == "table" then
			-- 1.2.0 moved the cast bars (taller, with spell names) and the target of target frame
			-- (next to the target, the old place now holds the aura rows).
			for _, name in ipairs({ "ToT", "PlayerCast", "TargetCast" }) do self.tSettings.tAnchors[name] = nil end
		end
	end
end

function NexUnitFrames:Print(message)
	ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, "NexUnitFrames: " .. message, "")
end

local NexUnitFramesInst = NexUnitFrames
NexUnitFramesInst:Init()
