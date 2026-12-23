-- Scenarios for the NexAlert smoke test. Runs after smoke_mock.lua and NexAlert.lua.
local A = ADDON
check(A ~= nil, "addon registered")
A:OnLoad()
A[DOC_CB.fn](A)
for _, ev in ipairs({ "UnitEnteredCombat", "CombatLogDamage", "ChatMessage", "Group_Invited",
		"MatchingGameReady", "MatchingRoleCheckStarted", "Group_ReadyCheck" }) do
	check(EVENTS[ev] ~= nil, "event registered: " .. ev)
end
check(SLASH.nalert ~= nil, "slash /nalert")
check(A.wndBanner.stratum == "FixedHudStratumHigh", "banner on HUD stratum")
check(not A.wndBanner:IsShown(), "banner hidden at start")
local wndText = A.wndBanner:FindChild("Text")

-- 1 attack: entering combat flashes, no banner by default
fire("UnitEnteredCombat", PLAYER, true)
check(ALERTS == 1, "combat start flashes")
check(not A.wndBanner:IsShown(), "no banner for attack by default")
fire("UnitEnteredCombat", MOB, true)
fire("UnitEnteredCombat", PLAYER, false)
check(ALERTS == 1, "other unit / leaving combat do nothing")
fire("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, nDamageAmount = 50 })
check(ALERTS == 1, "damage inside cooldown does nothing")
CLOCK = CLOCK + 21
fire("CombatLogDamage", { unitCaster = PLAYER, unitTarget = PLAYER })
fire("CombatLogDamage", { unitCaster = PET, unitCasterOwner = PLAYER, unitTarget = PLAYER })
fire("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB })
check(ALERTS == 1, "own damage / own pet / damage on others do nothing")
fire("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER })
check(ALERTS == 2, "damage from a mob after cooldown flashes")

-- 2 whisper
fire("ChatMessage", channel(ChatSystemLib.ChatChannel_Say), { strSender = "Bob" })
fire("ChatMessage", channel(ChatSystemLib.ChatChannel_Whisper), { strSender = "Ich", bSelf = true })
check(ALERTS == 2, "say and own whisper do nothing")
fire("ChatMessage", channel(ChatSystemLib.ChatChannel_Whisper), { strSender = "Bob" })
check(ALERTS == 3, "whisper flashes")
check(A.wndBanner:IsShown() and wndText.text == "FLÜSTERN VON Bob", "whisper banner text: " .. tostring(wndText.text))
check(A.wndBanner:FindChild("Accent").bg == "ffd65cff", "whisper banner colour")
CLOCK = CLOCK + 3
fire("ChatMessage", channel(ChatSystemLib.ChatChannel_AccountWhisper), { strSender = "Alice" })
check(ALERTS == 4 and wndText.text == "FLÜSTERN VON Alice", "account whisper")

-- 3 group invite, queue pop, role check, ready check
fire("Group_Invited", "Carol")
check(ALERTS == 5 and wndText.text == "GRUPPENEINLADUNG VON Carol", "group invite: " .. tostring(wndText.text))
fire("MatchingGameReady", false)
check(ALERTS == 6 and wndText.text:find("BEREIT") ~= nil, "queue pop")
fire("MatchingRoleCheckStarted", true)
check(ALERTS == 6, "role check right after queue pop is inside cooldown")
CLOCK = CLOCK + 3
fire("MatchingRoleCheckStarted", true)
check(ALERTS == 7 and wndText.text:find("ROLLENCHECK") ~= nil, "role check")
fire("Group_ReadyCheck", 0, "los gehts")
check(ALERTS == 8 and wndText.text == "BEREITSCHAFTSCHECK: los gehts", "ready check with message")

-- 4 banner pulses and goes away by itself
local nGlowBefore = A.wndBanner:FindChild("Glow").bg
local timerPulse = A.timerPulse
for i = 1, 20 do tick(timerPulse) end
check(A.wndBanner:FindChild("Glow").bg ~= nGlowBefore, "glow pulses")
check(A.wndBanner:IsShown(), "banner still up after 1 s")
for i = 1, 200 do tick(timerPulse) end
check(not A.wndBanner:IsShown() and not timerPulse.running, "banner gone after 8 s, timer stopped")
fire("Group_Invited", "Dan")
A:OnBannerClick()
check(not A.wndBanner:IsShown(), "click closes banner")

-- 5 options window
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "")
local wndO = A.wndOptions
check(wndO ~= nil and wndO:IsShown(), "options open")
local rows = wndO:FindChild("TriggerList"):GetChildren()
check(#rows == 5, "five trigger rows")
check(rows[2]:FindChild("Name").text == "Flüstern" and rows[2]:FindChild("FlashCheck"):IsChecked(), "whisper row checked")
check(not rows[1]:FindChild("BannerCheck"):IsChecked(), "attack banner unchecked")
rows[2]:FindChild("FlashCheck"):Click(A)
check(A.tSettings.tFlash.whisper == false, "uncheck whisper flash")
CLOCK = CLOCK + 3
local n = ALERTS
fire("ChatMessage", channel(ChatSystemLib.ChatChannel_Whisper), { strSender = "Bob" })
check(ALERTS == n and A.wndBanner:IsShown(), "whisper: banner only, no flash")
rows[1]:FindChild("BannerCheck"):Click(A)
check(A.tSettings.tBanner.attack == true, "attack banner on")
wndO:FindChild("MasterCheck"):Click(A)
check(A.tSettings.bEnabled == false and rows[1].opacity < 1, "master off dims rows")
CLOCK = CLOCK + 30
fire("Group_Invited", "Eve")
check(ALERTS == n, "master off: nothing")
wndO:FindChild("MasterCheck"):Click(A)
A:OnOptionsClose()
check(not wndO:IsShown(), "options close")

-- 6 save / restore
local tSave = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
check(A:OnSave(GameLib.CodeEnumAddonSaveLevel.Character) == nil, "nothing saved per character")
A.tSettings = A:DefaultSettings()
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, tSave)
check(A.tSettings.tFlash.whisper == false and A.tSettings.tBanner.attack == true and A.tSettings.bEnabled, "restore round trip")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { tSettings = { tFlash = "kaputt", bEnabled = "ja" } })
check(A.tSettings.tFlash.group == true and A.tSettings.bEnabled == false, "broken save data falls back")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, "kaputt")
A.tSettings.bEnabled = true

-- 7 slash commands and test alarm
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "aus")
check(A.tSettings.bEnabled == false, "/nalert aus")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "test")
n = ALERTS
tick(A.timerTest)
check(ALERTS == n + 1 and wndText.text:find("TEST") ~= nil, "test alarm flashes even when off")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "an")
check(A.tSettings.bEnabled == true, "/nalert an")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "quatsch")
check(PRINTED[#PRINTED]:find("/nalert test") ~= nil, "help text")

-- 8 client without the function
A.bHasApi = false
CLOCK = CLOCK + 30
local ok = pcall(fire, "Group_Invited", "Fay")
check(ok and A.wndBanner:IsShown(), "no AlertAppWindow: banner still works")
Apollo.AlertAppWindow = function() error("boom") end
A.bHasApi = true
CLOCK = CLOCK + 30
ok = pcall(fire, "Group_Invited", "Gus")
check(ok, "error inside AlertAppWindow is caught")

-- 9 languages: detection, key equality en/de/fr, override command, options button
local function keys(t) local r = {} for k in pairs(t) do r[#r + 1] = k end table.sort(r) return r end
local tS = A.GetStrings and A:GetStrings() or nil
check(tS ~= nil and tS.en and tS.de and tS.fr, "string tables en/de/fr present")
local kEn = table.concat(keys(tS.en), ",")
check(table.concat(keys(tS.de), ",") == kEn, "de keys equal en keys")
check(table.concat(keys(tS.fr), ",") == kEn, "fr keys equal en keys")
for k, v in pairs(tS.en) do
	local nEn = select(2, v:gsub("%%[ds]", ""))
	check(select(2, tS.fr[k]:gsub("%%[ds]", "")) == nEn, "fr placeholders: " .. k)
	check(select(2, tS.de[k]:gsub("%%[ds]", "")) == nEn, "de placeholders: " .. k)
end
local function fresh(nId)
	LANGID = nId
	local o = A:new()
	o.xmlDoc = { IsLoaded = function() return true end }
	return o
end
local oFr = fresh(3); oFr:ApplyLanguageSetting()
check(oFr.strLang == "fr", "languageId 3 -> fr")
local oEn = fresh(1); oEn:ApplyLanguageSetting()
check(oEn.strLang == "en", "languageId 1 -> en")
check(fresh(2).strLang == "en", "new instance default en before detection")
local oDe = fresh(2); oDe:ApplyLanguageSetting()
check(oDe.strLang == "de", "languageId 2 -> de")
LANGID = 3
oDe.strLangSetting = "auto"; oDe:ApplyLanguageSetting()
check(oDe.strLang == "fr", "auto follows client")
oDe.strLangSetting = "en"; oDe:ApplyLanguageSetting()
check(oDe.strLang == "en", "fixed setting beats client")
check(A:L("bnGroup") ~= nil, "L works")

-- override command on the real instance (client is German)
LANGID = 2
A.strLangSetting = "auto"; A:ApplyLanguageSetting()
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "lang")
check(PRINTED[#PRINTED - 1]:find("Sprache") ~= nil, "/nalert lang shows current language")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "")
local wndO2 = A.wndOptions
check(wndO2:FindChild("BtnLang").text:find("Auto") ~= nil, "lang button shows auto")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "lang fr")
check(A.strLangSetting == "fr" and A.strLang == "fr", "/nalert lang fr")
check(not wndO2.valid and A.wndOptions ~= wndO2 and A.wndOptions:IsShown(), "options rebuilt right away")
check(A.wndOptions:FindChild("HeadBanner").text == "Bannière", "options window now French")
check(A.wndOptions:FindChild("TriggerList"):GetChildren()[2]:FindChild("Name").text == "Chuchotement", "rows French")
CLOCK = CLOCK + 30
fire("Group_Invited", "Hal")
check(wndText.text == "INVITATION DE GROUPE DE Hal", "banner French: " .. tostring(wndText.text))
check(A.wndBanner:FindChild("Sub").text:find("Cliquez") ~= nil, "banner hint French")
local tSave2 = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
check(tSave2.strLang == "fr", "language saved")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "lang xx")
check(A.strLangSetting == "fr" and PRINTED[#PRINTED]:find("/nalert lang") ~= nil, "unknown language rejected")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "lang en")
check(A.strLang == "en" and A.wndOptions:FindChild("HeadBanner").text == "Banner", "/nalert lang en")
-- button cycles en -> fr -> auto -> de
A:OnLangButton()
check(A.strLangSetting == "fr", "button: en -> fr")
A:OnLangButton()
check(A.strLangSetting == "auto" and A.strLang == "de", "button: fr -> auto (client German)")
A:OnLangButton()
check(A.strLangSetting == "de", "button: auto -> de")
-- restore: old save without language stays auto, new save restores
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { nVersion = 1, tSettings = A:DefaultSettings() })
check(A.strLangSetting == "de", "old save keeps current language setting")
A.strLangSetting = "auto"
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, tSave2)
check(A.strLangSetting == "fr" and A.strLang == "fr", "restore language")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strLang = "xx", tSettings = {} })
check(A.strLangSetting == "fr", "invalid saved language ignored")
SLASH.nalert.obj[SLASH.nalert.fn](SLASH.nalert.obj, "nalert", "lang de")
check(A.strLang == "de" and A.wndOptions:FindChild("HeadBanner").text == "Banner", "back to German")
