-- Nachgebaute Client-API fuer tools/smoke_test.py (nur was NexSuite, seine Module und das
-- Interface-Menue brauchen). Kein Spiel noetig; laeuft in Lua 5.1 wie der Client.
ERRORS = 0
function CHECK(bOk, strWhat)
  if not bOk then ERRORS = ERRORS + 1; print("FAIL: " .. strWhat) else print("ok   " .. strWhat) end
end
function require() end
PRINTED = {}
function Print(s) table.insert(PRINTED, s) end
function LASTPRINT() return PRINTED[#PRINTED] or "" end

-----------------------------------------------------------------------------------------------
-- Fenster
-----------------------------------------------------------------------------------------------
local W = {}
W.__index = W
TOPLEVEL = {}

local function newwin(def, parent, handler)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, children = {}, shown = def.visible,
    text = def.text, parent = parent, handler = handler, valid = true, enabled = true, checked = false }, W)
  for _, c in ipairs(def.children) do table.insert(w.children, newwin(c, w, handler)) end
  return w
end
function W:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local r = c:FindChild(n); if r then return r end
  end
end
function W:GetChildren() local t = {}; for i, c in ipairs(self.children) do t[i] = c end; return t end
function W:GetParent() return self.parent end
function W:GetName() return self.name end
function W:SetName(s) self.name = s end
function W:IsValid() return self.valid end
function W:Destroy()
  self.valid = false
  local list = self.parent and self.parent.children or TOPLEVEL
  for i, c in ipairs(list) do if c == self then table.remove(list, i); break end end
end
function W:DestroyChildren() for _, c in ipairs(self:GetChildren()) do c:Destroy() end end
function W:ArrangeChildrenVert(_, fnSort) if fnSort then table.sort(self.children, fnSort) end end
function W:SetText(s) assert(type(s) == "string", "SetText " .. tostring(s) .. " on " .. tostring(self.name)); self.text = s end
function W:GetText() return self.text or "" end
function W:SetTextColor(c) assert(c ~= nil, "SetTextColor nil on " .. self.name); self.textcolor = c end
function W:SetTooltip(s) assert(type(s) == "string", "SetTooltip " .. tostring(s)); self.tooltip = s end
function W:SetSprite(s) self.sprite = s end
function W:SetData(d) self.data = d end
function W:GetData() return self.data end
function W:SetCheck(b) self.checked = b and true or false end
function W:IsChecked() return self.checked end
function W:Enable(b) self.enabled = b and true or false end
function W:Show(b) self.shown = b and true or false end
function W:IsShown() return self.shown end
function W:Invoke() self.shown = true end
function W:Close()
  local bWas = self.shown
  self.shown = false
  if bWas then self:Fire("WindowClosed") end
end
function W:ToFront() end
function W:GetWidth() return 240 end
function W:GetHeight() return 160 end
function W:Move(x, y, w, h) for _, v in ipairs({ x, y, w, h }) do assert(type(v) == "number", "Move") end; self.moved = { x, y, w, h } end
function W:SetAnchorOffsets() end
function W:GetAnchorOffsets() return 0, 0, 0, 0 end
-- ein Fenster-Ereignis aus der XML ausloesen (Klick, Haken ...)
function W:Fire(strEvent, ...)
  for _, ev in ipairs(self.def.events or {}) do
    if ev.name == strEvent then
      local h = self.handler
      assert(h and type(h[ev.fn]) == "function", "kein Handler " .. ev.fn .. " fuer " .. self.name)
      h[ev.fn](h, self, self, ...)
    end
  end
end
function CLICK(w) assert(w, "CLICK auf nil"); w:Fire("ButtonSignal") end
function TOGGLE(w, b) w.checked = b; w:Fire(b and "ButtonCheck" or "ButtonUncheck") end
function TYPE(w, s) w.text = s; w:Fire("EditBoxChanged", s) end

-----------------------------------------------------------------------------------------------
-- Apollo, Events, Timer, XML
-----------------------------------------------------------------------------------------------
EVENTS, SLASH, TIMERS, ADDONS, DOCQUEUE, LOADORDER = {}, {}, {}, {}, {}, {}
CONSOLE_LANG, CANCEL_TEXT = 2, "Abbrechen"
CURRENT_ROOT = nil                 -- Addon-Ordner, dessen Script gerade laeuft

XmlDoc = { CreateFromFile = function(strPath)
  local forms = FORMS[CURRENT_ROOT .. "|" .. strPath]
  assert(forms, "XML nicht gefunden: " .. strPath .. " in " .. tostring(CURRENT_ROOT))
  local doc = { forms = forms, loaded = false }
  function doc:RegisterCallback(strFn, obj) table.insert(DOCQUEUE, { self, strFn, obj }) end
  function doc:IsLoaded() return self.loaded end
  return doc
end }
function FLUSHDOCS()
  while #DOCQUEUE > 0 do
    local t = table.remove(DOCQUEUE, 1)
    t[1].loaded = true
    t[3][t[2]](t[3])
  end
end

Apollo = {
  RegisterAddon = function(addon, bConfigure, strConfigure, arDeps)
    table.insert(LOADORDER, { addon = addon, root = CURRENT_ROOT, bConfigure = bConfigure })
    ADDONS[CURRENT_ROOT] = addon
  end,
  GetAddon = function(strName) return ADDONS[strName] end,
  LoadForm = function(doc, strName, parent, handler)
    assert(type(doc) == "table" and doc.forms, "LoadForm ohne XmlDoc fuer " .. strName)
    local def = doc.forms[strName]; assert(def, "kein Formular " .. strName)
    if type(parent) == "string" then parent = nil end
    local w = newwin(def, parent, handler)
    if parent then table.insert(parent.children, w) else table.insert(TOPLEVEL, w) end
    return w
  end,
  RegisterEventHandler = function(ev, fn, obj)
    assert(type(obj[fn]) == "function", "kein Handler " .. fn .. " fuer " .. ev)
    EVENTS[ev] = EVENTS[ev] or {}
    for _, h in ipairs(EVENTS[ev]) do if h[2] == obj then h[1] = fn; return end end
    table.insert(EVENTS[ev], { fn, obj })
  end,
  RemoveEventHandler = function(ev, obj)
    for i, h in ipairs(EVENTS[ev] or {}) do if h[2] == obj then table.remove(EVENTS[ev], i); return end end
  end,
  RegisterSlashCommand = function(cmd, fn, obj) assert(type(obj[fn]) == "function", "Slash " .. cmd); SLASH[cmd] = { fn, obj } end,
  GetConsoleVariable = function() return CONSOLE_LANG end,   -- Vorgabe: deutscher Client (2)
  GetString = function(s) return s == "CRB_Cancel" and CANCEL_TEXT or s end,
  GetMouse = function() return { x = 300, y = 700 } end,
  StringToLower = function(s) return string.lower(s) end,
  StringLength = function(s) return string.len(s) end,
  CreateTimer = function() end,
  LoadSprites = function(strFile, strPrefix) SPRITES = (SPRITES or 0) + 1 end,
}
CColor = { new = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end }
function W:SetBGColor(c) self.bg = c end
function W:SetColor(c) self.color = c end
function Event_FireGenericEvent(ev, ...)
  local list = {}
  for i, h in ipairs(EVENTS[ev] or {}) do list[i] = h end
  for _, h in ipairs(list) do h[2][h[1]](h[2], ...) end
end
FIRE = Event_FireGenericEvent
function HANDLERS(ev) return #(EVENTS[ev] or {}) end
function SLASHCMD(cmd, args) local s = SLASH[cmd]; assert(s, "Slash fehlt: " .. cmd); s[2][s[1]](s[2], cmd, args or "") end

ApolloTimer = { Create = function(n, bRepeat, fn, obj)
  assert(type(obj[fn]) == "function", "Timer-Handler " .. fn)
  local t = { fn = fn, obj = obj, running = true }
  function t:Start() self.running = true end
  function t:Stop() self.running = false end
  table.insert(TIMERS, t)
  return t
end }
function TICK() for _, t in ipairs(TIMERS) do if t.running then t.obj[t.fn](t.obj) end end end
function RUNNINGTIMERS(obj) local n = 0; for _, t in ipairs(TIMERS) do if t.running and t.obj == obj then n = n + 1 end end; return n end

Window = { CodeEnumArrangeOrigin = { LeftOrTop = 0 } }
GameLib = {
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumAddonSaveLevel = { General = 1, Account = 2, Realm = 3, Character = 4 },
  GetKeyBinding = function() return "Keybinding_Unbound" end,
  GetPlayerUnit = function() return nil end,
}
INVOKED_OPTIONS = 0
function InvokeOptionsScreen() INVOKED_OPTIONS = INVOKED_OPTIONS + 1 end
SENT = {}
ChatSystemLib = {
  ChatChannel_Say = 4, ChatChannel_System = 1,
  PostOnChannel = function(nChannel, strText) SYSTEMCHAT = strText end,
  Command = function(s) table.insert(SENT, s) end,
  GetChannels = function() return { { GetType = function() return 4 end, Send = function(_, s) table.insert(SENT, "SAY " .. s) end } } end,
}
ITEMS = { [1001] = { "Testschwert", 5 }, [1002] = { "Testhelm", 3 } }
Item = { GetDataFromId = function(id)
  local t = ITEMS[id]; if not t then return nil end
  return { GetName = function() return t[1] end, GetIcon = function() return "Icon" end, GetItemQuality = function() return t[2] end }
end }
AccountItemLib = { CodeEnumAccountCurrency = { MysticShiny = 1 },
  GetAccountCurrency = function() return { GetAmount = function() return 0 end } end }
ApolloColor = { new = function(s) return s end }

-- Gruppe und eine nachgebaute Minimap (nur die zwei Methoden, an denen GroupDots haengt)
GROUP = {}
GroupLib = {
  InGroup = function() return #GROUP > 0 end,
  GetMemberCount = function() return #GROUP end,
  GetUnitForGroupMember = function(i) return GROUP[i] end,
  GetGroupMember = function(i) return GROUP[i] and { eClassId = GROUP[i].class } end,
}
function MEMBER(class)
  return { class = class, IsValid = function() return true end, IsInYourGroup = function() return true end,
    GetClassId = function(u) return u.class end }
end
function MAKE_MINIMAP()
  local MiniMap = {}
  MiniMap.__index = MiniMap
  function MiniMap:GetDefaultUnitInfo() return { strIcon = "default" } end
  function MiniMap:HandleUnitCreated(unit)
    local t = self.tMinimapMarkerInfo.GroupMember
    table.insert(self.drawn, { icon = t.strIcon, color = t.crObject, info = self:GetDefaultUnitInfo() })
  end
  function MiniMap:DrawGroupMember(tMember) self:HandleUnitCreated(nil) end
  local mm = setmetatable({ drawn = {}, wndMiniMap = {}, tGroupMembers = {},
    tMinimapMarkerInfo = { GroupMember = { strIcon = "smiley", bFixedSizeLarge = true } } }, MiniMap)
  ADDONS["MiniMap"] = mm
  return mm
end
