# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads BezSCT against mocked Apollo/window APIs and feeds it combat log events: plain hits,
# crits (Pow, Jiggle), shield and absorb hits, merging, every animation, alerts and the options tabs.
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..')
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)


def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0',
            'children': [conv(c) for c in el if c.tag == 'Control']}


def tolua(v):
    if isinstance(v, dict):
        t = lua.table()
        for k, x in v.items():
            t[k] = tolua(x)
        return t
    if isinstance(v, list):
        t = lua.table()
        for i, x in enumerate(v):
            t[i + 1] = tolua(x)
        return t
    return v


forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'BezSCT.xml')).getroot()}
lua.globals().FORMS = tolua(forms)

MOCK = r'''
CHECKS, ERRORS = 0, 0
function CHECK(ok, what)
  CHECKS = CHECKS + 1
  if not ok then ERRORS = ERRORS + 1; print("FAIL: " .. what) end
end
function require() end
local handlers, slash, removed = {}, {}, {}
REMOVED = removed

local Wnd = {}; Wnd.__index = Wnd
local function build(def, parent)
  local w = setmetatable({ name = def.name, cls = def.cls, text = def.text, shown = def.visible,
    parent = parent, children = {}, anchors = { 0, 0, 0, 0 } }, Wnd)
  for i = 1, #def.children do w.children[#w.children + 1] = build(def.children[i], w) end
  return w
end
function Wnd:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local f = c:FindChild(n); if f then return f end
  end
end
function Wnd:GetName() return self.name end
function Wnd:SetText(t) assert(type(t) == "string", "SetText needs a string in " .. self.name); self.text = t end
function Wnd:Show(b) self.shown = b and true or false end
function Wnd:IsShown() return self.shown end
function Wnd:ToFront() end
function Wnd:SetFont(f) assert(type(f) == "string"); self.font = f end
function Wnd:SetTextColor(c) assert(c and c.hex, "color object"); self.color = c.hex end
function Wnd:SetBGColor(c) assert(c and c.hex, "color object"); self.bg = c.hex end
function Wnd:SetSprite(s) self.sprite = s end
function Wnd:SetTooltip(t) self.tooltip = t end
function Wnd:SetOpacity(o) self.opacity = o end
function Wnd:SetData(d) self.data = d end
function Wnd:GetData() return self.data end
function Wnd:SetMinMax(a, b) self.min, self.max = a, b end
function Wnd:SetValue(v) self.value = v end
function Wnd:SetAnchorOffsets(l, t, r, b)
  for _, v in ipairs({ l, t, r, b }) do assert(type(v) == "number" and v == math.floor(v), "whole-pixel anchors in " .. self.name) end
  self.anchors = { l, t, r, b }
end
function Wnd:GetAnchorOffsets() return unpack(self.anchors) end

ApolloColor = { new = function(hex) assert(type(hex) == "string" and #hex == 8, "ARGB hex " .. tostring(hex)); return { hex = hex } end }
Apollo = {
  RegisterAddon = function(a) ADDON = a end,
  RegisterSlashCommand = function(c, f, o) slash[c] = { f, o } end,
  RegisterEventHandler = function(e, f, o) handlers[e] = { f, o } end,
  RemoveEventHandler = function(e) removed[e] = true end,
  GetAddon = function(n) if n == "FloatText" then return {} end end,
  GetConsoleVariable = function() return 2 end,
  GetString = function() return "Abbrechen" end,
  GetDisplaySize = function() return { nWidth = 1920, nHeight = 1080 } end,
  GetTextWidth = function(font, text) assert(type(font) == "string" and type(text) == "string"); return #text * 8 end,
  LoadForm = function(doc, name, parent)
    local def = FORMS[name]; assert(def, "no form " .. tostring(name))
    return build(def, type(parent) == "table" and parent or nil)
  end,
}
XmlDoc = { CreateFromFile = function()
  local d = {}
  function d:RegisterCallback(f, o) self.cb = { f, o } end
  function d:IsLoaded() return true end
  return d end }
ApolloTimer = { Create = function(n, r, f, o)
  local t = { f = f, o = o, on = true }
  function t:Start() self.on = true end
  function t:Stop() self.on = false end
  TIMER = t; return t end }
Event_FireGenericEvent = function() end
NOW = 100
local function unit(name)
  local u = { name = name, hp = 900, maxhp = 1000 }
  function u:GetName() return self.name end
  function u:GetHealth() return self.hp end
  function u:GetMaxHealth() return self.maxhp end
  return u
end
PLAYER, MOB, OTHER, PET = unit("Hero"), unit("Wrathbone"), unit("Someone"), unit("Bot")
SPELL = { GetIcon = function() return "Icon_Sword" end, GetName = function() return "Mind Stab" end }
GameLib = {
  CodeEnumAddonSaveLevel = { Account = 3, Character = 2 },
  CodeEnumCombatResult = { Avoid = 0, Critical = 1, Hit = 2 },
  CodeEnumVital = { Health = 1, ShieldCapacity = 3, Focus = 28 },
  CodeEnumDamageType = { Heal = 0, Fall = 1, Suffocate = 2, Physical = 3, Tech = 4, Magic = 5, HealShields = 6 },
  GetPlayerUnit = function() return PLAYER end,
  GetGameTime = function() return NOW end,
  GetCurrentClassInnateAbilitySpell = function() return SPELL end,
}
Spell = { CodeEnumSpellEffectType = { Damage = 8, Heal = 10, HealShields = 118 } }
function FIRE(ev, ...) local h = handlers[ev]; assert(h, "no handler " .. ev); h[2][h[1]](h[2], ...) end
function HANDLES(ev) return handlers[ev] ~= nil end
function TICK() TIMER.o[TIMER.f](TIMER.o) end
function SLASH(c) local h = slash[c]; h[2][h[1]](h[2], c, "") end
'''

PLAY = r'''
local A = ADDON
A:OnLoad()
-- A 1.4.0 save (plain list of two areas) with junk that must be refused.
A:OnRestore(3, { { x = -500, y = -100, damage = 2, size = 4 }, { critsize = 9, shield = 0, crit = 5 } })
A.doc.cb[2][A.doc.cb[1]](A.doc.cb[2])
local areas, G = A.config.areas, A.config.general
local c1, c2, c3 = areas[1], areas[2], areas[3]
CHECK(c1.damage == 2 and c1.size == 4 and c1.x == -500, "old settings kept")
CHECK(c1.anim == 2 and c1.align == 3 and c2.align == 1 and c1.sticky == 2, "new MSBT defaults: arcs, Pow")
CHECK(c2.critsize == 2 and c2.shield == 4 and c2.crit == 5, "out-of-range values refused, valid ones taken")
CHECK(c3 and c3.anim == 1 and c3.align == 2, "alert area added")
CHECK(G.merge == 2 and G.min == 0 and G.abbrev == 1, "general defaults")
for _, ev in ipairs({ "CombatLogDamage", "CombatLogDamageShields", "CombatLogMultiHit", "CombatLogMultiHitShields",
    "CombatLogTransference", "CombatLogHeal", "CombatLogMultiHeal", "CombatLogAbsorption", "CombatLogDeflect",
    "CombatLogImmunity", "CombatLogInterrupted", "UnitEnteredCombat" }) do
  CHECK(HANDLES(ev), "listens to " .. ev)
end
CHECK(REMOVED.DamageOrHealingDone and REMOVED.FloaterMultiHit, "FloatText numbers suppressed")

local function lane(i) return A.lanes[i].active end
local function sticky(i) return A.lanes[i].sticky end
local function newest(i) return lane(i)[1] end
local function txt(e) return e.wnd:FindChild("Text").text end
local function col(e) return e.wnd:FindChild("Text").color end
local function chip(e, n) local b = e.wnd:FindChild("Chip" .. n); return b.shown and b:FindChild("Caption").text or nil, b.bg end
local colors = { "FF746D", "FFD468", "67F5A5", "76DEFF", "FFFFFF", "C39AFF", "FF9C53", "FF94CB", "42F0DF" }
local function hex(i) return "FF" .. colors[i] end
local function later(s) NOW = NOW + s; TICK() end
G.merge = 1

-- 1 plain outgoing hit with shield and absorb parts
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, splCallingSpell = SPELL,
  nDamageAmount = 900, nShield = 300, nAbsorption = 120, eDamageType = 4 })
local e = newest(2)
CHECK(txt(e) == "1320", "hit shows the whole hit (got " .. txt(e) .. ")")
CHECK(col(e) == hex(c2.damage), "plain hit in damage color")
local a, abg = chip(e, 1); local b, bbg = chip(e, 2)
CHECK(a == "300" and abg:sub(3) == colors[c2.shield], "shield chip")
CHECK(b == "120" and bbg:sub(3) == colors[c2.absorb], "absorb chip")
CHECK(not e.wnd:FindChild("Flash").shown, "no flash on a plain hit")
CHECK(e.wnd:FindChild("Name").text == "Mind Stab" and e.wnd:FindChild("Icon").sprite == "Icon_Sword", "name and icon")

-- 2 arc animation: outgoing bends right and comes back, incoming bends left
later(0.5); local xMid = e.wnd.anchors[1]
CHECK(xMid > 0, "outgoing arc moves right mid-way (x " .. xMid .. ")")
FIRE("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 2, nDamageAmount = 50 })
local inc = newest(1); local room = c1.width - inc.width
CHECK(inc.wnd.anchors[1] == room, "incoming arc starts at the right edge")
later(0.5)
CHECK(inc.wnd.anchors[1] < room, "incoming arc bends left")
later(5)

-- 3 sticky Pow crit
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, splCallingSpell = SPELL, nDamageAmount = 2496 })
local s1 = sticky(2)[1]
CHECK(s1 and txt(s1) == "2496", "crit goes to the sticky list without !")
CHECK(col(s1) == hex(c2.crit), "crit in crit color")
CHECK(s1.wnd:FindChild("Text").font == "CRB_HeaderLarge_O", "Pow starts one size up")
later(0.15)
CHECK(s1.wnd:FindChild("Text").font == "CRB_Interface16_B", "Pow snaps to the crit size")
local y1 = s1.wnd.anchors[2]
CHECK(math.abs(y1 - math.floor((c2.height - s1.h) / 2)) <= 0, "sticky crit sits in the middle")
later(0.5)
CHECK(s1.wnd.anchors[2] == y1, "sticky crit does not scroll")
CHECK(s1.wnd:FindChild("Flash").shown and s1.wnd:FindChild("RailL").shown, "crit flash and rails")
-- Jiggle
c2.sticky = 3
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, nDamageAmount = 10 })
CHECK(sticky(2)[1].jiggle and sticky(2)[1].wnd:FindChild("Text").font == "CRB_Interface16_B", "Jiggle keeps crit size")
-- Scroll style puts crits back into the scrolling lines
c2.sticky = 1
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, nDamageAmount = 11 })
CHECK(txt(newest(2)) == "11" and newest(2).hit.crit, "crit style Scroll keeps crits in the scrolling lines")
c2.sticky = 2
later(10)
CHECK(#sticky(2) == 0 and #lane(2) == 0, "lines gone after their time")

-- 4 fully shielded hit, incoming absorb under the other spelling, Multi-Hit
FIRE("CombatLogDamageShields", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 0, nShield = 500 })
CHECK(txt(newest(2)) == "500" and col(newest(2)) == hex(c2.shield) and chip(newest(2), 1) == nil, "fully shielded hit in shield color")
FIRE("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 2, nDamageAmount = 400, nAbsorbtion = 100 })
CHECK(txt(newest(1)) == "-500" and chip(newest(1), 1) == "100", "incoming hit with minus and absorb chip")
FIRE("CombatLogMultiHit", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 312 })
CHECK(chip(newest(2), 1) == "MULTI", "Multi-Hit chip")

-- 5 merging: three hits of one ability in quick order become one line with x3
G.merge = 2
local before = #lane(2)
for k = 1, 3 do
  FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, splCallingSpell = SPELL, nDamageAmount = 100 })
  NOW = NOW + 0.1
end
CHECK(#lane(2) == before + 1, "three quick hits merged into one line")
CHECK(txt(newest(2)) == "300" and chip(newest(2), 1) == "×3", "merged sum and count chip")
NOW = NOW + 1
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, splCallingSpell = SPELL, nDamageAmount = 100 })
CHECK(txt(newest(2)) == "100", "a later hit starts a new line")
later(10)

-- 6 short numbers, minimum, school colors, overhealing
G.abbrev = 2
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 12345 })
CHECK(txt(newest(2)) == "12,3k", "short number (got " .. txt(newest(2)) .. ")")
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 2000000 })
CHECK(txt(newest(2)) == "2M", "short million (got " .. txt(newest(2)) .. ")")
G.abbrev = 1
G.min = 100
local keep = newest(2)
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 50 })
CHECK(newest(2) == keep, "hits under the minimum hidden")
G.min = 0
G.school = 2
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 70, eDamageType = 4 })
CHECK(col(newest(2)) == "FF3FE0D0", "tech damage in teal")
G.school = 1
G.overheal = 2
FIRE("CombatLogHeal", { unitCaster = PLAYER, unitTarget = OTHER, eCombatResult = 2, nHealAmount = 200, nOverheal = 80 })
CHECK(txt(newest(2)) == "+200" and chip(newest(2), 1) == "(80)", "overhealing chip")
FIRE("CombatLogHeal", { unitCaster = PLAYER, unitTarget = OTHER, eCombatResult = 2, nHealAmount = 200, eEffectType = 118 })
CHECK(col(newest(2)) == hex(c2.shield), "shield heal in shield color")

-- 7 pets, foreign units, junk
FIRE("CombatLogDamage", { unitCaster = PET, unitCasterOwner = PLAYER, unitTarget = MOB, nDamageAmount = 55 })
local petLine, inLine = newest(2), newest(1)
CHECK(txt(petLine) == "55", "pet hit outgoing")
FIRE("CombatLogDamage", { unitCaster = OTHER, unitTarget = MOB, nDamageAmount = 51 })
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, nDamageAmount = 0 })
FIRE("CombatLogDamage", "junk")
CHECK(newest(2) == petLine and newest(1) == inLine, "other units, zero hits and junk ignored")

-- 8 Transference, absorb shield, deflect, immune
FIRE("CombatLogTransference", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 700, nShield = 50,
  tHealData = { { unitHealed = PLAYER, nHealAmount = 120, eVitalType = 1 }, { unitHealed = PLAYER, nHealAmount = 5, eVitalType = 28 } } })
CHECK(txt(newest(2)) == "750" and txt(newest(1)) == "+120", "Transference damage out, heal in")
FIRE("CombatLogAbsorption", { unitCaster = PLAYER, unitTarget = OTHER, nAmount = 800 })
CHECK(txt(newest(2)) == "+800" and col(newest(2)) == hex(c2.absorb), "absorb shield")
FIRE("CombatLogDeflect", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 0 })
CHECK(txt(newest(1)) == "Abgelenkt", "incoming deflect")
FIRE("CombatLogImmunity", { unitCaster = PLAYER, unitTarget = MOB })
CHECK(txt(newest(2)) == "Immun", "outgoing immune")
later(10)

-- 9 alerts
FIRE("UnitEnteredCombat", PLAYER, true)
CHECK(txt(newest(3)) == "+ Kampf" and col(newest(3)) == hex(c3.damage), "entering combat")
FIRE("UnitEnteredCombat", MOB, false)
CHECK(txt(newest(3)) == "+ Kampf", "other units' combat ignored")
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 90, bTargetKilled = true })
CHECK(sticky(3)[1] and txt(sticky(3)[1]) == "Todesstoß: Wrathbone", "killing blow as sticky alert")
FIRE("CombatLogInterrupted", { unitCaster = PLAYER, unitTarget = MOB, splCallingSpell = SPELL })
CHECK(txt(newest(3)) == "Unterbrochen: Mind Stab", "interrupt alert")
FIRE("CombatLogInterrupted", { unitCaster = PLAYER, unitTarget = PLAYER, splCallingSpell = SPELL })
FIRE("CombatLogInterrupted", { unitCaster = MOB, unitTarget = PLAYER, splCallingSpell = SPELL })
CHECK(txt(newest(3)) == "Unterbrochen: Mind Stab" and #lane(3) == 2, "own and enemy interrupts of the player not alerted")
PLAYER.hp = 300
FIRE("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 2, nDamageAmount = 10 })
CHECK(txt(sticky(3)[1]) == "Wenig Leben!", "low health warning")
local n3 = #sticky(3)
FIRE("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 2, nDamageAmount = 10 })
CHECK(#sticky(3) == n3, "low health warns once")
PLAYER.hp = 900
FIRE("CombatLogHeal", { unitCaster = PLAYER, unitTarget = PLAYER, nHealAmount = 600 })
CHECK(not A.lowWarned, "warning resets above half health")
G.combat = 1
FIRE("UnitEnteredCombat", PLAYER, false)
CHECK(txt(newest(3)) ~= "- Kampf", "combat alerts can be switched off")
later(10)

-- 10 every animation keeps lines inside their area
for anim = 1, 5 do
  for align = 1, 3 do
    c2.anim, c2.align = anim, align
    for k = 1, 6 do
      FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 1000 + k, splCallingSpell = SPELL })
      later(0.07)
    end
    for _, en in ipairs(lane(2)) do
      local l, t, r, bb = unpack(en.wnd.anchors)
      CHECK(l >= 0 and r <= c2.width and t >= 0 and bb <= c2.height, "anim " .. anim .. " align " .. align .. " inside the area")
    end
    later(10)
  end
end
CHECK(not TIMER.on, "timer stops when idle")

-- 11 options window: tabs, rows per page, general settings, saving
SLASH("sct")
CHECK(A.options:IsShown(), "options open")
local perPage = {}
for _, r in ipairs(A.rows) do perPage[r.page] = (perPage[r.page] or 0) + 1 end
CHECK(perPage[1] == 6 and perPage[2] == 6 and perPage[3] == 5 and perPage[4] == 10, "rows per page")
CHECK(#A.tabs == 4, "four tabs")
local function shownRows() local n = 0; for _, r in ipairs(A.rows) do if r.wnd.shown then n = n + 1 end end; return n end
CHECK(shownRows() == 6, "page 1 rows shown only")
for _, r in ipairs(A.rows) do
  local _, t, _, bb = unpack(r.wnd.anchors)
  CHECK(bb <= 487 and t >= 150, "row between hint and buttons")
end
CHECK(#lane(1) + #sticky(1) == 7 and #lane(3) + #sticky(3) == 3, "preview fills incoming and alert areas")
A:OnTab(nil, A.tabs[4])
CHECK(shownRows() == 10, "general page rows")
local mergeRow
for idx, f in ipairs(A.rows) do if f.page == 4 and idx == 21 then mergeRow = f end end
A:OnChoice(nil, mergeRow.choices[1])
CHECK(A.config.general.merge == 1, "merge switched off from the options")
A:OnClick(nil, A.options:FindChild("Alerts"))
CHECK(A.side == 3 and A.page == 1, "alert area tab")
A:OnTab(nil, A.tabs[3])
local critRow
for idx, r in ipairs(A.rows) do if idx == 13 then critRow = r end end
A:OnChoice(nil, critRow.choices[8])
CHECK(A.config.areas[3].crit == 8, "alert crit color picked")
local saved = A:OnSave(3)
CHECK(saved.version == 2 and saved.areas[3].crit == 8 and saved.general.merge == 1, "new layout saved")
A:OnRestore(3, saved)
CHECK(A.config.areas[3].crit == 8 and A.config.general.merge == 1, "new layout restored")
A:OnClose()
CHECK(not A.options:IsShown(), "options closed")
print(string.format("%d checks, %d errors", CHECKS, ERRORS))
'''

lua.execute(MOCK)
with open(os.path.join(root, 'BezSCT.lua'), encoding='utf-8') as f:
    lua.execute(f.read())
lua.execute(PLAY)
sys.exit(1 if lua.globals().ERRORS else 0)
