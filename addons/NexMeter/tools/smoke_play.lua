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
CHECK(ADDON.tWindows[2].tRows[2]:FindChild("Value").aml:find("ffff6b5e") ~= nil, "own threat value red")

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

-- clicks: segment -> overall, title -> heal, row -> abilities, right-click -> back
ADDON:OnSegmentClick(W1:FindChild("Segment"), W1:FindChild("Segment"), 0)
CHECK(ADDON.tSettings.tWindows[1].nSegment == -1, "segment overall")
ADDON:OnSegmentClick(W1:FindChild("Segment"), W1:FindChild("Segment"), 0)
CHECK(W1:FindChild("Segment").text == "· Kampf 1: Repair Drone", "segment fight 1: " .. tostring(W1:FindChild("Segment").text))
ADDON:OnSegmentClick(W1:FindChild("Segment"), W1:FindChild("Segment"), 0)
CHECK(W1:FindChild("Segment").text == "· Kampf 2: Invulnotron", "segment fight 2")
ADDON:OnTitleClick(W1:FindChild("Title"), W1:FindChild("Title"), 0)
CHECK(W1:FindChild("Title").text == "Heilung", "mode heal")
ADDON:OnTitleClick(W1:FindChild("Title"), W1:FindChild("Title"), 1)
CHECK(W1:FindChild("Title").text == "Schaden", "right-click: back to damage")
local wRow
for _, row in ipairs(ADDON.tWindows[1].tRows) do if row.shown and row:FindChild("Name").text:find("Ilyra") then wRow = row end end
ADDON:OnRowClick(wRow, wRow, 0)
CHECK(W1:FindChild("Title").text == "« Ilyra", "detail title: " .. tostring(W1:FindChild("Title").text))
CHECK(ADDON.tWindows[1].tRows[1]:FindChild("Name").text == "Mind Burst", "top ability")
CHECK(ADDON.tWindows[1].tRows[1].tooltip:find("Treffer 20") ~= nil, "ability tooltip: " .. tostring(ADDON.tWindows[1].tRows[1].tooltip))
PREVIEW_DETAIL = true

-- report into the group chat
ADDON:OnSlashCommand("nm", "melden 3")
CHECK(#SENT == 4 and SENT[1]:sub(1, 3) == "/p ", "report lines: " .. #SENT .. " " .. tostring(SENT[1]))
CHECK(SENT[2]:find("<") == nil, "report has no markup")

-- lock, save, restore
ADDON:OnLockClick(W1:FindChild("BtnLock"), W1:FindChild("BtnLock"))
CHECK(W1.styles.Moveable == false and W1.styles.Sizable == false, "locked")
local tSave = ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(ADDON:OnSave(GameLib.CodeEnumAddonSaveLevel.Account) == nil, "only character save")
CHECK(tSave.bLocked == true and tSave.tWindows[1].tOffsets[2] == 40, "save content")
ADDON.tSettings.bLocked = false
ADDON:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tSave)
CHECK(ADDON.tSettings.bLocked == true and W1.styles.Moveable == false, "restore lock")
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

ADDON:OnSlashCommand("nm", "reset")
CHECK(#ADDON.tFights == 0 and ADDON.tTotal == nil, "reset")
