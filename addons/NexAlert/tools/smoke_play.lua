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
