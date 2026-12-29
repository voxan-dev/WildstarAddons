-- Plays a short group fight against the mocked client (tools/smoke_mock.lua) and checks NexMeter.
ADDON:OnLoad()
PENDING_DOC.obj[PENDING_DOC.fn](PENDING_DOC.obj)
FIRE("InterfaceMenuListHasLoaded")

local C = GameLib.CodeEnumClass
PLAYER = UNIT("Ilyra", C.Esper, { me = true })
local tank = UNIT("Kael", C.Warrior, { group = true })
local medic = UNIT("Mira", C.Medic, { group = true })
local slinger = UNIT("Orrin", C.Spellslinger, { group = true })
local stalker = UNIT("Vexa", C.Stalker, { group = true })
local pet = UNIT("Bruiser Bot", nil, { char = false })
local boss = UNIT("Invulnotron", nil, { char = false })
boss.maxhp, boss.hp = 2000000, 2000000
local add = UNIT("Repair Drone", nil, { char = false })
GROUP = { PLAYER, tank, medic, slinger, stalker }
local W1, W2 = ADDON.tWindows[1].wnd, ADDON.tWindows[2].wnd

local function dmg(src, tgt, spell, amount, crit, extra)
  local t = { unitCaster = src, unitTarget = tgt, splCallingSpell = SPELL(spell), nDamageAmount = amount,
    nShield = 0, nAbsorption = 0, nOverkill = 0, eCombatResult = crit and 1 or 0 }
  for k, v in pairs(extra or {}) do t[k] = v end
  FIRE("CombatLogDamage", t)
end
local function heal(src, tgt, spell, amount, over)
  FIRE("CombatLogHeal", { unitCaster = src, unitTarget = tgt, splCallingSpell = SPELL(spell), nHealAmount = amount, nOverheal = over or 0, eCombatResult = 0 })
end

-- before any fight: meter says "no data", threat window hidden (auto-hide, not in combat)
TICK(0.5)
CHECK(W1:IsShown(), "meter window shown")
CHECK(W1:FindChild("FooterLeft").text == "Noch keine Daten", "empty footer: " .. tostring(W1:FindChild("FooterLeft").text))
CHECK(not W2:IsShown(), "threat window hidden out of combat")

-- a heal out of combat does not start a fight
heal(medic, tank, "Emission", 500)
CHECK(ADDON.tCurrent == nil, "heal alone starts no fight")

-- lifesteal out of combat does not start a fight either
FIRE("CombatLogLifeSteal", { unitCaster = PLAYER, nHealthStolen = 100, nAbsorption = 0 })
CHECK(ADDON.tCurrent == nil, "lifesteal alone starts no fight")

-- fight 1, 20 seconds
for _, u in ipairs(GROUP) do u.combat = true end
TARGET = boss
for s = 1, 20 do
  dmg(stalker, boss, "Punish", 11000, s % 3 == 0)
  dmg(PLAYER, boss, "Mind Burst", 6000, s % 2 == 0, { nShield = 1000, nAbsorption = 500 })
  dmg(PLAYER, boss, "Telekinetic Strike", 2000)
  dmg(slinger, boss, "Charged Shot", 5000)
  dmg(tank, boss, "Rampage", 3000)
  dmg(pet, boss, "Bot Slam", 1500, false, { unitCasterOwner = tank })
  dmg(boss, tank, "Overload", 4000)
  dmg(add, PLAYER, "Zap", 800)
  dmg(PLAYER, PLAYER, "Self Hit", 999) -- inside the group: ignored
  heal(medic, tank, "Emission", 3500, 200)
  heal(medic, medic, "Rejuvenator", 900)
  if s == 20 then
    -- lifesteal: healing up to the missing health, the rest is overheal; enemies are ignored
    stalker.maxhp, stalker.hp = 10000, 9900
    FIRE("CombatLogLifeSteal", { unitCaster = stalker, nHealthStolen = 80, nAbsorption = 0 })
    FIRE("CombatLogLifeSteal", { unitCaster = stalker, nHealthStolen = 250, nAbsorption = 0 })
    stalker.hp = 10000
    FIRE("CombatLogLifeSteal", { unitCaster = stalker, nHealthStolen = 70, nAbsorption = 0 })
    FIRE("CombatLogLifeSteal", { unitCaster = boss, nHealthStolen = 500, nAbsorption = 0 })
  end
  boss.hp = boss.hp - (11000 + 9500 + 5000 + 3000 + 1500)
  TICK(1)
end
FIRE("TargetThreatListUpdated", tank, 412000, PLAYER, 375000, stalker, 272000, slinger, 165000)
TICK(0.5)

local f = ADDON.tCurrent
CHECK(f ~= nil, "fight running")
CHECK(f.tActors["Ilyra"].damage == 20 * (6000 + 1000 + 500 + 2000), "own damage incl. shield+absorb: " .. f.tActors["Ilyra"].damage)
CHECK(f.tActors["Kael"].damage == 20 * (3000 + 1500), "pet damage counted for owner: " .. f.tActors["Kael"].damage)
CHECK(f.tActors["Bruiser Bot"] == nil, "pet has no own row")
CHECK(f.tActors["Kael"].taken == 20 * 4000, "damage taken")
CHECK(f.tActors["Ilyra"].taken == 20 * 800, "own damage taken (self hit ignored)")
CHECK(f.tActors["Mira"].heal == 20 * 4400 and f.tActors["Mira"].overheal == 20 * 200, "healing + overheal")
CHECK(f.tActors["Vexa"].tSpells.damage["Punish"].nCrits == 6, "crit count")

-- lifesteal of second 20
CHECK(f.tActors["Vexa"].heal == 180 and f.tActors["Vexa"].overheal == 220,
  "lifesteal heal/overheal: " .. f.tActors["Vexa"].heal .. "/" .. f.tActors["Vexa"].overheal)
CHECK(f.tActors["Vexa"].tSpells.heal["Lebensraub"].nHits == 3, "lifesteal has its own line")
CHECK(f.tActors["Vexa"].damage == 20 * 11000, "lifesteal is no damage")
CHECK(f.tActors["Invulnotron"] == nil, "enemy lifesteal ignored")

-- meter rows: Vexa first, own row marked
local r1 = ADDON.tWindows[1].tRows[1]
CHECK(r1:FindChild("Name").text == "1. Vexa", "top row: " .. tostring(r1:FindChild("Name").text))
local bMeMarked = false
for _, row in ipairs(ADDON.tWindows[1].tRows) do
  if row.shown and row:FindChild("Name").text:find("Ilyra") then bMeMarked = row:FindChild("LineTop").shown end
end
CHECK(bMeMarked, "own row outlined")
CHECK(r1:FindChild("Bar").ap[3] == 1, "top bar full width")
CHECK(r1:FindChild("Bar").bg == "c7a66cff", "stalker colour: " .. tostring(r1:FindChild("Bar").bg))

-- threat window: visible, warning for me at 91 %
CHECK(W2:IsShown(), "threat window shown in combat")
CHECK(W2:FindChild("Segment").text == "· Invulnotron", "threat target: " .. tostring(W2:FindChild("Segment").text))
CHECK(W2:FindChild("FooterLeft").text == "Achtung: 91 % der Aggro", "threat warning: " .. tostring(W2:FindChild("FooterLeft").text))
-- threat window shows the rope by default: tank dot at 100 %, mine at 91 % with a ring
local C2 = ADDON.tWindows[2].tCanvas
CHECK(C2.wnd:IsShown(), "rope canvas shown")
local dKael, dMe = C2.tDots["t:Kael"], C2.tDots["t:Ilyra"]
CHECK(dKael and dMe and dKael.wnd:IsShown(), "rope dots")
local nW2 = C2.wnd:GetWidth()
local function ropeX(f) return 14 + (nW2 - 28) * f / 1.1 end
CHECK(math.abs(dKael.nTargetX - ropeX(1)) < 0.01, "tank at 100 %: " .. dKael.nTargetX)
CHECK(math.abs(dMe.nTargetX - ropeX(375 / 412)) < 0.01, "me at 91 %")
CHECK(dMe.wnd:FindChild("Ring").shown and not dKael.wnd:FindChild("Ring").shown, "ring only on me")
CHECK(dKael.wnd:FindChild("Label").text == "KA", "initials")
CHECK(math.abs(dMe.nTargetX - dKael.nTargetX) >= 16 or dMe.nTargetY ~= dKael.nTargetY, "dots do not overlap")
FIRE("TargetThreatListUpdated", tank, 412000, PLAYER, 405000)
TICK(0.5)
CHECK(dMe.nTargetY ~= dKael.nTargetY, "close dots lift apart")
-- list view of threat still available
ADDON:OnViewClick(W2:FindChild("BtnView"), W2:FindChild("BtnView"))
CHECK(not C2.wnd:IsShown() and ADDON.tWindows[2].tRows[2]:FindChild("Value").aml:find("ffff6b5e") ~= nil, "threat list view, own value red")
ADDON:OnViewClick(W2:FindChild("BtnView"), W2:FindChild("BtnView"))
CHECK(C2.wnd:IsShown(), "back to rope")
-- a new threat list: the dot glides instead of jumping
FIRE("TargetThreatListUpdated", tank, 412000, PLAYER, 200000, stalker, 272000, slinger, 165000)
TICK(0.5)
local nFrom = dMe.nX
ADDON:OnGlideTimer()
CHECK(dMe.nX < nFrom and dMe.nX > dMe.nTargetX, "dot glides: " .. nFrom .. " -> " .. dMe.nX .. " (target " .. dMe.nTargetX .. ")")
for _ = 1, 60 do ADDON:OnGlideTimer() end
CHECK(math.abs(dMe.nX - dMe.nTargetX) < 1, "dot arrives")
FIRE("TargetThreatListUpdated", tank, 412000, PLAYER, 375000, stalker, 272000, slinger, 165000)

-- damage window: the race view (boss health is the track)
ADDON:OnViewClick(W1:FindChild("BtnView"), W1:FindChild("BtnView"))
local C1 = ADDON.tWindows[1].tCanvas
CHECK(C1.wnd:IsShown(), "race canvas shown")
CHECK(ADDON.tCurrent.strEnemy == "Invulnotron" and ADDON.tCurrent.nBossMax == 2000000, "boss known")
local dV = C1.tDots["r:Vexa"]
local nW1 = C1.wnd:GetWidth()
local nL, nR = 12, nW1 - 44
CHECK(dV and math.abs(dV.nTargetX - (nL + (nR - nL) * (20 * 11000) / 2000000)) < 0.01, "Vexa position = share of boss hp")
CHECK(C1.tDots["r:Kael"] and math.abs(C1.tDots["r:Kael"].nTargetX - (nL + (nR - nL) * (20 * 4500) / 2000000)) < 0.01, "pet damage on owner's lane")
local bFinish = false
for _, w in ipairs(C1.tRects) do
  if w.shown and w.ao[3] - w.ao[1] == 2 and math.abs(w.ao[1] + 1 - (nL + (nR - nL) * 0.3)) <= 1 then bFinish = true end
end
CHECK(bFinish, "finish line at 30 % of the boss gone")
CHECK(W1:FindChild("BtnView").text == "Grafik", "view button names the graphic view")
ADDON:RefreshAll()
for _ = 1, 60 do ADDON:OnGlideTimer() end
PREVIEW_RACE = PREVIEW({ W1, W2 })
ADDON:OnViewClick(W1:FindChild("BtnView"), W1:FindChild("BtnView"))
CHECK(not C1.wnd:IsShown() and ADDON.tWindows[1].tRows[1].shown, "back to list")

-- the window is resized smaller: fewer rows
W1:SetAnchorOffsets(40, 300, 340, 390)
TICK(0.5)
local nShown = 0
for _, row in ipairs(ADDON.tWindows[1].tRows) do if row.shown then nShown = nShown + 1 end end
CHECK(nShown == 2, "rows follow window height: " .. nShown)
W1:SetAnchorOffsets(40, 40, 340, 190)
TICK(0.5)

-- end of combat: 2 s quiet, nobody in combat
for _, u in ipairs(GROUP) do u.combat = false end
TICK(1); TICK(1); TICK(0.5)
CHECK(ADDON.tCurrent == nil and #ADDON.tFights == 1, "fight ended")
CHECK(ADDON.tFights[1].strEnemy == "Invulnotron", "fight named after enemy: " .. tostring(ADDON.tFights[1].strEnemy))
CHECK(W1:FindChild("Segment").text == "· Aktueller Kampf: Invulnotron", "segment label: " .. tostring(W1:FindChild("Segment").text))
CHECK(W1:FindChild("FooterRight").text == "0:19", "duration: " .. tostring(W1:FindChild("FooterRight").text))

-- fight 2 (short), then overall = both
for _, u in ipairs(GROUP) do u.combat = true end
dmg(PLAYER, add, "Mind Burst", 10000)
TICK(5)
for _, u in ipairs(GROUP) do u.combat = false end
TICK(1); TICK(1); TICK(1)
CHECK(#ADDON.tFights == 2, "second fight stored")
CHECK(ADDON.tTotal.tActors["Ilyra"].damage == 20 * 9500 + 10000, "overall sums fights")

-- choice at the arrow: fight and mode; title and subtitle themselves take no clicks
local function menu(n) local b = ADDON.tWindows[n].wnd:FindChild("BtnMenu"); ADDON:OnMenuClick(b, b) end
local function arrow(n) local b = ADDON.tWindows[n].wnd:FindChild("BtnPick"); ADDON:OnPickClick(b, b) end
local function pick(strAction, value)
  for _, row in ipairs(ADDON.tMenuRows) do
    local d = row:GetData()
    if row.shown and d.strAction == strAction and (value == nil or d.value == value) then
      ADDON:OnMenuRowEnter(row, row); ADDON:OnMenuRowExit(row, row); ADDON:OnMenuRowClick(row, row); return true
    end
  end
  return false
end
arrow(1); CHECK(ADDON.wndMenu.ao[1] == W1.ao[1], "choice opens at the left edge")
CHECK(pick("segment", -1) and ADDON.tSettings.tWindows[1].nSegment == -1, "segment overall")
arrow(1); pick("segment", ADDON.tFights[1])
CHECK(W1:FindChild("Segment").text == "· Kampf 1: Repair Drone", "segment fight 1: " .. tostring(W1:FindChild("Segment").text))
arrow(1); pick("segment", ADDON.tFights[2])
CHECK(W1:FindChild("Segment").text == "· Kampf 2: Invulnotron", "segment fight 2")
arrow(1)
local tFirst = table.remove(ADDON.tFights, 1)   -- the numbers move while the list is open
pick("segment", ADDON.tFights[1]); CHECK(ADDON.tSettings.tWindows[1].nSegment == 1, "choice follows the fight, not its number")
table.insert(ADDON.tFights, 1, tFirst); ADDON.tSettings.tWindows[1].nSegment = 2
arrow(1); CHECK(pick("mode", "heal") and W1:FindChild("Title").text == "Heilung", "mode heal")
arrow(1); menu(1); CHECK(ADDON.strMenuKind == "menu" and ADDON.wndMenu:IsShown(), "menu replaces the open choice")
ADDON:CloseMenu()
arrow(2); CHECK(not pick("segment"), "no fights for threat"); ADDON:CloseMenu()
arrow(1); pick("mode", "damage")
CHECK(W1:FindChild("Title").text == "Schaden", "back to damage")
CHECK(W1:FindChild("BtnView").text == "Liste" and W2:FindChild("BtnView").text == "Grafik", "view button names the current view")
ADDON:OnViewClick(W1:FindChild("BtnView"), W1:FindChild("BtnView"))
CHECK(W1:FindChild("BtnView").text == "Grafik" and W1:FindChild("BtnView").tooltip == "Jetzt: Grafik. Klick für: Liste", "view button after the click")
menu(1); pick("view", false); CHECK(ADDON.tSettings.tWindows[1].bGraphic == false, "list from the menu")
local wRow
for _, row in ipairs(ADDON.tWindows[1].tRows) do if row.shown and row:FindChild("Name").text:find("Ilyra") then wRow = row end end
ADDON:OnRowClick(wRow, wRow, 0)
CHECK(W1:FindChild("Title").text == "« Ilyra", "detail title: " .. tostring(W1:FindChild("Title").text))
CHECK(ADDON.tWindows[1].tRows[1]:FindChild("Name").text == "Mind Burst", "top ability")
CHECK(ADDON.tWindows[1].tRows[1].tooltip:find("Treffer 20") ~= nil, "ability tooltip: " .. tostring(ADDON.tWindows[1].tRows[1].tooltip))
PREVIEW_DETAIL = true
SENT = {}
menu(1); pick("report"); CHECK(ADDON.strMenuKind == "report" and ADDON.wndMenu:IsShown(), "report opens the chat list")
for _, row in ipairs(ADDON.tMenuRows) do
  local d = row:GetData()
  if row.shown and d.strAction == "send" and d.value.strKey == "guild" then ADDON:OnMenuRowClick(row, row); break end
end
CHECK(SENT[1] and SENT[1]:find("^/g NexMeter Schaden, Ilyra") ~= nil and SENT[2]:find("Mind Burst") ~= nil, "abilities to the guild: " .. tostring(SENT[1]))
arrow(1); CHECK(pick("back") and W1:FindChild("Title").text == "Schaden", "back to all players")
SENT = {}

-- report into the group chat
ADDON:OnSlashCommand("nm", "melden 3")
CHECK(#SENT == 4 and SENT[1]:sub(1, 3) == "/p ", "report lines: " .. #SENT .. " " .. tostring(SENT[1]))
CHECK(SENT[2]:find("<") == nil, "report has no markup")
SENT = {}
ADDON:Report(5, 2)
CHECK(#SENT > 1 and SENT[1]:find("Bedrohung") ~= nil and SENT[2]:find("<") == nil, "threat report: " .. tostring(SENT[1]))
SENT = {}
do local t = ADDON.tFights; ADDON.tFights = {}; ADDON:Report(5, 1); ADDON.tFights = t end
CHECK(#SENT == 0 and PRINTED:find("Noch keine Daten") ~= nil, "nothing to report")

-- lock, save, restore
ADDON:OnLockClick(W1:FindChild("BtnLock"), W1:FindChild("BtnLock"))
CHECK(W1.styles.Moveable == false and W1.styles.Sizable == false, "locked")
CHECK(W2.styles.Moveable ~= false and not ADDON.tSettings.tWindows[2].bLocked, "the lock only holds its own window")
local tSave = ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Account) == nil, "only character save")
CHECK(tSave.tWindows[1].bLocked == true and tSave.tWindows[2].bLocked == false and tSave.tWindows[1].tOffsets[2] == 40, "save content")
CHECK(tSave.tWindows[2].bGraphic == true and tSave.tWindows[1].bGraphic == false, "view saved")
ADDON:LockAll(false)
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tSave)
CHECK(W1.styles.Moveable == false and W2.styles.Moveable == true, "restore lock")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { bLocked = true })
CHECK(W1.styles.Moveable == false and W2.styles.Moveable == false, "old save locks all windows")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { tWindows = { { strMode = "bogus", tOffsets = { 1 } } } })
CHECK(ADDON.tSettings.tWindows[1].strMode == "damage", "bad save data ignored")

-- target change clears threat, close + /nm shows again, help text, reset
FIRE("TargetUnitChanged", add)
CHECK(#ADDON.tThreat.tList == 0, "target change clears threat")
ADDON:OnCloseClick(W1:FindChild("BtnClose"), W1:FindChild("BtnClose"))
CHECK(not W1:IsShown(), "closed")
ADDON:OnSlashCommand("nm", "")
CHECK(W1:IsShown(), "/nm shows again")
ADDON:OnSlashCommand("nm", "hilfe")
CHECK(PRINTED and PRINTED:find("/nm reset") ~= nil, "help printed")

-- for the preview: back to the overview of fight 2 in damage mode, plus a fresh threat list
ADDON.tWindows[1].strDetail = nil
ADDON.tSettings.tWindows[1].nSegment = 2
TARGET = boss
FIRE("TargetThreatListUpdated", tank, 412000, PLAYER, 375000, stalker, 272000, slinger, 165000)
W2:SetAnchorOffsets(40, 210, 340, 340)
ADDON:RefreshAll()
local tTop = {}
for _, w in ipairs(TOPLEVEL) do table.insert(tTop, w) end
PREVIEW_HTML = PREVIEW(tTop)

-- window menu: open, entries, new windows, own modes, remove, save and restore
for _, strFn in ipairs(XML_HANDLERS) do CHECK(type(ADDON[strFn]) == "function", "xml handler missing: " .. strFn) end
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { bLocked = false })
menu(1)
CHECK(ADDON.wndMenu:IsShown() and ADDON.nMenuWindow == 1, "menu open")
CHECK(ADDON.wndMenu.stratum == "TooltipStratum", "menu lies above the meter windows")
menu(1)
CHECK(not ADDON.wndMenu:IsShown(), "second click closes the menu")
menu(1)
ADDON.wndMenu:Show(false); ADDON:OnMenuClosed(ADDON.wndMenu, ADDON.wndMenu)
menu(1)
CHECK(not ADDON.wndMenu:IsShown(), "click on the button that closed it outside does not reopen")
CLOCK = CLOCK + 1
menu(1)
CHECK(ADDON.wndMenu:IsShown(), "opens again later")
CHECK(pick("new", "heal"), "new healing window")
CHECK(not ADDON.wndMenu:IsShown(), "menu closes after a choice")
CHECK(#ADDON.tWindows == 3 and ADDON.tSettings.tWindows[3].strMode == "heal", "third window heals")
local W3 = ADDON.tWindows[3].wnd
ADDON.tSettings.tWindows[3].nSegment = 2; ADDON:RefreshAll()
CHECK(W3:IsShown() and W3:FindChild("Title").text == "Heilung" and ADDON.tWindows[3].tRows[1].shown, "third window has rows")
CHECK(W1:FindChild("Title").text == "Schaden", "first window keeps its mode")
CHECK(W3.ao[1] == W1.ao[1] + 26 and W3:GetWidth() == W1:GetWidth(), "placed beside its parent, same size")
menu(3); pick("new", "taken")
CHECK(#ADDON.tWindows == 4 and ADDON.tWindows[4].wnd:FindChild("Title").text == "Erlittener Schaden", "fourth window")
CHECK(ADDON.tWindows[4].wnd.ao[1] ~= W3.ao[1], "windows do not cover each other")
W3:SetAnchorOffsets(420, 40, 720, 190); ADDON.tWindows[4].wnd:SetAnchorOffsets(420, 210, 720, 340)
ADDON:StoreOffsets(); ADDON:RefreshAll()
menu(1)
PREVIEW_MENU = PREVIEW(TOPLEVEL)
arrow(1); PREVIEW_PICK = PREVIEW(TOPLEVEL)
ADDON:CloseMenu()
local tFour = ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(tFour.nVersion == 2 and #tFour.tWindows == 4, "four windows saved")
-- threat window: only in combat on/off
menu(2)
CHECK(pick("combat") and ADDON.tSettings.tWindows[2].bAutoHide == false, "combat only off")
menu(2); pick("combat")
CHECK(ADDON.tSettings.tWindows[2].bAutoHide == true, "combat only on")
-- remove window 3: 4 moves up, its buttons work on the right window
menu(3); CHECK(pick("remove"), "remove entry")
CHECK(#ADDON.tWindows == 3 and W3.destroyed and #ADDON.tSettings.tWindows == 3, "window removed")
local wT = ADDON.tWindows[3].wnd:FindChild("Title")
CHECK(ADDON.tWindows[3].wnd:FindChild("BtnPick"):GetData() == 3 and wT.text == "Erlittener Schaden", "renumbered")
arrow(3); pick("mode", "heal")
CHECK(ADDON.tSettings.tWindows[3].strMode == "heal" and ADDON.tSettings.tWindows[1].strMode == "damage", "choice hits window 3")
-- hidden windows can be shown from the menu
local wX = ADDON.tWindows[3].wnd:FindChild("BtnClose"); ADDON:OnCloseClick(wX, wX)
CHECK(not ADDON.tWindows[3].wnd:IsShown(), "window 3 hidden")
menu(1); CHECK(pick("show") and ADDON.tWindows[3].wnd:IsShown(), "shown again from the menu")
menu(3); pick("lock"); CHECK(ADDON.tWindows[3].wnd.styles.Moveable == false and W1.styles.Moveable == true, "lock from the menu")
menu(1); pick("lockall", true); CHECK(ADDON:CountLocked() == 3 and W1.styles.Moveable == false, "lock all")
menu(1); CHECK(not pick("lockall", true) and pick("lockall", false) and ADDON:CountLocked() == 0, "unlock all")
ADDON:OnSlashCommand("nm", "lock"); CHECK(ADDON:CountLocked() == 3, "/nm lock locks all")
ADDON:OnSlashCommand("nm", "lock"); CHECK(ADDON:CountLocked() == 0, "/nm lock unlocks all")
-- limit, slash command, last window stays
for _ = 1, 10 do ADDON:OnSlashCommand("nm", "fenster heilung") end
CHECK(#ADDON.tWindows == 8 and PRINTED:find("8") ~= nil, "at most eight windows")
menu(1); CHECK(not pick("new"), "no new-window entries at the limit"); ADDON:CloseMenu()
while #ADDON.tWindows > 1 do ADDON:RemoveWindow(#ADDON.tWindows) end
ADDON:RemoveWindow(1)
CHECK(#ADDON.tWindows == 1, "last window stays")
menu(1); CHECK(not pick("remove"), "no remove entry for the last window"); ADDON:CloseMenu()
ADDON:OnSlashCommand("nm", "bedrohung")
CHECK(#ADDON.tWindows == 2 and ADDON.tSettings.tWindows[2].strMode == "threat", "/nm threat creates one if there is none")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tFour)
CHECK(#ADDON.tWindows == 4 and ADDON.tWindows[3].wnd.ao[1] == 420 and ADDON.tSettings.tWindows[4].strMode == "taken", "four windows restored")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { nVersion = 2, tWindows = { tFour.tWindows[1] } })
CHECK(#ADDON.tWindows == 1, "saved single window restored")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { nVersion = 2, tWindows = { tFour.tWindows[1], tFour.tWindows[2] } })
menu(1)
CHECK(pick("reset") and #ADDON.tFights == 0, "reset from the menu")
ADDON:OnSlashCommand("nm", "reset")
CHECK(#ADDON.tFights == 0 and ADDON.tTotal == nil, "reset")

-- languages: key equality en/de/fr, fr detection, /nm lang override and save
local tStr = ADDON.GetStrings and ADDON:GetStrings() or nil
CHECK(tStr ~= nil, "GetStrings available")
if tStr then
  for _, strLang in ipairs({ "de", "fr" }) do
    for strKey in pairs(tStr.en) do CHECK(tStr[strLang][strKey] ~= nil, strLang .. " lacks key " .. strKey) end
    for strKey in pairs(tStr[strLang]) do CHECK(tStr.en[strKey] ~= nil, strLang .. " has extra key " .. strKey) end
  end
end
local function Count(str, pat) local n = 0; for _ in str:gmatch(pat) do n = n + 1 end; return n end
if tStr then
  for strKey, strEn in pairs(tStr.en) do
    if type(strEn) == "string" then
      for _, strLang in ipairs({ "de", "fr" }) do
        CHECK(Count(strEn, "%%[ds]") == Count(tStr[strLang][strKey], "%%[ds]"), "placeholders differ: " .. strLang .. "." .. strKey)
      end
    end
  end
end
CONSOLE_LANG = 3
ADDON.tSettings.strLangSetting = "auto"; ADDON:ApplyLanguage()
CHECK(ADDON.strLang == "fr" and ADDON.L.damage == "Dégâts", "fr detected from locale.languageId 3")
CONSOLE_LANG, CANCEL_TEXT = nil, "Annuler"
ADDON:ApplyLanguage()
CHECK(ADDON.strLang == "fr", "fr detected via CRB_Cancel fallback")
CONSOLE_LANG, CANCEL_TEXT = 1, "Cancel"
ADDON:ApplyLanguage()
CHECK(ADDON.strLang == "en", "en detected")
ADDON:OnSlashCommand("nm", "lang fr")
CHECK(ADDON.tSettings.strLangSetting == "fr" and ADDON.strLang == "fr", "/nm lang fr sets fr")
CHECK(ADDON.tWindows[1].wnd:FindChild("BtnMenu").tooltip:find("nouvelle") ~= nil, "fr relabels the window")
CHECK(PRINTED and PRINTED:find("fr") ~= nil, "lang printed")
local tSaveLang = ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(tSaveLang.strLang == "fr", "language saved")
ADDON:OnSlashCommand("nm", "lang de")
CHECK(ADDON.L.damage == "Schaden" and ADDON.tWindows[1].wnd:FindChild("BtnMenu").tooltip:find("neues") ~= nil, "/nm lang de")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tSaveLang)
CHECK(ADDON.strLang == "fr", "restore language")
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { bLocked = false })
CHECK(ADDON.strLang == "fr", "old save without language keeps setting")
ADDON:OnSlashCommand("nm", "lang xx")
CHECK(ADDON.strLang == "fr" and PRINTED:find("lang") ~= nil, "bad language ignored")
ADDON:OnSlashCommand("nm", "lang auto")
CHECK(ADDON.tSettings.strLangSetting == "auto" and ADDON.strLang == "en", "auto back to client language")
ADDON:OnSlashCommand("nm", "mode soins")
CHECK(ADDON.tSettings.tWindows[1].strMode == "heal", "french mode alias")
