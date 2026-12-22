# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads NexAdmin against mocked Apollo/window APIs, clicks through every page and checks the
# commands it sends (god mode, damage tiers, quick buttons, teleports, items, the command queue),
# the loc formats, the clipboard text, saving and restoring, and that every XML event has a handler.
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..')
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)


def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0',
            'events': {e.get('Name'): e.get('Function') for e in el if e.tag == 'Event'},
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


forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'NexAdmin.xml')).getroot()}
lua.globals().FORMS = tolua(forms)

MOCK = r'''
CHECKS, ERRORS = 0, 0
function CHECK(ok, what)
  CHECKS = CHECKS + 1
  if not ok then ERRORS = ERRORS + 1; print("FAIL: " .. what) end
end
function require() end
SENT, SAID, slash, timers = {}, {}, {}, {}

local Wnd = {}; Wnd.__index = Wnd
local function build(def, parent, owner)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, text = def.text, shown = def.visible,
    parent = parent, owner = owner, children = {}, enabled = true }, Wnd)
  for i = 1, #def.children do w.children[#w.children + 1] = build(def.children[i], w, owner) end
  return w
end
function Wnd:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local f = c:FindChild(n); if f then return f end
  end
end
function Wnd:SetText(t) assert(type(t) == "string", "SetText needs a string in " .. self.name); self.text = t end
function Wnd:GetText() return self.text end
function Wnd:Show(b) self.shown = b and true or false end
function Wnd:IsShown() return self.shown end
function Wnd:Close() self.shown = false end
function Wnd:Invoke() self.shown = true end
function Wnd:SetTextColor(c) assert(type(c) == "string"); self.textColor = c end
function Wnd:SetBGColor(c) assert(type(c) == "string"); self.bg = c end
function Wnd:SetSprite(s) assert(type(s) == "string", "SetSprite needs a string"); self.sprite = s end
function Wnd:SetData(d) self.data = d end
function Wnd:GetData() return self.data end
function Wnd:SetTooltip(t) assert(type(t) == "string"); self.tip = t end
function Wnd:Enable(b) self.enabled = b and true or false end
function Wnd:SetAnchorPoints(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.points = { a, b, c, d } end
function Wnd:SetAnchorOffsets(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.offsets = { a, b, c, d } end
function Wnd:DestroyChildren() self.children = {} end
function Wnd:ArrangeChildrenVert() self.arranged = true end
function Wnd:SetActionData(e, s)
  assert(self.cls == "ActionConfirmButton", "SetActionData on " .. self.cls)
  assert(type(s) == "string"); self.action = { e, s }
end

-- fire an XML event of a control, like a click
function FIRE(w, ev)
  local fn = w.def.events[ev]
  assert(fn, "no " .. ev .. " on " .. w.name)
  assert(type(w.owner[fn]) == "function", "missing handler " .. fn)
  w.owner[fn](w.owner, w, w)
end
function CLICK(w) FIRE(w, "ButtonSignal") end

Apollo = {
  RegisterAddon = function(a) ADDON = a end,
  RegisterSlashCommand = function(c, f, o) slash[c] = { f, o } end,
  RegisterEventHandler = function() end,
  LoadForm = function(doc, name, parent, owner)
    local def = FORMS[name]
    if not def then return nil end
    local w = build(def, nil, owner)
    if type(parent) == "table" and parent.children then w.parent = parent; parent.children[#parent.children + 1] = w end
    return w
  end,
}
SLASH = slash
XmlDoc = { CreateFromFile = function()
  local d = {}
  function d:RegisterCallback(f, o) self.cb = { f, o } end
  function d:IsLoaded() return true end
  DOC = d; return d end }
ApolloTimer = { Create = function(n, r, f, o) local t = { f = f, o = o, on = true }
  function t:Start() self.on = true end; function t:Stop() self.on = false end
  timers[#timers + 1] = t; return t end }
TIMERS = timers
Event_FireGenericEvent = function() end
Print = function(s) SAID[#SAID + 1] = s end
POS = { x = 1234.5678, y = -987.001, z = 42 }
TARGET = nil
GameLib = {
  CodeEnumAddonSaveLevel = { Account = 3 },
  CodeEnumConfirmButtonType = { CopyToClipboard = 19 },
  GetPlayerUnit = function() return { GetPosition = function() return POS end } end,
  GetCurrentWorldId = function() return 426 end,
  GetCurrentZoneMap = function() return { strName = "Thayd", id = 1 } end,
  GetTargetUnit = function() return TARGET end,
}
SAYCH = { GetType = function() return 4 end, Send = function(_, m) SENT[#SENT + 1] = "SAY " .. m end }
ChatSystemLib = { ChatChannel_Say = 4, Command = function(s) SENT[#SENT + 1] = s end,
  GetChannels = function() return { SAYCH } end }
Item = { GetDataFromId = function(id)
  if id == 999999 then return nil end
  return { GetName = function() return "Item " .. id end, GetIcon = function() return "Icon" .. id end,
           GetItemQuality = function() return 4 end } end }
'''
lua.execute(MOCK)
src = open(os.path.join(root, 'NexAdmin.lua'), encoding='utf-8').read()
lua.execute(src)

TEST = r'''
local A = ADDON
A:OnLoad(); A:OnDocLoaded()
local W = A.wndMain
CHECK(W ~= nil, "main window loads")
CHECK(SLASH["nza"] and SLASH["nexadmin"], "slash commands")

-- every event handler named in the XML exists
local function walk(def)
  for ev, fn in pairs(def.events) do CHECK(type(A[fn]) == "function", "handler " .. fn .. " (" .. def.name .. ")") end
  for i = 1, #def.children do walk(def.children[i]) end
end
for _, f in pairs(FORMS) do walk(f) end

local function last() return SENT[#SENT] end
A:OnSlash("nza", ""); CHECK(W:IsShown(), "/nza opens")

-- tabs
CLICK(W:FindChild("TabTele"):FindChild("Btn"))
CHECK(W:FindChild("PageTele"):IsShown() and not W:FindChild("PageAdmin"):IsShown(), "tab Teleports")
CHECK(W:FindChild("TabTele"):FindChild("Bar"):IsShown() and not W:FindChild("TabAdmin"):FindChild("Bar"):IsShown(), "tab bar")
CLICK(W:FindChild("TabAdmin"):FindChild("Btn"))

-- god mode
local god = W:FindChild("GodPanel")
CLICK(god:FindChild("BtnGod")); CHECK(last() == "/c death god on", "god on: " .. tostring(last()))
CHECK(string.find(god:FindChild("State"):GetText(), "AN") == 1, "god state text on")
CLICK(god:FindChild("BtnGod")); CHECK(last() == "/c death god off", "god off")
CLICK(god:FindChild("BtnGodStatus")); CHECK(last() == "/c death status", "god status")

-- damage tiers: no target -> nothing sent
local n = #SENT
CLICK(W:FindChild("Dmg40"):FindChild("Btn")); CHECK(#SENT == n, "damage needs a target")
TARGET = {}
for _, p in ipairs({ 1, 10, 40, 100 }) do
  CLICK(W:FindChild("Dmg" .. p):FindChild("Btn"))
  CHECK(last() == "/c script damage " .. p, "damage " .. p .. ": " .. tostring(last()))
end

-- quick buttons
local grid = W:FindChild("QuickGrid")
CHECK(#grid.children == 9, "nine quick buttons")
CLICK(grid.children[1]:FindChild("Btn")); CHECK(last() == "/c death revive", "quick revive")
CLICK(grid.children[3]:FindChild("Btn")); CHECK(last() == "/c loot pinata kill", "quick pinata")
CHECK(grid.children[6].points[1] > 0.6 and grid.children[4].offsets[2] == 46, "grid layout")

-- custom command, with and without /c
W:FindChild("CustomCmd"):SetText("/c tp npc Dorian"); CLICK(W:FindChild("BtnCustom"))
CHECK(last() == "/c tp npc Dorian", "custom /c stripped once"); CHECK(W:FindChild("CustomCmd"):GetText() == "", "custom box cleared")
W:FindChild("CustomCmd"):SetText("   "); n = #SENT; CLICK(W:FindChild("BtnCustom")); CHECK(#SENT == n, "empty custom ignored")

-- bang mode
CLICK(W:FindChild("BtnMode")); CHECK(W:FindChild("BtnMode"):GetText() ~= "Weg: /c", "mode label")
CLICK(god:FindChild("BtnGod")); CHECK(last() == "SAY !death god on", "bang god: " .. tostring(last()))
CLICK(W:FindChild("BtnMode"))

-- teleports
W:FindChild("TeleName"):SetText("Bank")
CLICK(W:FindChild("HereCell"):FindChild("Btn"))
CHECK(#A.tTele == 1 and A.tTele[1].name == "Bank", "tele saved with name")
CHECK(A.tTele[1].x == "1234.57" and A.tTele[1].y == "-987" and A.tTele[1].z == "42" and A.tTele[1].w == 426, "tele coords rounded")
CLICK(W:FindChild("HereCell"):FindChild("Btn"))
CHECK(A.tTele[2].name == "Thayd #2", "auto name")
W:FindChild("TelePaste"):SetText("Teleport here: /c teleport coordinates -12.5 300 4001.25 1421")
CLICK(W:FindChild("BtnTelePaste"))
CHECK(#A.tTele == 3 and A.tTele[3].x == "-12.5" and A.tTele[3].w == 1421, "paste where line")
W:FindChild("TelePaste"):SetText("1 2 3"); CLICK(W:FindChild("BtnTelePaste"))
CHECK(A.tTele[4].w == nil and A.tTele[4].z == "3", "paste three numbers, no world")
W:FindChild("TelePaste"):SetText("hallo"); CLICK(W:FindChild("BtnTelePaste")); CHECK(#A.tTele == 4, "bad paste ignored")
local list = W:FindChild("TeleList")
CHECK(#list.children == 4 and not W:FindChild("PageTele"):FindChild("Empty"):IsShown(), "tele rows")
CLICK(list.children[1]:FindChild("GoCell"):FindChild("Btn"))
CHECK(last() == "/c teleport coordinates 1234.57 -987 42 426", "tele go: " .. tostring(last()))
CLICK(list.children[4]:FindChild("GoCell"):FindChild("Btn"))
CHECK(last() == "/c teleport coordinates 1 2 3", "tele go without world")
local nameBox = list.children[2]:FindChild("Name"); nameBox:SetText("Markt"); FIRE(nameBox, "EditBoxChanged")
CHECK(A.tTele[2].name == "Markt", "rename")
CLICK(W:FindChild("TeleList").children[2]:FindChild("BtnUp")); CHECK(A.tTele[1].name == "Markt", "move up")
CLICK(W:FindChild("TeleList").children[1]:FindChild("BtnDel")); CHECK(#A.tTele == 3 and A.tTele[1].name == "Bank", "delete")

-- locs
POS = { x = 10, y = 20.5, z = -30.25 }
CLICK(W:FindChild("AddCell"):FindChild("Btn"))
A:OnSlash("nza", "loc")
CHECK(#A.tLocs == 2, "two locs")
local ll = W:FindChild("LocList")
CHECK(ll.children[1]:FindChild("Text"):GetText() == "10 20.5 -30.25", "loc format 1")
local expect = { "10, 20.5, -30.25", "{10, 20.5, -30.25}", "/c teleport coordinates 10 20.5 -30.25 426", "10 20.5 -30.25" }
for _, e in ipairs(expect) do
  CLICK(W:FindChild("BtnLocFmt"))
  local got = W:FindChild("LocList").children[1]:FindChild("Text"):GetText()
  CHECK(got == e, "loc format: " .. got)
end
local copy = W:FindChild("LocList").children[2]:FindChild("BtnCopy")
FIRE(copy, "MouseEnter"); CHECK(copy.action and copy.action[1] == 19 and copy.action[2] == "10 20.5 -30.25", "copy one")
local all = W:FindChild("BtnLocCopyAll"); FIRE(all, "MouseEnter")
CHECK(all.action[2] == "10 20.5 -30.25\n10 20.5 -30.25", "copy all")
FIRE(copy, "StringCopiedToClipboard"); CHECK(string.find(W:FindChild("Status"):GetText(), "Zwischenablage"), "copied status")
CLICK(W:FindChild("LocList").children[1]:FindChild("BtnToTele"))
CHECK(#A.tTele == 4 and A.tTele[4].x == "10" and A.tTele[4].w == 426, "loc to tele")
CLICK(W:FindChild("LocList").children[1]:FindChild("BtnDel")); CHECK(#A.tLocs == 1, "loc delete")
for i = 1, 60 do A:OnLocAdd() end; CHECK(#A.tLocs == 50, "loc cap")
CLICK(W:FindChild("BtnLocClear")); CHECK(#A.tLocs == 0 and W:FindChild("PageLoc"):FindChild("Empty"):IsShown(), "loc clear")

-- items
W:FindChild("ItemId"):SetText("12345"); FIRE(W:FindChild("ItemId"), "EditBoxChanged")
CHECK(W:FindChild("Preview"):FindChild("Name"):GetText() == "Item 12345", "item preview")
W:FindChild("ItemCount"):SetText("5"); CLICK(W:FindChild("QuickCell"):FindChild("Btn"))
CHECK(last() == "/c item add 12345 5", "quick item: " .. tostring(last()))
W:FindChild("ItemCount"):SetText("abc"); CLICK(W:FindChild("QuickCell"):FindChild("Btn"))
CHECK(last() == "/c item add 12345", "bad count -> 1")
W:FindChild("ItemCount"):SetText("5000"); CLICK(W:FindChild("QuickCell"):FindChild("Btn"))
CHECK(last() == "/c item add 12345 999", "count capped")
W:FindChild("Input"):SetText("/c item add 1 2\n!item add 999999\n77\n/c item add 1 3\nfoo")
CLICK(W:FindChild("BtnRead"))
CHECK(#A.tItems == 3 and A.tItems[1].count == 2, "item parse")
local il = W:FindChild("ItemList")
CHECK(il.children[2]:FindChild("Name"):GetText() == "Unbekanntes Item  (#999999)", "unknown item row")
CLICK(il.children[1]:FindChild("BtnGet")); CHECK(last() == "/c item add 1 2", "get one")
CLICK(W:FindChild("BtnGetAll")); CHECK(last() == "/c item add 999999", "get all first tick")
local t = TIMERS[1]; CHECK(t.on, "queue timer runs")
A[t.f](A); CHECK(last() == "/c item add 77", "second tick")
A[t.f](A); CHECK(not t.on, "queue done")
CHECK(W:FindChild("ItemList").children[3]:FindChild("BtnGet"):GetText() == "Geholt", "row marked")

-- Gebiete (Hauptstädte/Zonen + Instanzen)
CLICK(W:FindChild("TabZones"):FindChild("Btn"))
CHECK(W:FindChild("PageZones"):IsShown() and not W:FindChild("PageItem"):IsShown(), "tab Gebiete")
local zgrid = W:FindChild("ZoneQuickGrid")
CHECK(#zgrid.children == 4, "four zone quick buttons")
CLICK(zgrid.children[1]:FindChild("Btn")); CHECK(last() == "/c teleport transmat Thayd", "zone quick Thayd: " .. tostring(last()))
CLICK(zgrid.children[2]:FindChild("Btn")); CHECK(last() == "/c teleport transmat Illium", "zone quick Illium")
W:FindChild("ZoneName"):SetText("  Skywatch  "); CLICK(W:FindChild("BtnZoneGo"))
CHECK(last() == "/c teleport transmat Skywatch", "zone go: " .. tostring(last()))
W:FindChild("ZoneName"):SetText(""); n = #SENT; CLICK(W:FindChild("BtnZoneGo")); CHECK(#SENT == n, "zone go needs a name")
CLICK(W:FindChild("BtnZoneHere")); CHECK(last() == "/c teleport transmat", "zone here lists current world")

local il2 = W:FindChild("InstList")
CHECK(#il2.children == 25, "25 instance rows")
CHECK(il2.children[1]:FindChild("Name"):GetText() == "Infestation", "first instance row")
CHECK(il2.children[1]:FindChild("Info"):GetText() == "Expedition  ·  Welt 1232", "first instance info")
CLICK(il2.children[1]:FindChild("BtnNormal")); CHECK(last() == "/c instance enter 1232", "instance enter: " .. tostring(last()))
CLICK(il2.children[1]:FindChild("BtnVet")); CHECK(last() == "/c instance enter 1232 veteran", "instance enter veteran")
-- jede Welt-ID kommt nur einmal vor, kein Tippfehler-Duplikat
local seen = {}
for _, inst in ipairs(A._INSTANCES) do
  CHECK(not seen[inst.world], "world id " .. inst.world .. " not duplicated")
  seen[inst.world] = true
end
CHECK(#A._INSTANCES == 25, "25 instances in data")
CLICK(W:FindChild("TabAdmin"):FindChild("Btn"))

-- Befehle: mehrere Zeilen einfuegen, dann einzeln durchklicken
CLICK(W:FindChild("TabCmds"):FindChild("Btn"))
CHECK(W:FindChild("PageCmds"):IsShown() and not W:FindChild("PageZones"):IsShown(), "tab Befehle")
local cp = W:FindChild("PageCmds")
CHECK(cp:FindChild("CmdCount"):GetText() == "0 / 0", "cmd count empty")
CHECK(not cp:FindChild("BtnCmdNext").enabled, "next disabled when empty")
W:FindChild("CmdInput"):SetText("death revive\n# Kommentar\n\n!event advance 420 1731 9\nscript where")
CLICK(W:FindChild("BtnCmdRead"))
CHECK(#A.tCmds == 3, "three commands read, comment/blank skipped")
CHECK(cp:FindChild("CmdCount"):GetText() == "0 / 3", "count after read")
CHECK(cp:FindChild("CmdCurrent"):GetText() == "Als Nächstes:  death revive", "shows next command")
CHECK(cp:FindChild("CmdNext"):GetText() == "Danach:  !event advance 420 1731 9", "shows the one after")
CHECK(not cp:FindChild("BtnCmdBack").enabled, "back disabled at start")
local cl = cp:FindChild("CmdList")
CHECK(#cl.children == 3 and cl.children[1]:FindChild("Mark"):GetText() == "▶", "current row marked")
CLICK(cp:FindChild("NextCell"):FindChild("BtnCmdNext"))
CHECK(last() == "/c death revive", "cmd next sends: " .. tostring(last()))
CHECK(cp:FindChild("CmdCount"):GetText() == "1 / 3", "count after one")
CHECK(cp:FindChild("CmdList").children[1]:FindChild("Mark"):GetText() == "✓", "sent row checked")
CLICK(cp:FindChild("BtnCmdSkip"))
CHECK(last() == "/c death revive", "skip does not send")
CHECK(cp:FindChild("CmdCount"):GetText() == "2 / 3", "count after skip")
CLICK(cp:FindChild("BtnCmdBack"))
CHECK(cp:FindChild("CmdCount"):GetText() == "1 / 3", "back moves pointer back")
CHECK(cp:FindChild("CmdCurrent"):GetText() == "Als Nächstes:  !event advance 420 1731 9", "back shows skipped command again")
CLICK(cp:FindChild("NextCell"):FindChild("BtnCmdNext"))
CHECK(last() == "/c event advance 420 1731 9", "resend after back: " .. tostring(last()))
CLICK(cp:FindChild("NextCell"):FindChild("BtnCmdNext"))
CHECK(last() == "/c script where", "last command sent")
CHECK(cp:FindChild("CmdCount"):GetText() == "3 / 3", "all sent")
CHECK(cp:FindChild("CmdCurrent"):GetText() == "Alle Befehle gesendet.", "done message")
CHECK(not cp:FindChild("BtnCmdNext").enabled, "next disabled when done")
CLICK(cp:FindChild("BtnCmdClear"))
CHECK(#A.tCmds == 0 and W:FindChild("CmdInput"):GetText() == "", "clear empties list and box")
CHECK(cp:FindChild("Empty"):IsShown(), "empty hint shown")
CLICK(W:FindChild("TabAdmin"):FindChild("Btn"))

-- save / restore
local s = A:OnSave(3)
CHECK(A:OnSave(1) == nil, "only account save")
local B = getmetatable(A).__index:new()
B:OnRestore(3, s)
CHECK(#B.tTele == 4 and B.tTele[1].name == "Bank" and B.nLocFmt == A.nLocFmt, "restore")
B:OnRestore(3, { nLocFmt = 99, nPage = "x" }); CHECK(B.nLocFmt == 1 and B.nPage == 1 and #B.tTele == 0, "restore junk")

-- slash toggles
A:OnSlash("nza", ""); CHECK(not W:IsShown(), "/nza closes")
'''
lua.execute(TEST)
g = lua.globals()
print(f"{g.CHECKS} checks, {g.ERRORS} errors")
sys.exit(1 if g.ERRORS else 0)
