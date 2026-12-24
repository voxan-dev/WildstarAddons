# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads NexPlates against mocked Apollo/window/unit APIs and checks what the plates show.
# It proves the logic, not the look: fonts, sprites and occlusion only exist in the client.
import os, re, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)


def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0',
            'anchor': el.get('LAnchorPoint', '0') + '/' + el.get('RAnchorPoint', '0'),
            'offsets': [int(el.get(k + 'AnchorOffset', '0')) for k in ('L', 'T', 'R', 'B')],
            'children': [conv(c) for c in el if c.tag == 'Control']}


def tolua(v):
    if isinstance(v, (dict, list)):
        t = lua.table()
        for k, x in (v.items() if isinstance(v, dict) else enumerate(v, 1)):
            t[k] = tolua(x)
        return t
    return v


tree = ET.parse(os.path.join(root, 'NexPlates.xml')).getroot()
lua.globals().FORMS = tolua({f.get('Name'): conv(f) for f in tree if f.tag == 'Form'})
lua.globals().EVENTS = tolua(sorted({e.get('Function') for e in tree.iter('Event')}))

MOCK = r'''
CHECKS, ERRORS = 0, 0
function CHECK(ok, what)
  CHECKS = CHECKS + 1
  if not ok then ERRORS = ERRORS + 1; print("FAIL: " .. what) end
end
function EQ(a, b, what) CHECK(a == b, what .. ": got " .. tostring(a) .. ", expected " .. tostring(b)) end
function require() end
local handlers, slash = {}, {}
CHAT, CALLS, BUILT = {}, 0, {}

-- windows: a method that is missing here fails the test with an error
local Wnd = {}; Wnd.__index = Wnd
local function build(def, parent)
  local w = setmetatable({ name = def.name, cls = def.cls, text = def.text, shown = def.visible, valid = true,
    parent = parent, children = {}, style = {}, flags = {}, anchor = def.anchor, rect = { def.offsets[1], def.offsets[2], def.offsets[3], def.offsets[4] }, enabled = true }, Wnd)
  for i = 1, #def.children do w.children[i] = build(def.children[i], w) end
  return w
end
local function str(v, what) assert(type(v) == "string", what .. " needs a string"); CALLS = CALLS + 1; return v end
local function num(v, what) assert(type(v) == "number" and v == v, what .. " needs a number"); CALLS = CALLS + 1; return v end
function Wnd:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local f = c:FindChild(n); if f then return f end
  end
end
function Wnd:IsValid() return self.valid end
function Wnd:Destroy() self.valid = false end
function Wnd:SetText(t) self.text = str(t, "SetText") end
function Wnd:GetText() return self.text end
function Wnd:Show(b) CALLS = CALLS + 1; self.shown = b and true or false end
function Wnd:IsShown() return self.shown end
function Wnd:Close() self.shown = false end
function Wnd:Invoke() self.shown = true end
function Wnd:ToFront() self.front = (self.front or 0) + 1 end
function Wnd:SetTextColor(c) self.textColor = str(c, "SetTextColor") end
function Wnd:SetBGColor(c) self.bg = str(c, "SetBGColor") end
function Wnd:SetSprite(s) self.sprite = str(s, "SetSprite") end
function Wnd:SetFont(f) self.font = str(f, "SetFont") end
function Wnd:SetTooltip(t) self.tip = str(t, "SetTooltip") end
function Wnd:SetOpacity(v) self.opacity = num(v, "SetOpacity") end
function Wnd:SetScale(v) self.scale = num(v, "SetScale") end
function Wnd:SetStyle(k, v) self.style[k] = v end
function Wnd:SetTextFlags(k, v) self.flags[k] = v end
function Wnd:SetCheck(b) self.checked = b and true or false end
function Wnd:IsChecked() return self.checked end
function Wnd:Enable(b) self.enabled = b end
function Wnd:SetData(d) self.data = d end
function Wnd:GetData() return self.data end
function Wnd:SetAnchorOffsets(l, t, r, b)
  num(l, "offset"); num(t, "offset"); num(r, "offset"); num(b, "offset")
  assert(r >= l and b >= t, "negative size in " .. self.name)
  self.rect = { l, t, r, b }
end
function Wnd:GetAnchorOffsets() return unpack(self.rect) end
function Wnd:GetChildren() return self.children end
function Wnd:SetMinMax(a, b, c) self.min, self.max, self.tick = num(a, "min"), num(b, "max"), num(c, "tick") end
function Wnd:SetValue(v) self.value = num(v, "SetValue") end
function Wnd:GetValue() return self.value end
function Wnd:SetColor(c) self.color = c end
function Wnd:DestroyChildren() self.children = {} end
function Wnd:ArrangeChildrenVert() end
function Wnd:EnsureChildVisible() end
function Wnd:SetVScrollPos() end
function Wnd:SetUnit(u, n) assert(self.cls == "WorldFixedWindow", "SetUnit on " .. self.cls); self.unit, self.attach = u, n end
function Wnd:IsOnScreen() return not self.unit.offscreen end
function Wnd:IsOccluded() return self.unit.occluded == true end

LANGID, CANCEL, CVAR = nil, nil, {}   -- while the addon loads the client may not know the language yet
Apollo = {
  GetConsoleVariable = function(n) if n == "locale.languageId" then if LANGID ~= nil then return LANGID end return end   -- no value at all, like the client
    return CVAR[n] end,
  SetConsoleVariable = function(n, v) CVAR[n] = v end,
  GetString = function() if CANCEL ~= nil then return CANCEL end end,
  RegisterAddon = function(a) ADDON = a end,
  RegisterSlashCommand = function(c, f, o) assert(o[f], "no function " .. f); slash[c] = { f, o } end,
  RegisterEventHandler = function(e, f, o) assert(o[f], "no function " .. f); handlers[e] = { f, o } end,
  GetGameFonts = function() return { { name = "Nameplates" }, { name = "CRB_Pixel_O" }, { name = "CRB_HeaderSmall" }, { name = "CRB_Pixel_O" } } end,
  LoadForm = function(doc, name, parent)
    local def = assert(FORMS[name], "unknown form " .. name)
    local w = build(def, nil)
    BUILT[name] = (BUILT[name] or 0) + 1
    if type(parent) == "table" then w.parent = parent; parent.children[#parent.children + 1] = w end
    return w
  end,
}
ApolloColor = { new = function(s) return { hex = s } end }
XmlDoc = { CreateFromFile = function()
  local d = {}
  function d:RegisterCallback(f, o) self.cb = { f, o } end
  function d:IsLoaded() return true end
  DOC = d; return d end }
ApolloTimer = { Create = function(n, r, f, o) assert(o[f]); TIMER = { f, o }; return {} end }
Event_FireGenericEvent = function() end
ChatSystemLib = { ChatChannel_System = 1, PostOnChannel = function(_, m) CHAT[#CHAT + 1] = m end }
AbilityBook = { GetAbilitiesList = function() return { { tTiers = { { splObject = { GetIcon = function() return "Icon_Own_1" end } } } }, { tTiers = {} }, {} } end }
Spell = { CodeEnumSpellClass = { BuffDispellable = 36, DebuffDispellable = 38 } }
Unit = { CodeEnumCCState = { Vulnerability = 9 }, CodeEnumDisposition = { Hostile = 0, Neutral = 1, Friendly = 2 },
  CodeEnumCastBarType = { None = 0, Normal = 1, Telegraph_Backlash = 2, Telegraph_Evade = 3 } }
REWARDS = 0
-- like Carbine's RewardIcons: grows the window around its anchor, 22 per icon
RewardIcons = { GetUnitRewardIconsForm = function(wnd, unit, opt)
  assert(unit:IsValid() and opt); REWARDS = REWARDS + 1
  wnd.children = {}
  local n = unit.rewards
  if n == nil then return end   -- the real one leaves the window shown here
  for i = 1, n do wnd.children[i] = { name = "Icon" } end
  if n > 0 then local _, t, _, b = wnd:GetAnchorOffsets(); wnd:SetAnchorOffsets(-11 * n, t, 11 * n, b) end
  wnd:Show(n > 0)
end }

function AURA(icon, caster, n, t, class)
  return { idBuff = 1, nCount = n or 1, fTimeRemaining = t or 10, unitCaster = caster,
    splEffect = { GetIcon = function() return icon end, GetClass = function() return class or 0 end } }
end
function MKUNIT(id, name, type_, disp)
  local u = { id = id, name = name, type = type_ or "NonPlayer", disp = disp or 0, hp = 800, hpMax = 1000, sh = 0, shMax = 0,
    ab = 0, abMax = 0, ia = 0, iaMax = 0, vuln = 0, castType = 1, harmful = {}, beneficial = {}, pos = { x = 10, y = 0, z = 0 }, valid = true, class = 1 }
  function u:IsValid() return self.valid end
  function u:GetId() return self.id end
  function u:GetName() return self.name end
  function u:GetType() return self.type end
  function u:GetLevel() return 50 end
  function u:GetClassId() return self.class end
  function u:GetAffiliationName() return self.guild or "" end
  function u:GetDispositionTo() return self.disp end
  function u:GetPosition() return self.pos end
  function u:IsThePlayer() return self == PLAYER end
  function u:IsInYourGroup() return self.grouped == true end
  function u:IsDead() return self.hp ~= nil and self.hp <= 0 end
  function u:IsInCombat() return self.combat == true end
  function u:IsTagged() return self.tagged ~= nil end
  function u:IsTaggedByMe() return self.tagged == "me" end
  function u:IsSoftKill() return false end
  function u:GetStandState() return 0 end
  function u:IsOccluded() return self.occluded == true end
  function u:IsMounted() return self.mount ~= nil end
  function u:GetUnitMount() return self.mount end
  function u:GetUnitOwner() return self.owner end
  function u:ShouldShowNamePlate() return not self.noplate end
  function u:GetTargetMarker() return self.marker end
  function u:GetTarget() return self.target end
  function u:GetHealth() return self.hp end
  function u:GetMaxHealth() return self.hpMax end
  function u:GetShieldCapacity() return self.sh end
  function u:GetShieldCapacityMax() return self.shMax end
  function u:GetAbsorptionValue() return self.ab end
  function u:GetAbsorptionMax() return self.abMax end
  function u:GetInterruptArmorValue() return self.ia end
  function u:GetInterruptArmorMax() return self.iaMax end
  function u:GetCCStateTimeRemaining(e) assert(e == 9); return self.vuln end
  function u:ShouldShowCastBar() return self.cast ~= nil end
  function u:GetCastName() return self.cast and self.cast[1] end
  function u:GetCastDuration() return self.cast and self.cast[2] or 0 end
  function u:GetCastElapsed() return self.cast and self.cast[3] or 0 end
  function u:GetCastBarType() return self.castType end
  function u:GetBuffs() return { arHarmful = self.harmful, arBeneficial = self.beneficial } end
  return u
end
PLAYER = MKUNIT(1, "Hero", "Player", 2); PLAYER.pos = { x = 0, y = 0, z = 0 }
GROUP, ME, NOW, CUR = false, {}, 0, nil
GroupLib = { InGroup = function() return GROUP end, InRaid = function() return false end, GetGroupMember = function(i) assert(i == 1); return ME end }
GameLib = {
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumAddonSaveLevel = { Account = 3, Character = 2 }, CodeEnumInputMouse = { Left = 0, Right = 1 },
  GetPlayerUnit = function() return PLAYER end, GetTargetUnit = function() return CUR end,
  SetTargetUnit = function(u) CUR = u end, GetGameTime = function() return NOW end,
}
function FIRE(ev, ...) local h = assert(handlers[ev], "no handler " .. ev); h[2][h[1]](h[2], ...) end
function TICK() TIMER[2][TIMER[1]](TIMER[2]) end
function FRAME(dt) NOW = NOW + (dt or 0.02); FIRE("NextFrame") end
function STEP(dt) FRAME(dt); TICK(); FRAME(dt) end
function SLASH(a) local h = slash.np; h[2][h[1]](h[2], "np", a) end
function TARGET(u) CUR = u; FIRE("TargetUnitChanged", u) end
'''

PLAY = r'''
local A, ACC, CHR = ADDON, GameLib.CodeEnumAddonSaveLevel.Account, GameLib.CodeEnumAddonSaveLevel.Character
for i = 1, #EVENTS do CHECK(type(A[EVENTS[i]]) == "function", "xml handler exists: " .. EVENTS[i]) end
A:OnLoad()
local boss = MKUNIT(10, "Wrathbone")
EQ(A.strLang, "en", "language unknown while loading: English"); LANGID = 2
FIRE("UnitCreated", boss)                        -- before the layout is ready
DOC.cb[2][DOC.cb[1]](DOC.cb[2]); EQ(A.strLang, "de", "language found once the layout is ready"); LANGID = 1; A:SetLanguage("auto")
local function P(u) return A.tPlates[u.id] end
local function W(u, n) return P(u).w[n] end
local function Width(w) return w.rect[3] - w.rect[1] end
local cfg = A.cfg
local function Set(k, v) A:SetOption(k, v); STEP() end
A.tRows = {}

-- permanent: a plate at full health, out of combat, without being the target
boss.hp = 1000; STEP()
CHECK(P(boss) and P(boss).wnd.shown and W(boss, "Fill").shown, "bar stays visible at full health without a target")
EQ(W(boss, "Name").text, "Wrathbone  50", "name with level")
EQ(W(boss, "HealthText").text, "100%", "health text")
EQ(Width(W(boss, "Fill")), cfg.nWidth, "full bar width")
EQ(P(boss).wnd.attach, 1, "attached over the head")

-- hit: bar shrinks at once, the trail follows and vanishes
boss.hp = 500; FRAME()
EQ(Width(W(boss, "Fill")), cfg.nWidth / 2, "bar at half")
CHECK(W(boss, "Ghost").shown, "trail after a hit")
for i = 1, 200 do FRAME() end
CHECK(not W(boss, "Ghost").shown, "trail gone")
boss.hp = 1; FRAME(); EQ(W(boss, "HealthText").text, "1%", "a living enemy never shows 0%")
boss.hp = 800
boss.sh, boss.shMax, boss.ab, boss.abMax = 50, 100, 30, 0; FRAME()
CHECK(W(boss, "Shield").shown and not W(boss, "Absorb").shown, "shield edge, stale absorb ignored")
EQ(Width(W(boss, "Shield")), cfg.nWidth / 2, "shield width")
boss.abMax = 60; FRAME(); CHECK(W(boss, "Absorb").shown, "absorb edge")

-- nothing changed: no window calls at all
STEP(); STEP(); for i = 1, 100 do FRAME() end
local n = CALLS; STEP(); STEP(); EQ(CALLS, n, "no window calls while nothing changes")

-- modes
local npc, other, mate, sign = MKUNIT(11, "Vendor", nil, 2), MKUNIT(12, "Rowan", "Player", 2), MKUNIT(13, "Mika", "Player", 2), MKUNIT(14, "Sign", "Simple", 2)
mate.grouped, sign.hp = true, nil; other.class, mate.class = 4, 5
local junk = MKUNIT(15, "Coin", "PinataLoot")
for _, u in ipairs({ npc, other, mate, sign, junk, PLAYER }) do FIRE("UnitCreated", u) end
STEP()
CHECK(P(npc).s.strMode == "name" and W(npc, "Name").shown and not W(npc, "Fill").shown, "friendly npc: name only")
EQ(P(other).s.strMode, "name", "friendly player"); EQ(P(mate).s.strMode, "full", "group member")
EQ(W(mate, "Fill").bg, "FFA66CFF", "class color"); EQ(P(sign).s.strMode, "name", "sign without health")
CHECK(not P(junk) and not P(PLAYER), "no plate for loot and yourself")
TARGET(npc); EQ(P(npc).s.strMode, "full", "the target always gets a full plate")
CHECK(W(npc, "MarkL").shown and P(npc).wnd.scale > P(boss).wnd.scale and P(npc).wnd.front, "target: brackets, bigger, in front")
TARGET(nil); CHECK(not W(npc, "MarkL").shown and not W(npc, "Fill").shown, "back to name only")
npc.noplate = true; STEP(); CHECK(not P(npc), "client hides the plate"); npc.noplate = nil
boss.pos.x = 500; STEP(); CHECK(not P(boss), "out of range"); TARGET(boss); CHECK(P(boss), "target ignores the range")
TARGET(nil); boss.pos.x = 10; STEP()
boss.offscreen = true; STEP(); CHECK(not P(boss).wnd.shown, "off screen hidden"); boss.offscreen = nil; STEP(); CHECK(P(boss).wnd.shown, "shown again")
EQ(cfg.strOccluded, "hide", "hidden units have no plate by default"); EQ(CVAR["ui.occludeNameplatePositions"], true, "occlusion switched on in the client")
boss.occluded = true; STEP(); CHECK(not P(boss).wnd.shown, "hidden behind walls"); TARGET(boss); CHECK(P(boss).wnd.shown, "the target stays"); TARGET(nil)
Set("strOccluded", "fade"); CHECK(P(boss).wnd.shown and P(boss).body.opacity < 0.5, "faded behind walls")
boss.occluded = nil; Set("strOccluded", "show"); EQ(P(boss).body.opacity, 1, "full opacity again")
mate.mount = MKUNIT(99, "Horse"); STEP(); EQ(P(mate).wnd.unit, mate.mount, "plate on the mount"); mate.mount = nil; STEP(); EQ(P(mate).wnd.unit, mate, "back on the rider")
boss.tagged = "x"; STEP(); EQ(W(boss, "Fill").bg, cfg.cTagged, "tagged by others"); boss.tagged = "me"; STEP(); EQ(W(boss, "Fill").bg, cfg.cHostile, "tagged by me")
boss.marker = 2; STEP(); CHECK(W(boss, "Marker").shown and W(boss, "Marker").sprite:find("Ghost"), "raid marker")
CHECK(REWARDS > 0, "quest icons requested")

-- quest icons: next to the bar for any number of icons, above the name without a bar
CHECK(not W(boss, "Quest").shown, "no reward, no icons")
boss.marker = nil
EQ(W(boss, "Quest").children[1].anchor, "0.5/0.5", "icons grow around the middle of their holder")
for n = 1, 4 do
  boss.rewards = n; FIRE("QuestStateChanged"); STEP()
  local q, b = W(boss, "Quest"), W(boss, "Back").rect
  CHECK(q.shown and Width(q) == 22 * n and q.rect[3] == b[1] - 10, n .. " icons end 10 left of the bar")
  CHECK(math.abs((q.rect[2] + q.rect[4]) - (b[2] + b[4])) <= 1, "same height as the bar")
end
boss.marker = 1; STEP(); CHECK(W(boss, "Marker").rect[3] <= W(boss, "Quest").rect[1], "raid marker left of the icons")
boss.rewards = nil; FIRE("QuestStateChanged"); STEP(); CHECK(not W(boss, "Quest").shown and W(boss, "Marker").rect[3] == W(boss, "Back").rect[1] - 10, "marker takes their place")
npc.rewards = 2; FIRE("QuestStateChanged"); STEP()
CHECK(W(npc, "Quest").shown and W(npc, "Quest").rect[1] == 198 and W(npc, "Quest").rect[4] <= W(npc, "Name").rect[2], "name only: centered above the name")
npc.rewards = nil
SLASH("info"); CHECK(CHAT[#CHAT]:find("occluded=") ~= nil, "info for bug reports")

-- bar visibility option
boss.hp, boss.sh = 1000, 100; Set("strBarWhen", "damaged"); CHECK(not W(boss, "Fill").shown and W(boss, "Name").shown, "healthy: name only")
boss.combat = true; STEP(); CHECK(W(boss, "Fill").shown, "in combat: bar"); boss.combat = nil
Set("strBarWhen", "target"); CHECK(not W(boss, "Fill").shown, "not targeted: no bar")
boss.cast = { "Slam", 2000, 0 }; STEP(); STEP(); CHECK(W(boss, "Fill").shown and W(boss, "CastFill").shown, "casting brings the bar"); boss.cast = nil
Set("strBarWhen", "always"); STEP()

-- debuffs: mine first, all of them, counts and times
local foe, pet = MKUNIT(20, "Foe"), MKUNIT(21, "Bot"); pet.owner = PLAYER
boss.harmful = { AURA("a", foe, 1, 30), AURA("b", PLAYER, 3, 4.26), AURA("", foe), AURA("c", pet, 1, 90, 38), AURA("d", nil, 1, 0) }
boss.beneficial = { AURA("buff", boss, 1, 5) }
STEP()
local function Icon(i) return P(boss).auras[i].w.Icon.sprite end
EQ(P(boss).nAuras, 4, "all debuffs with an icon"); EQ(Icon(1) .. Icon(2) .. Icon(3) .. Icon(4), "bcad", "own and pet debuffs first")
EQ(P(boss).auras[1].w.Count.text, "3", "stacks"); EQ(P(boss).auras[1].w.Time.text, "4.3", "tenths below 5 s")
EQ(P(boss).auras[2].w.Time.text, "1m", "minutes"); EQ(P(boss).auras[4].w.Time.text, "", "unlimited has no time")
CHECK(P(boss).auras[2].w.Main.bg == "FFB07CFF" and P(boss).auras[1].w.Main.bg == "FFF1FBFF", "borders: dispellable, mine")
Set("strAuraFilter", "mine"); EQ(P(boss).nAuras, 2, "only mine"); CHECK(not P(boss).auras[3].w.Main.shown, "spare icon hidden")
Set("bBuffs", true); EQ(P(boss).nAuras, 3, "buffs too"); EQ(Icon(3), "buff", "buffs last"); Set("bBuffs", false); Set("strAuraFilter", "all")
boss.harmful = {}; for i = 1, 30 do boss.harmful[i] = AURA("x" .. i, foe) end; STEP()
EQ(P(boss).nAuras, 21, "limit"); CHECK(W(boss, "More").shown, "overflow shown"); EQ(W(boss, "More").text, "+9", "overflow count")
local r1, r8 = P(boss).auras[1].w.Main.rect, P(boss).auras[8].w.Main.rect
CHECK(r8[4] <= r1[2] and r1[4] <= W(boss, "Name").rect[2], "second row above the first, both above the name")
Set("nAuraMax", 36); Set("nAuraSize", 40); Set("nAuraPerRow", 12)
for i = 1, P(boss).nAuras do local r = P(boss).auras[i].w.Main.rect; CHECK(r[2] >= 0 and r[1] >= 0 and r[3] <= 440, "icon " .. i .. " inside the plate") end
boss.harmful = {}; STEP(); EQ(P(boss).nAuras, 0, "gone"); CHECK(not W(boss, "More").shown, "overflow gone")

-- interrupt armor
local function Segs() local c = 0; for i = 1, 12 do if W(boss, "Seg" .. i).shown then c = c + 1 end end; return c end
EQ(Segs(), 0, "no armor, no band")
boss.ia, boss.iaMax = 2, 3; STEP(); EQ(Segs(), 3, "three segments")
CHECK(W(boss, "Seg2").bg == cfg.cArmor and W(boss, "Seg3").bg ~= cfg.cArmor, "two intact, one broken")
boss.iaMax = -1; STEP(); EQ(Segs(), 1, "immune is one band"); EQ(W(boss, "Seg1").bg, cfg.cLocked, "immune color")
boss.ia, boss.iaMax = 20, 40; STEP(); EQ(Segs(), 1, "many: one bar"); EQ(Width(W(boss, "Seg1")), cfg.nWidth / 2, "half left")
Set("strArmor", "cast"); EQ(Segs(), 0, "only while casting"); Set("strArmor", "always")
boss.ia, boss.iaMax = 2, 2

-- cast bar
boss.cast = { "Magma Shard", 4000, 1000 }; boss.castType = 2; STEP()
EQ(W(boss, "CastName").text, "Magma Shard", "spell name"); EQ(W(boss, "CastTime").text, "3.0", "seconds left")
EQ(Width(W(boss, "CastFill")), cfg.nWidth / 4, "cast progress"); EQ(W(boss, "CastFill").bg, cfg.cCastBreak, "interrupt color")
CHECK(W(boss, "CastBack").rect[2] >= W(boss, "ArmorBack").rect[4] and W(boss, "ArmorBack").rect[2] >= W(boss, "Back").rect[4], "bar, band, cast bar do not overlap")
boss.castType = 3; FRAME(); EQ(W(boss, "CastFill").bg, cfg.cCastEvade, "dodge color")
boss.iaMax = -1; STEP(); EQ(W(boss, "CastFill").bg, cfg.cLocked, "immune cast"); boss.iaMax = 2
boss.cast = nil; boss.vuln = 4; STEP(); boss.vuln = 1; STEP()
EQ(W(boss, "CastName").text, "VULNERABLE", "vulnerable"); EQ(Width(W(boss, "CastFill")), cfg.nWidth / 4, "vulnerable drains"); EQ(W(boss, "Fill").bg, cfg.cVulnerable, "vulnerable bar color")
boss.vuln = 0; STEP(); CHECK(not W(boss, "CastFill").shown and W(boss, "Fill").bg == cfg.cHostile, "over")

-- threat
boss.combat, boss.target = true, mate; STEP(); EQ(W(boss, "Fill").bg, cfg.cHostile, "no threat colors when alone")
GROUP = true; STEP(); EQ(W(boss, "Fill").bg, cfg.cSafe, "someone else has it"); CHECK(not W(boss, "Threat").shown, "no percent without a list")
TARGET(boss); FIRE("TargetThreatListUpdated", mate, 1000, PLAYER, 500, nil, 0); STEP()
EQ(W(boss, "Threat").text, "50%", "own percent"); FIRE("TargetThreatListUpdated", mate, 1000, PLAYER, 900); STEP()
EQ(W(boss, "Threat").text .. W(boss, "Fill").bg, "90%" .. cfg.cWarn, "warning")
boss.target = PLAYER; STEP(); EQ(W(boss, "Fill").bg, cfg.cDanger, "aggro on a damage dealer")
Set("strRole", "tank"); FIRE("TargetThreatListUpdated", PLAYER, 1000, mate, 400); STEP()
EQ(W(boss, "Threat").text .. W(boss, "Fill").bg, "40%" .. cfg.cSafe, "tank: next one at 40%")
boss.target = mate; STEP(); EQ(W(boss, "Fill").bg, cfg.cDanger, "tank lost it")
Set("strRole", "auto"); ME = { bTank = true }; STEP(); EQ(W(boss, "Fill").bg, cfg.cDanger, "role from the group"); ME = {}
FIRE("TargetThreatListUpdated", mate, 1000, PLAYER, 100)
Set("strThreat", "edge"); CHECK(W(boss, "Fill").bg == cfg.cHostile and W(boss, "Edge").bg == cfg.cSafe, "edge instead of bar"); Set("strThreat", "bar")
TARGET(npc); CHECK(A.tThreat == nil and not W(boss, "Threat").shown, "list belongs to the old target")
GROUP = false; Set("bThreatSolo", true); EQ(W(boss, "Fill").bg, cfg.cSafe, "solo switch"); TARGET(nil)

-- windows are reused, dead and despawned units lose their plate
local built = BUILT.NexP_Plate
FIRE("UnitDestroyed", mate); CHECK(not P(mate) and #A.tPool >= 1, "released")
local add = MKUNIT(30, "Add"); FIRE("UnitCreated", add); STEP(); EQ(BUILT.NexP_Plate, built, "window reused"); CHECK(not W(add, "Ghost").shown, "no old trail")
add.hp = 0; STEP(); CHECK(not P(add), "dead: gone"); boss.valid = false; STEP(); CHECK(not P(boss) and not A.tUnits[10], "invalid: gone"); boss.valid = true
FIRE("UnitCreated", boss); STEP()

-- click
Set("bClickable", true); EQ(W(boss, "Hit").style.IgnoreMouse, false, "click area on")
A:OnPlateClick(W(boss, "Hit"), W(boss, "Hit"), 1); CHECK(CUR == nil, "right click ignored")
A:OnPlateClick(W(boss, "Hit"), W(boss, "Hit"), 0); EQ(CUR, boss, "left click targets"); Set("bClickable", false); EQ(W(boss, "Hit").style.IgnoreMouse, true, "off"); TARGET(nil)

-- every option at its limits, in every language, draws without errors
SLASH(""); CHECK(A.wndOptions.shown, "options open")
boss.harmful = { AURA("a", foe) }; boss.guild = "Protogames"
for _, lang in ipairs({ "de", "fr", "en" }) do
  SLASH("lang " .. lang)
  for _, tab in ipairs(NexPlatesConfig.tTabs) do
    A:OnTab(nil, { GetData = function() return tab.key end })
    for _, row in ipairs(tab.rows) do
      local w = assert(A.tRows[row.key], "row " .. row.key)
      local old = A.cfg[row.key]
      if row.kind == "check" then
        local c = w:FindChild("Check"); c.checked = not old; A:OnRowCheck(c, c); EQ(A.cfg[row.key], not old, row.key); STEP()
      elseif row.kind == "slider" then
        local sl = w:FindChild("Slider")
        for _, v in ipairs({ row.min, row.max }) do A:OnRowSlider(sl, sl, v); EQ(A.cfg[row.key], v, row.key); STEP() end
      elseif row.kind == "choice" or row.kind == "font" then
        local b = w:FindChild("Next")
        for i = 1, #(row.values or A:FontList()) do A:OnRowNext(b, b); STEP(); CHECK(not w:FindChild("Value").text:find("^v_"), "text for " .. row.key) end
        EQ(A.cfg[row.key], old, row.key .. " cycles"); A:OnRowPrev(b, b); A:OnRowNext(b, b)
      end
      A:SetOption(row.key, old)
    end
  end
end

-- color picker
A:OnTab(nil, { GetData = function() return "Colors" end })
local b = A.tRows.cBack:FindChild("Edit"); A:OnRowColorEdit(b, b)
CHECK(A.wndPicker and A.wndPicker:GetData() == "cBack", "picker open")
A:OnRowColor(nil, nil, { r = 1, g = 0.5, b = 0 }); EQ(A.cfg.cBack, "D0FF8000", "color table keeps alpha")
A:OnRowColor(nil, nil, "00ff00"); EQ(A.cfg.cBack, "D000FF00", "color text"); A:OnRowColor(nil, nil, {}); EQ(A.cfg.cBack, "D000FF00", "nonsense ignored")
b = A.tRows.cBack:FindChild("Edit"); A:OnRowColorEdit(b, b); CHECK(A.wndPicker == nil, "second click closes")
b = A.tRows.cBack:FindChild("Reset"); A:OnRowColorReset(b, b); EQ(A.cfg.cBack, "D010161C", "color reset")

-- preview runs through its whole loop
for i = 1, 130 do FRAME(0.1) end
CHECK(A.tPreview.w.Fill.shown and A.tPreview.auras[1].w.Icon.sprite == "Icon_Own_1", "preview uses own ability icons")
A:OnCloseOptions(); local np = A.nPreview; FRAME(); EQ(A.nPreview, np, "preview rests while closed"); SLASH("")

-- profiles
A:OnTab(nil, { GetData = function() return "Profiles" end })
A.wndNewName:SetText("  Raid  "); A:OnProfileAdd(); EQ(A.strProfile, "Raid", "new profile active")
A.cfg.nWidth = 200; CHECK(A.tAccount.tProfiles.Default.nWidth ~= 200, "a copy, not the same table")
A.wndNewName:SetText("Raid"); A:OnProfileAdd(); EQ(CHAT[#CHAT], "NexPlates: A profile with this name already exists.", "duplicate name")
A.wndNewName:SetText(" "); A:OnProfileAdd(); CHECK(CHAT[#CHAT]:find("enter a name"), "empty name")
for _, str in ipairs(NexPlatesConfig.tPresetOrder) do
  A.cfg.cHostile = "FF112233"; A:OnPresetApply(nil, { GetData = function() return str end }); STEP(); EQ(A.cfg.cHostile, "FF112233", str .. " keeps colors")
  for k, v in pairs(NexPlatesConfig.tPresets[str]) do EQ(NexPlatesConfig.Clean(NexPlatesConfig.tByKey[k], v), v, str .. "." .. k .. " is valid"); EQ(A.cfg[k], v, str .. "." .. k) end
end
local function Copy(v) if type(v) ~= "table" then return v end; local t = {}; for k, x in pairs(v) do t[k] = Copy(x) end; return t end
local acc, chr = Copy(A:OnSave(ACC)), Copy(A:OnSave(CHR))   -- the client writes a file, not references
SLASH("profile Default"); EQ(A.strProfile, "Default", "switch by command"); SLASH("profile nope"); CHECK(CHAT[#CHAT]:find("nope"), "unknown profile")
CHECK(not A:DeleteProfile("Default"), "default stays"); A:SetProfile("Raid"); A:OnProfileDelete(nil, { GetData = function() return "Raid" end }); EQ(A.strProfile, "Default", "deleted profile falls back")
SLASH("reset"); EQ(A.cfg.nWidth, 140, "reset"); SLASH("what"); CHECK(CHAT[#CHAT]:find("/np opens"), "help")

-- saving: both orders, and broken data
A:LoadAccount(nil); A.strCharProfile = nil; A:OnRestore(CHR, chr); A:OnRestore(ACC, acc); EQ(A.strProfile, "Raid", "character first")
A:LoadAccount(nil); A.strCharProfile = nil; A:OnRestore(ACC, acc); A:OnRestore(CHR, chr); EQ(A.strProfile, "Raid", "account first"); EQ(A.cfg.nWidth, 170, "values survive")
for _, bad in ipairs({ {}, { tProfiles = 5, strLang = 7, strLast = {} }, { tProfiles = { Default = 3, [4] = {}, X = { nWidth = "a", cHostile = "red", strBarWhen = 1, bCast = 0, nHeight = 900, nScale = 0 / 0 } } } }) do
  A:OnRestore(ACC, bad); A:OnRestore(CHR, { strProfile = 9 }); STEP(); EQ(A.strProfile, "Default", "broken save falls back")
end
A:OnRestore(ACC, { nVersion = 1, tProfiles = { Default = { strOccluded = "show" } } }); EQ(A.cfg.strOccluded, "hide", "old default replaced")
A:OnRestore(ACC, { nVersion = 2, tProfiles = { Default = { strOccluded = "show" } } }); EQ(A.cfg.strOccluded, "show", "own choice kept")
A:OnRestore(ACC, { tProfiles = { X = { nWidth = "a", cHostile = "red", bCast = 0, nHeight = 900, nScale = 0 / 0 } } })
local x = A.tAccount.tProfiles.X
CHECK(x.nWidth == 140 and x.cHostile == "FFC8434B" and x.bCast == true and x.nHeight == 24 and x.nScale == 100, "broken values repaired")
A:OnRestore(ACC, nil)

-- language: detection and complete tables
local Loc = NexPlatesLocale
for id, l in pairs({ "en", "de", "fr" }) do LANGID = id; EQ(Loc.Detect(), l, "client language") end
LANGID, CANCEL = nil, "Abbrechen"; EQ(Loc.Detect(), "de", "by button text"); CANCEL = "Annuler"; EQ(Loc.Detect(), "fr", "by button text"); CANCEL = "Cancel"; EQ(Loc.Detect(), "en", "default")
local function Marks(s) local t = {}; for m in s:gmatch("%%.") do t[#t + 1] = m end; return table.concat(t) end
for k, v in pairs(Loc.tStrings.en) do for _, l in ipairs({ "de", "fr" }) do
  local s = Loc.tStrings[l][k]; CHECK(s ~= nil and s ~= "", l .. " misses " .. k)
  if s and (k:find("^Pr") or k == "ProfileNow" or k == "LangLabel") then EQ(Marks(s), Marks(v), l .. " placeholders " .. k) end end end
for _, l in ipairs({ "de", "fr" }) do for k in pairs(Loc.tStrings[l]) do CHECK(Loc.tStrings.en[k], "en misses " .. k) end end
for _, tab in ipairs(NexPlatesConfig.tTabs) do CHECK(Loc.Has("Tab" .. tab.key), "tab text " .. tab.key)
  for _, row in ipairs(tab.rows) do CHECK(Loc.Has(row.key), "text " .. row.key); for _, v in ipairs(row.values or {}) do CHECK(Loc.Has("v_" .. v), "text v_" .. v) end end end
for _, str in ipairs(NexPlatesConfig.tPresetOrder) do CHECK(Loc.Has("p_" .. str), "text p_" .. str) end
SLASH("lang xx"); CHECK(CHAT[#CHAT]:find("auto|de|en|fr"), "bad language"); for i = 1, 4 do A:OnLangToggle() end; EQ(A.tAccount.strLang, "auto", "language button cycles")
'''

lua.execute(MOCK)
sources = [s.get('Name') for s in ET.parse(os.path.join(root, 'toc.xml')).getroot().iter('Script')]
code = ''
for name in sources:
    text = open(os.path.join(root, name), encoding='utf-8').read()
    code += text
    lua.eval('function(s, n) assert(loadstring(s, n))() end')(text, '@' + name)
lua.eval('function(s) assert(loadstring(s, "@test"))() end')(PLAY)

# every text key used in the code exists
used = set(re.findall(r'(?:self:L|AddHeader)\((?:wndList, )?"(\w+)"[,)]', code))
missing = [k for k in used if not lua.globals().NexPlatesLocale.Has(k)]
errors = lua.globals().ERRORS + len(missing)
if missing:
    print('FAIL: no text for', missing)
print('%d checks, %d errors' % (lua.globals().CHECKS + len(used), errors))
sys.exit(1 if errors else 0)
