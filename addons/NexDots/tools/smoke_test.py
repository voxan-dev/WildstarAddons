# Smoke test without the game:  python3 tools/smoke_test.py      (needs: pip install lupa)
#                    also against GuardMiniMap:  python3 tools/smoke_test.py path/to/GuardMiniMap.lua
#
# Runs NexDots in Lua 5.1 against a mocked client API. The minimap is not a mock: the drawing
# methods are the real ones of ForgeUI_MiniMap and CandyUI_Minimap from this repository, both
# of which descend from Carbine's MiniMap. Only the native map window is a recorder.
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(HERE)
ADDONS = os.path.dirname(ADDON)
read = lambda *p: open(os.path.join(*p), encoding='utf-8-sig').read()

MOCK = r'''
ERRORS = 0
function CHECK(b, s) if b then print("ok   " .. s) else ERRORS = ERRORS + 1; print("FAIL " .. s) end end
function require() end
-- unknown globals and enums of the minimap files answer with an endless table
local tAny = {}
local function Any() return setmetatable({}, tAny) end
tAny.__index = function(t, k) local v = Any(); rawset(t, k, v); return v end
tAny.__call = function() return Any() end

ADDONS, SLASH, EVENTS, CHAT, TIMERS, MENU = {}, {}, {}, {}, {}, {}
Apollo = setmetatable({
  GetAddon = function(s) return ADDONS[s] end,
  GetString = function(s) return s end,
  GetConsoleVariable = function() if rawget(_G, "LANGID") then return LANGID end end,   -- no value at all, like the client while loading
  RegisterAddon = function(a, _, _, deps) REGISTERED, DEPS = a, deps; if rawget(_G, "ADDONNAME") then ADDONS[ADDONNAME] = a end end,
  RegisterSlashCommand = function(c, f, o) assert(o[f]); SLASH[c] = function(s) o[f](o, c, s) end end,
  RegisterEventHandler = function(e, f, o) assert(o[f], f); EVENTS[e] = function(...) return o[f](o, ...) end end,
  LoadSprites = function(f, n) SPRITES = n end,
  LoadForm = function(doc, name, parent, handler) return LOADFORM(name, parent, handler) end,
}, tAny)
ApolloColor = { new = function(s) return s end }
ApolloTimer = { Create = function(_, _, f, o) assert(o[f], f); local t = { Fire = function() o[f](o) end, Start = function() end, Stop = function() end }; TIMERS[f] = t; return t end }
CColor = { new = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end }
XmlDoc = { CreateFromFile = function() return { IsLoaded = function() return true end } end }
ChatSystemLib = { ChatChannel_System = 1, PostOnChannel = function(_, s) CHAT[#CHAT + 1] = s end }
function Event_FireGenericEvent(e, n, t) if e == "InterfaceMenuList_NewAddOn" then MENU[n] = t end end
function String_GetWeaselString(s) return s end
GameLib = setmetatable({
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumAddonSaveLevel = { General = 1, Account = 2, Realm = 3, Character = 4 },
  GetPlayerUnit = function() return PLAYER end, GetTargetUnit = function() return rawget(_G, "TARGET") end,
  GetCurrentZoneMap = function() return { id = 5 } end,
}, tAny)
Unit = setmetatable({ CodeEnumDisposition = { Hostile = 0, Neutral = 1, Friendly = 2 } }, tAny)
GROUP = {}
GroupLib = {
  InGroup = function() return #GROUP > 0 end, GetMemberCount = function() return #GROUP end,
  GetUnitForGroupMember = function(i) return GROUP[i] and GROUP[i].unit end,
  GetGroupMember = function(i) return GROUP[i] and { eClassId = GROUP[i].class, bIsOnline = true, strCharacterName = "M" .. i } end,
}
setmetatable(_G, tAny)

local nId = 0
function UNIT(t)
  nId = nId + 1
  t.id = nId; t.type = t.type or "Player"
  local u = { t = t }
  function u:GetId() return t.id end
  function u:IsValid() return not t.gone end
  function u:GetType() return t.type end
  function u:GetName() return t.name or "U" .. t.id end
  function u:GetClassId() return t.class end
  function u:IsInYourGroup() return t.group == true end
  function u:IsFriend() return t.friend == true end
  function u:IsAccountFriend() return t.account == true end
  function u:GetDispositionTo() return t.hostile and 0 or t.neutral and 1 or 2 end
  function u:IsVisibleOnCurrentZoneMinimap() return not t.hidden end
  function u:IsACharacter() return t.type == "Player" end
  function u:IsRival() return false end
  function u:IsDead() return false end
  function u:IsPvpFlagged() return t.flagged == true end
  function u:GetDifficulty() return t.difficulty or 0 end
  function u:GetRewardInfo() return nil end
  function u:GetPlayerPathType() return 0 end
  function u:GetPosition() return { x = 0, y = 0, z = 0 } end
  function u:GetMiniMapMarkers() return t.markers end
  function u:GetActivationState() return {} end
  return u
end
PLAYER = UNIT{ class = 1 }

-- recorder in place of the native map window: UNITS[id][icon] = { info, options }
UNITS, OBJECTS, NOBJ = {}, {}, 0
WNDMAP = {
  RemoveUnit = function(_, u) UNITS[u:GetId()] = nil end,
  AddUnit = function(_, u, eType, tInfo, tOpt) local id = u:GetId(); UNITS[id] = UNITS[id] or {}; table.insert(UNITS[id], { icon = tInfo.strIcon, info = tInfo, opt = tOpt, eType = eType }); return id end,
  RemoveObject = function(_, i) OBJECTS[i] = nil end,
  AddObject = function(_, eType, loc, name, tInfo, tOpt) NOBJ = NOBJ + 1; OBJECTS[NOBJ] = { icon = tInfo.strIcon, info = tInfo, opt = tOpt }; return NOBJ end,
}
function LAST(u) local t = UNITS[u:GetId()]; return t and t[#t] end
function ICONS(u) local s = {}; for _, t in ipairs(UNITS[u:GetId()] or {}) do s[#s + 1] = t.icon end; return table.concat(s, "|") end

function SETUP_MINIMAP(strName, cls)
  local mm = setmetatable({}, { __index = cls })
  mm.wndMiniMap, mm.tUnitsShown, mm.tUnitsHidden, mm.tGroupMembers = WNDMAP, {}, {}, {}
  mm.GetToggledIconState = function() return true end
  mm.db = { profile = { tToggledIcons = {} } }
  mm.eObjectTypeGroupMember, mm.eObjectTypeFriend, mm.eObjectTypeHostile = 101, 102, 103
  mm.tMinimapMarkerInfo = {
    GroupMember = { nOrder = 1, objectType = 101, strIcon = "smiley", bFixedSizeLarge = true, bNeverShowOnEdge = false },
    Friend = { nOrder = 2, objectType = 102, strIcon = "friendicon", bNeverShowOnEdge = true, bFixedSizeMedium = true },
    Rival = { nOrder = 3, strIcon = "rivalicon", bFixedSizeMedium = true },
    Hostile = { nOrder = 150, objectType = 103, strIcon = "hostiledot", bNeverShowOnEdge = true, crObject = "red" },
  }
  ADDONS[strName] = mm
  return mm
end

-- windows
local W = {}; W.__index = W
function NEWWIN(name) return setmetatable({ name = name, kids = {}, shown = false }, W) end
function W:FindChild(n) for _, c in ipairs(self.kids) do if c.name == n then return c end; local r = c:FindChild(n); if r then return r end end end
function W:SetText(s) assert(type(s) == "string", self.name); self.text = s end
function W:GetText() return self.text or "" end
function W:SetData(d) self.data = d end
function W:GetData() return self.data end
function W:SetCheck(b) assert(type(b) == "boolean"); self.checked = b end
function W:IsChecked() return self.checked end
function W:IsShown() return self.shown end
function W:Invoke() self.shown = true end
function W:Close() self.shown = false end
function W:SetBGColor(c) self.bg = c end
function W:SetColor(c) self.color = c end
function W:SetAnchorOffsets() end
'''

PLAY = r'''
local ACC = 2
local Dots, mm = REGISTERED, MM
CHECK(DEPS[1] == "MiniMap" and Dots:OnDependencyError("MiniMap", "x") == true, "loads even if the stock minimap is replaced")
local tStock = {}
for k, v in pairs(mm.tMinimapMarkerInfo) do tStock[k] = v end
Dots:OnLoad()
CHECK(SPRITES == "NexDots" and MENU.NexDots ~= nil and Dots.strMiniMapName == NAME, "loaded, menu entry, hooked " .. NAME)

-- the reported problem
local uFriend = UNIT{ class = 3, friend = true, markers = { "Friend" } }
mm:HandleUnitCreated(uFriend)
CHECK(ICONS(uFriend) == "NexDots:Dot" and LAST(uFriend).info.crObject.b == 1, "friend outside the group: dot in class color")
CHECK(LAST(uFriend).opt.bFixedSizeSmall == true and not LAST(uFriend).opt.bFixedSizeMedium, "friend dot has the small size")
local uAcc = UNIT{ class = 4, account = true, markers = { "Friend" } }
mm:HandleUnitCreated(uAcc)
CHECK(ICONS(uAcc) == "NexDots:Dot", "account friend: dot")
local uBoth = UNIT{ class = 5, group = true, friend = true, markers = { "GroupMember", "Friend" } }
mm:HandleUnitCreated(uBoth)
CHECK(ICONS(uBoth) == "NexDots:Dot" and LAST(uBoth).eType == 101, "friend inside the group: exactly one dot, the group marker")

-- raid: 40 members, in range and out of range
GROUP = { { class = 1, unit = PLAYER } }
local karClasses = { 1, 2, 3, 4, 5, 7 }
for i = 2, 40 do
  local c = karClasses[i % 6 + 1]
  GROUP[i] = { class = c, unit = i <= 20 and UNIT{ class = c, group = true, markers = { "GroupMember" } } or nil }
  mm.tGroupMembers[i] = { nIndex = i, strName = "M" .. i, tWorldLoc = { x = 1, y = 1, z = 1 }, tZoneMap = { id = 5 } }
end
Dots:Refresh()
local nDots = 0
for i = 2, 20 do if ICONS(GROUP[i].unit) == "NexDots:Dot" then nDots = nDots + 1 end end
CHECK(nDots == 19, "raid members in range: 19 dots")
if mm.DrawGroupMember then
  local n = 0
  for _, o in pairs(OBJECTS) do if o.icon == "NexDots:Dot" then n = n + 1 end end
  CHECK(n == 20, "raid members out of range: 20 dots (" .. n .. ")")
end

-- PvP
local uEnemy = UNIT{ class = 7, hostile = true, markers = { "Hostile" } }
mm:HandleUnitCreated(uEnemy)
CHECK(ICONS(uEnemy) == "NexDots:Diamond", "enemy player: diamond")
local uDuel = UNIT{ class = 2, hostile = true, friend = true, markers = { "Friend", "Hostile" } }
mm:HandleUnitCreated(uDuel)
CHECK(ICONS(uDuel) == "NexDots:Diamond", "hostile friend: one diamond, not a dot")
local uMob = UNIT{ type = "NonPlayer", class = 0, hostile = true, markers = { "Hostile" } }
mm:HandleUnitCreated(uMob)
CHECK(ICONS(uMob) == "hostiledot", "hostile NPC keeps its red dot")
local uStranger = UNIT{ class = 2, markers = {} }
mm:HandleUnitCreated(uStranger)
CHECK(ICONS(uStranger) == "", "players without a marker are not added")
local uRival = UNIT{ class = 2, markers = { "Rival" } }
mm:HandleUnitCreated(uRival)
CHECK(ICONS(uRival) == "rivalicon", "rival keeps its icon")

for k, v in pairs(tStock) do CHECK(mm.tMinimapMarkerInfo[k] == v, "stock marker restored: " .. k) end
CHECK(rawget(mm, "GetDefaultUnitInfo") == nil, "GetDefaultUnitInfo restored")

-- an error inside the minimap still restores everything
uFriend.IsVisibleOnCurrentZoneMinimap = function() error("boom") end
CHECK(not pcall(mm.HandleUnitCreated, mm, uFriend) and mm.tMinimapMarkerInfo.Friend == tStock.Friend and rawget(mm, "GetDefaultUnitInfo") == nil, "restored after an error")
uFriend.IsVisibleOnCurrentZoneMinimap = function() return true end
mm:HandleUnitCreated(uFriend)

-- switches redraw at once
SLASH.nexdots("friends")
CHECK(ICONS(uFriend) == "friendicon", "/nexdots friends off: stock icon")
CHECK(ICONS(uBoth) == "NexDots:Dot", "... group friend stays a dot")
SLASH.nexdots("friends"); SLASH.nexdots("enemies")
CHECK(ICONS(uFriend) == "NexDots:Dot" and ICONS(uEnemy) == "hostiledot", "/nexdots enemies off: stock marker")
SLASH.nexdots("enemies"); SLASH.nexdots("off")
CHECK(ICONS(uFriend) == "friendicon" and ICONS(uEnemy) == "hostiledot" and ICONS(GROUP[2].unit) == "smiley", "/nexdots off: everything stock")
SLASH.nexdots("on"); SLASH.nexdots("medium")
CHECK(LAST(uFriend).opt.bFixedSizeMedium == true and not LAST(uFriend).opt.bFixedSizeSmall, "/nexdots medium")
SLASH.nexdots("normal")
CHECK(not LAST(uFriend).opt.bFixedSizeMedium and not LAST(uFriend).opt.bFixedSizeSmall, "/nexdots normal: friend scales like the group")
SLASH.nexdots("color esper 00ff00")
CHECK(LAST(uFriend).info.crObject.g == 1 and LAST(uFriend).info.crObject.b == 0, "/nexdots color")
TARGET = uFriend; SLASH.nexdots("target")
CHECK(CHAT[#CHAT]:find("Friend") ~= nil, "/nexdots target: " .. CHAT[#CHAT])
TARGET = nil; SLASH.nexdots("target"); SLASH.nexdots("status"); SLASH.nexdots("colors"); SLASH.nexdots("rehook")

-- window
SLASH.nexdots("")
local w = Dots.wndMain
CHECK(w and w:IsShown() and #w:FindChild("ClassList").kids == 6, "window opens with six classes")
local c = w:FindChild("FriendsCheck"); c.checked = false; Dots:OnFriendsToggle(c, c)
CHECK(ICONS(uFriend) == "friendicon", "window: friends off")
c.checked = true; Dots:OnFriendsToggle(c, c)
c = w:FindChild("EnemiesCheck"); c.checked = false; Dots:OnEnemiesToggle(c, c)
CHECK(ICONS(uEnemy) == "hostiledot", "window: enemies off")

-- languages
CHECK(Dots.L == Dots:GetStrings().en, "no language from the client: English")
Dots:OnLangBtn()
CHECK(w:FindChild("LangBtn"):GetText() == "Sprache: Deutsch" and w:FindChild("FriendsCheck"):GetText():find("Freunde"), "language button")
SLASH.nexdots("lang fr")
CHECK(w:FindChild("ResetBtn"):GetText() == "Couleur par défaut", "/nexdots lang fr")
SLASH.nexdots("lang xx")
CHECK(Dots.tSettings.strLang == "fr", "unknown language refused")
local function Ph(s) local r = ""; for p in s:gmatch("%%s") do r = r .. p end; return r end
for _, l in ipairs({ "de", "fr" }) do
  local a, b = Dots:GetStrings().en, Dots:GetStrings()[l]
  for k, v in pairs(a) do CHECK(type(b[k]) == type(v) and (type(v) ~= "string" or Ph(v) == Ph(b[k])), l .. "." .. k) end
end

-- save and restore
local tSave = Dots:OnSave(ACC)
CHECK(Dots:OnSave(4) == nil, "account level only")
local D2 = Dots:new(); D2:OnRestore(ACC, tSave)
CHECK(D2.tSettings.bEnemies == false and D2.tSettings.bFriends == true and D2.tSettings.strLang == "fr" and D2.tSettings.tColors[3] == "00FF00" and D2.tSettings.strSize == "normal", "settings survive a session")

-- settings of the old version
local tOld = { nVersion = 3, bEnabled = true, strSize = "medium", tColors = { [3] = "123456" } }
local function Takeover(what, tAddons)
  ADDONS.NexSuite, ADDONS.NexGroupDots = tAddons.NexSuite, tAddons.NexGroupDots
  local d = Dots:new(); d:CheckOldVersion()
  CHECK(d.tSettings.strSize == "medium" and d.tSettings.tColors[3] == "123456" and d.tSettings.bFriends, "takeover: " .. what)
  local own = Dots:new(); own:OnRestore(ACC, tSave); own:CheckOldVersion()
  CHECK(own.tSettings.strSize == "normal", "own settings win: " .. what)
end
local n = #CHAT
Takeover("NexSuite 0.3 (module gone, data kept)", { NexSuite = { tModules = {}, tSaved = { [ACC] = { GroupDots = tOld } } } })
CHECK(#CHAT == n + 1, "no warning about an old version")
Takeover("NexSuite 0.2 (module still there)", { NexSuite = { tModules = { GroupDots = { tSettings = tOld } }, tSaved = {} } })
CHECK(CHAT[#CHAT]:find("NexSuite") ~= nil, "warns about the old module")
Takeover("NexGroupDots 2.0", { NexGroupDots = { tKeep = { [ACC] = tOld } } })
Takeover("NexGroupDots 1.3", { NexGroupDots = { tSettings = { bEnabled = true, strSize = "medium", tColors = { [3] = "123456" } } } })
ADDONS.NexSuite, ADDONS.NexGroupDots = nil, nil
local d = Dots:new(); d:CheckOldVersion()
CHECK(d.tSettings.strSize == "small", "nothing to take over: defaults")
'''

# GuardMiniMap is not in this repository. With the path to its GuardMiniMap.lua as argument its real
# code is tested too, including its own marker table and unit queue.
GUARD_SETUP = r'''
MM = ADDONS.GuardMiniMap
PlayerPathLib = { PlayerPathType_Soldier = 0, PlayerPathType_Settler = 1, PlayerPathType_Scientist = 2, PlayerPathType_Explorer = 3 }
MM.wndMiniMap, MM.tGroupMembers, MM.tGroupMemberObjects, MM.arResourceNodes = WNDMAP, {}, {}, {}
local n = 100
WNDMAP.CreateOverlayType = function() n = n + 1; return n end
MM:CreateOverlayObjectTypes(); MM:BuildCustomMarkerInfo()
MM.tToggledIcons = { [MM.eObjectTypePC] = false, [MM.eObjectTypeEliteHostile] = true, [MM.eObjectTypeEliteNeutral] = true }
MM.wndMiniMapCoords = { FindChild = function() return { SetText = function() end } end }
MM.tUnitsAll = {}
'''
GUARD_PLAY = r'''
local Dots, mm = REGISTERED, MM
local function Seen(t) local u = UNIT(t); mm:OnUnitCreated(u); mm:OnOneSecTimer(); return u end
local function Objects() local s = {}; for _, o in pairs(OBJECTS) do s[#s + 1] = o end; return s end
Dots:OnLoad()
CHECK(Dots.strMiniMapName == "GuardMiniMap", "GuardMiniMap found")
local uFriend = Seen{ class = 3, friend = true, markers = { "Friend" } }
CHECK(ICONS(uFriend) == "NexDots:Dot" and LAST(uFriend).info.crObject.b == 1 and LAST(uFriend).opt.bFixedSizeSmall, "friend: small dot in class color")
local uMob = Seen{ type = "NonPlayer", hostile = true, markers = { "Hostile" } }
CHECK(ICONS(uMob) == "ClientSprites:MiniMapMarkerTiny", "hostile NPC keeps its marker")
local uElite = Seen{ type = "NonPlayer", hostile = true, difficulty = 3, markers = { "Hostile" } }
CHECK(ICONS(uElite) == "sprNp_Target_HostileSecondary", "prime NPC keeps its marker")

-- enemy players, GuardMiniMap's own option off and on
local uEnemy = Seen{ class = 7, hostile = true, markers = { "Hostile" } }
local uFlagged = Seen{ class = 7, hostile = true, flagged = true, markers = {} }
local uNeutral = Seen{ class = 7, neutral = true, markers = {} }
local uPal = Seen{ class = 4, neutral = true, friend = true, markers = { "Friend" } }
CHECK(ICONS(uEnemy) == "NexDots:Diamond" and ICONS(uFlagged) == "" and ICONS(uNeutral) == "", "option off: only marked enemies")
mm.tToggledIcons[mm.eObjectTypePC] = true
Dots:Refresh()
CHECK(ICONS(uEnemy) == "NexDots:Diamond" and ICONS(uFlagged) == "NexDots:Diamond", "option on: enemies are one diamond each")
CHECK(ICONS(uNeutral) == "GMM_OtherSprites:GMM_EnemyPC" and LAST(uNeutral).info.crObject == "xkcdBrightYellow", "neutral player keeps the yellow icon")
CHECK(ICONS(uPal) == "NexDots:Dot", "neutral friend: one dot")
SLASH.nexdots("enemies")
CHECK(ICONS(uFlagged) == "GMM_OtherSprites:GMM_EnemyPC" and LAST(uFlagged).info.crObject == "xkcdBrightRed", "/nexdots enemies off redraws at once")
SLASH.nexdots("enemies")

-- group: 2 in range, 3 out of range, 4 in range but not shown by the minimap (other floor)
GROUP = { { class = 1, unit = PLAYER }, { class = 2 }, { class = 3 }, { class = 4 } }
GROUP[2].unit = Seen{ class = 2, group = true, friend = true, markers = { "GroupMember", "Friend" } }
GROUP[4].unit = Seen{ class = 4, group = true, hidden = true, markers = { "GroupMember" } }
local arPos = {}
for i = 1, 4 do arPos[i] = { nIndex = i, tWorldLoc = { x = i }, tZoneMap = { id = 5 } } end
mm:OnGroupUpdatePosition(arPos)
local function Obj(i) return OBJECTS[mm.tGroupMembers[i].mapObject] end
CHECK(ICONS(GROUP[2].unit) == "NexDots:Dot", "member in range: one dot")
CHECK(Obj(2).icon == "" and Obj(2).info.crObject.a == 0 and Obj(2).opt.bNeverShowOnEdge == false and Obj(2).info.crEdge.a == 1, "... no second dot, edge arrow in class color stays")
CHECK(Obj(3).icon == "NexDots:Dot" and Obj(3).opt.bFixedSizeSmall, "member out of range: small dot")
CHECK(ICONS(GROUP[4].unit) == "" and Obj(4).icon == "NexDots:Dot", "member hidden by the minimap keeps the group dot")
CHECK(#Objects() == 3, "no leftover objects")
SLASH.nexdots("off")
CHECK(ICONS(uFriend) == "IconSprites:Icon_Windows_UI_CRB_Friend" and Obj(2).icon == "IconSprites:Icon_MapNode_Map_GroupMember" and Obj(3).icon == Obj(2).icon, "/nexdots off: everything as in GuardMiniMap")
SLASH.nexdots("on")
CHECK(ICONS(uFriend) == "NexDots:Dot" and Obj(2).icon == "" and Obj(3).icon == "NexDots:Dot", "/nexdots on")

-- member 2 walks out of range
UNITS[GROUP[2].unit:GetId()] = nil
GROUP[2].unit.GetPosition = function() return { x = 9 } end
mm:OnUnitDestroyed(GROUP[2].unit)
CHECK(Obj(2).icon == "NexDots:Dot", "leaving the range: dot at once")

-- an error while drawing the group does not leave the loop flag behind
local fn = WNDMAP.AddObject; WNDMAP.AddObject = function() error("boom") end
CHECK(not pcall(mm.DrawGroupMembers, mm) and Dots.bDrawingAll == false, "restored after an error")
WNDMAP.AddObject = fn
'''


def run(folder, script, cls, name, guard=None):
    print('== ' + name)
    lua = lupa51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(MOCK)
    forms = {f.get('Name'): f for f in ET.parse(os.path.join(ADDON, 'NexDots.xml')).getroot()}
    G = lua.globals()

    def loadform(form, parent, handler):
        def make(el, up):
            w = G.NEWWIN(el.get('Name'))
            for e in el.findall('Event'):
                assert handler[e.get('Function')] is not None, 'no handler ' + e.get('Function')
            if up is not None:
                G.table.insert(up.kids, w)
            for c in el.findall('Control'):
                make(c, w)
            return w
        return make(forms[form], parent)

    G.LOADFORM = loadform
    G.NAME = name
    if guard:
        G.ADDONNAME = name
        lua.execute(read(guard))
        lua.execute(GUARD_SETUP)
        G.ADDONNAME = None
    else:
        lua.execute(read(ADDONS, folder, script) + '\nMM = SETUP_MINIMAP("%s", %s)' % (name, cls))
    # from here on an unknown global is an error (catches typos in NexDots.lua)
    lua.execute('setmetatable(_G, { __index = function(_, k) error("unknown global " .. tostring(k), 2) end })')
    lua.execute(read(ADDON, 'NexDots.lua'))
    lua.execute(GUARD_PLAY if guard else PLAY)
    return G.ERRORS


errors = run('ForgeUI_MiniMap', 'ForgeUI_MiniMap.lua', 'ForgeUI_MiniMap', 'ForgeUI_MiniMap')
errors += run('ForgeUI_MiniMap', 'ForgeUI_MiniMap.lua', 'ForgeUI_MiniMap', 'MiniMap')
errors += run('CandyUI_Minimap', 'CandyUI_Minimap.lua', 'CandyUI_Minimap', 'CandyUI_Minimap')
if len(sys.argv) > 1:
    errors += run(None, None, None, 'GuardMiniMap', guard=sys.argv[1])
else:
    print('== GuardMiniMap skipped (no path given)')
print('errors:', errors)
sys.exit(1 if errors else 0)
