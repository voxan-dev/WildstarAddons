# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads BezSCT against mocked Apollo/window APIs and feeds it combat log events: plain hits,
# crits, shield and absorb hits, Multi-Hits, shield heals, Transference and absorb shields.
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
local function unit(name) return { name = name } end
PLAYER, MOB, OTHER, PET = unit("Hero"), unit("Wrathbone"), unit("Someone"), unit("Bot")
SPELL = { GetIcon = function() return "Icon_Sword" end, GetName = function() return "Mind Stab" end }
GameLib = {
  CodeEnumAddonSaveLevel = { Account = 3, Character = 2 },
  CodeEnumCombatResult = { Avoid = 0, Critical = 1, Hit = 2 },
  CodeEnumVital = { Health = 1, ShieldCapacity = 3, Focus = 28 },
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
-- A 1.3.0 save without the new keys, plus junk that must be refused.
A:OnRestore(3, { { x = -500, y = -100, damage = 2, size = 4 }, { critsize = 9, shield = 0, crit = 5 } })
A.doc.cb[2][A.doc.cb[1]](A.doc.cb[2])
local c1, c2 = A.config[1], A.config[2]
CHECK(c1.damage == 2 and c1.size == 4 and c1.x == -500, "old settings kept")
CHECK(c1.crit == 7 and c1.critsize == 2 and c1.shield == 4 and c1.absorb == 6, "new settings get defaults")
CHECK(c2.critsize == 2 and c2.shield == 4 and c2.crit == 5, "out-of-range values refused, valid ones taken")
for _, ev in ipairs({ "CombatLogDamage", "CombatLogDamageShields", "CombatLogMultiHit", "CombatLogMultiHitShields",
    "CombatLogTransference", "CombatLogHeal", "CombatLogMultiHeal", "CombatLogAbsorption" }) do
  CHECK(HANDLES(ev), "listens to " .. ev)
end
CHECK(REMOVED.DamageOrHealingDone and REMOVED.FloaterMultiHit, "FloatText numbers suppressed")

local function lane(i) return A.lanes[i].active end
local function newest(i) return lane(i)[1] end
local function txt(e) return e.wnd:FindChild("Text").text end
local function col(e) return e.wnd:FindChild("Text").color end
local function chip(e, n) local b = e.wnd:FindChild("Chip" .. n); return b.shown and b:FindChild("Caption").text or nil, b.bg end
local colors = { "FF746D", "FFD468", "67F5A5", "76DEFF", "FFFFFF", "C39AFF", "FF9C53", "FF94CB", "42F0DF" }
local function hex(i) return "FF" .. colors[i] end

-- 1 plain outgoing hit that partly hit the shield and an absorb
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, splCallingSpell = SPELL,
  nDamageAmount = 900, nShield = 300, nAbsorption = 120 })
local e = newest(2)
CHECK(txt(e) == "1320", "hit shows the whole hit (got " .. txt(e) .. ")")
CHECK(col(e) == hex(c2.damage), "plain hit in damage color")
local a, abg = chip(e, 1); local b, bbg = chip(e, 2)
CHECK(a == "300" and abg:sub(3) == colors[c2.shield], "shield chip")
CHECK(b == "120" and bbg:sub(3) == colors[c2.absorb], "absorb chip")
CHECK(not e.wnd:FindChild("Flash").shown and not e.flash, "no crit flash on a plain hit")
CHECK(e.wnd:FindChild("Name").text == "Mind Stab" and e.wnd:FindChild("Icon").sprite == "Icon_Sword", "name and icon")

-- 2 outgoing crit
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, splCallingSpell = SPELL, nDamageAmount = 2496 })
e = newest(2)
CHECK(txt(e) == "2496", "crit has no ! (color, size and flash mark it)")
CHECK(col(e) == hex(c2.crit), "crit in crit color")
CHECK(e.wnd:FindChild("Flash").shown and e.wnd:FindChild("RailL").shown and e.wnd:FindChild("RailR").shown, "crit flash and rails")
CHECK(e.wnd:FindChild("Text").font == "CRB_Interface16_B", "crit font two steps larger (got " .. tostring(e.wnd:FindChild("Text").font) .. ")")
CHECK(e.h > lane(2)[2].h, "crit line taller than a plain line")
local bg0 = e.wnd:FindChild("Flash").bg
NOW = NOW + 0.1; TICK()
local x1 = e.wnd.anchors[1]
NOW = NOW + 0.4; TICK()
local bg1 = e.wnd:FindChild("Flash").bg
CHECK(tonumber(bg1:sub(1, 2), 16) < tonumber(bg0:sub(1, 2), 16), "crit flash fades")
CHECK(e.wnd.anchors[1] == e.x and x1 ~= e.x, "crit shakes and then settles")
c2.critsize = 4
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, nDamageAmount = 10 })
CHECK(newest(2).wnd:FindChild("Text").font == "CRB_HeaderGigantic_O" and newest(2).h == 60, "Mega crit font")
c2.critsize = 1
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 1, nDamageAmount = 10 })
CHECK(newest(2).wnd:FindChild("Text").font == "CRB_Interface14_B", "Normal crit size keeps the font")
c2.critsize = 2

-- 3 hit fully taken by the shield
FIRE("CombatLogDamageShields", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 0, nShield = 500 })
e = newest(2)
CHECK(txt(e) == "500" and col(e) == hex(c2.shield), "fully shielded hit in shield color")
CHECK(chip(e, 1) == nil, "no chip that repeats the number")

-- 4 incoming hit, absorb under the other spelling
FIRE("CombatLogDamage", { unitCaster = MOB, unitTarget = PLAYER, eCombatResult = 2, nDamageAmount = 400, nAbsorbtion = 100 })
e = newest(1)
CHECK(txt(e) == "-500" and chip(e, 1) == "100", "incoming hit with minus and absorb chip (nAbsorbtion)")
CHECK(col(e) == hex(c1.damage), "incoming hit in incoming damage color")

-- 5 Multi-Hit
FIRE("CombatLogMultiHit", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 312 })
e = newest(2)
CHECK(txt(e) == "312" and chip(e, 1) == "MULTI", "Multi-Hit chip")

-- 6 pet hit counts as outgoing, others ignored
FIRE("CombatLogDamage", { unitCaster = PET, unitCasterOwner = PLAYER, unitTarget = MOB, nDamageAmount = 50 })
local petLine, inLine = newest(2), newest(1)
CHECK(txt(petLine) == "50", "pet hit outgoing")
FIRE("CombatLogDamage", { unitCaster = OTHER, unitTarget = MOB, nDamageAmount = 51 })
FIRE("CombatLogDamage", { unitCaster = PLAYER, unitTarget = MOB, nDamageAmount = 0 })
FIRE("CombatLogDamage", "junk")
CHECK(newest(2) == petLine and newest(1) == inLine, "other units, zero hits and junk ignored")

-- 7 heals
FIRE("CombatLogHeal", { unitCaster = PLAYER, unitTarget = PLAYER, eCombatResult = 1, nHealAmount = 536, eEffectType = 10, splCallingSpell = SPELL })
e = newest(1)
CHECK(txt(e) == "+536" and col(e) == hex(c1.heal) and e.flash, "crit self-heal incoming, heal color, flash")
FIRE("CombatLogHeal", { unitCaster = PLAYER, unitTarget = OTHER, eCombatResult = 2, nHealAmount = 200, eEffectType = 118 })
e = newest(2)
CHECK(txt(e) == "+200" and col(e) == hex(c2.shield), "shield heal in shield color")
FIRE("CombatLogMultiHeal", { unitCaster = PLAYER, unitTarget = OTHER, eCombatResult = 2, nHealAmount = 90 })
CHECK(chip(newest(2), 1) == "MULTI", "Multi-Heal chip")

-- 8 Transference: damage out, heal in
local before1, before2 = newest(1), newest(2)
FIRE("CombatLogTransference", { unitCaster = PLAYER, unitTarget = MOB, eCombatResult = 2, nDamageAmount = 700, nShield = 50,
  tHealData = { { unitHealed = PLAYER, nHealAmount = 120, eVitalType = 1 }, { unitHealed = PLAYER, nHealAmount = 5, eVitalType = 28 } } })
CHECK(newest(2) ~= before2 and txt(newest(2)) == "750", "Transference damage outgoing")
CHECK(newest(1) ~= before1 and txt(newest(1)) == "+120", "Transference heal incoming, focus left out")

-- 9 absorb shield placed
FIRE("CombatLogAbsorption", { unitCaster = PLAYER, unitTarget = OTHER, nAmount = 800 })
e = newest(2)
CHECK(txt(e) == "+800" and col(e) == hex(c2.absorb), "absorb shield in absorb color")

-- 10 width stays inside the lane even with long names
for _, l in ipairs({ 1, 2 }) do
  for _, en in ipairs(lane(l)) do CHECK(en.width <= A.config[l].width and en.x >= 0, "entry fits lane") end
end

-- 11 lines expire
NOW = NOW + 10; TICK()
CHECK(#lane(1) == 0 and #lane(2) == 0, "lines gone after their time")
CHECK(not TIMER.on, "timer stops when idle")

-- 12 options and preview
SLASH("sct")
CHECK(A.options:IsShown(), "options open")
CHECK(#A.rows == 14, "14 settings rows (got " .. #A.rows .. ")")
CHECK(#lane(1) == 5 and #lane(2) == 5, "preview shows five sample lines per lane")
local crits = 0
for _, en in ipairs(lane(2)) do if en.flash then crits = crits + 1 end end
CHECK(crits == 2, "preview has a damage crit and a heal crit")
A:OnClick(nil, A.options:FindChild("Outgoing"))
local critRow
for idx, r in ipairs(A.rows) do if #r.choices == 9 and idx == 9 then critRow = r end end
CHECK(critRow ~= nil, "crit color row has swatches")
A:OnChoice(nil, critRow.choices[3])
CHECK(A.config[2].crit == 3, "crit color picked")
local saved = A:OnSave(3)
CHECK(saved[2].crit == 3 and saved[1].shield == 4 and saved[1].critsize == 2, "new settings saved")
A:OnClose()
CHECK(not A.options:IsShown(), "options closed")
print(string.format("%d checks, %d errors", CHECKS, ERRORS))
'''

lua.execute(MOCK)
with open(os.path.join(root, 'BezSCT.lua'), encoding='utf-8') as f:
    lua.execute(f.read())
lua.execute(PLAY)
sys.exit(1 if lua.globals().ERRORS else 0)
