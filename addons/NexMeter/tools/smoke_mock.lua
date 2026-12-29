-- Mocked client API for tools/smoke_test.py (only what NexMeter uses).
ERRORS = 0
function CHECK(bOk, strWhat)
  if not bOk then ERRORS = ERRORS + 1; print("FAIL: " .. strWhat) end
end
function require() end

local SCREEN = { 0, 0, 1280, 720 }
local W = {}
W.__index = W
local function newwin(def, parent)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, children = {}, shown = def.visible,
    text = def.text, bg = def.bg, ap = { def.ap[1], def.ap[2], def.ap[3], def.ap[4] },
    ao = { def.ao[1], def.ao[2], def.ao[3], def.ao[4] }, parent = parent, styles = {} }, W)
  for _, c in ipairs(def.children) do table.insert(w.children, newwin(c, w)) end
  return w
end
function W:Rect()
  local p = self.parent and { self.parent:Rect() } or SCREEN
  local pw, ph = p[3] - p[1], p[4] - p[2]
  return p[1] + pw * self.ap[1] + self.ao[1], p[2] + ph * self.ap[2] + self.ao[2],
         p[1] + pw * self.ap[3] + self.ao[3], p[2] + ph * self.ap[4] + self.ao[4]
end
function W:GetHeight() local _, t, _, b = self:Rect(); return b - t end
function W:GetWidth() local l, _, r = self:Rect(); return r - l end
function W:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local r = c:FindChild(n); if r then return r end
  end
end
function W:SetData(d) self.data = d end
function W:GetData() return self.data end
function W:SetSizingMinimum(x, y) assert(type(x) == "number" and type(y) == "number") end
function W:SetTooltip(s) assert(type(s) == "string", "SetTooltip " .. tostring(s)); self.tooltip = s end
function W:SetText(s) assert(type(s) == "string", "SetText " .. tostring(s) .. " on " .. self.name); self.text = s end
function W:GetText() return self.text or "" end
function W:SetAML(s) assert(type(s) == "string" and self.cls == "MLWindow", "SetAML on " .. self.name); self.aml = s end
function W:SetTextColor(c) assert(type(c) == "string", "SetTextColor " .. tostring(c)); self.textcolor = c end
function W:SetBGColor(c) assert(type(c) == "string" and #c == 8, "SetBGColor " .. tostring(c)); self.bg = c end
function W:SetAnchorOffsets(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.ao = { a, b, c, d } end
function W:GetAnchorOffsets() return self.ao[1], self.ao[2], self.ao[3], self.ao[4] end
function W:SetAnchorPoints(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.ap = { a, b, c, d } end
function W:SetStyle(s, b) assert(type(s) == "string" and type(b) == "boolean"); self.styles[s] = b end
function W:Show(b) self.shown = b and true or false end
function W:IsShown() return self.shown end
function W:ToFront() end
function W:Destroy()
  assert(not self.destroyed, "destroyed twice"); self.destroyed = true
  local list = self.parent and self.parent.children or TOPLEVEL
  for i, w in ipairs(list) do if w == self then table.remove(list, i); return end end
end

XmlDoc = { CreateFromFile = function()
  local doc = {}
  function doc:RegisterCallback(strFn, obj) self.fn, self.obj = strFn, obj end
  function doc:IsLoaded() return true end
  PENDING_DOC = doc
  return doc
end }

EVENTS, SLASH, TIMERS, SENT, CLOCK = {}, {}, {}, {}, 1000.0
Apollo = {
  RegisterAddon = function(addon) ADDON = addon end,
  LoadForm = function(_, name, parent, handler)
    local def = FORMS[name]; assert(def, "no form " .. name)
    local stratum = type(parent) == "string" and parent or nil
    if stratum then parent = nil end
    local w = newwin(def, parent); w.handler = handler; w.stratum = stratum
    if parent then table.insert(parent.children, w) else table.insert(TOPLEVEL, w) end
    return w
  end,
  RegisterEventHandler = function(ev, fn, obj) assert(obj[fn], "no handler " .. fn); EVENTS[ev] = { fn, obj } end,
  RegisterSlashCommand = function(cmd, fn, obj) assert(obj[fn]); SLASH[cmd] = { fn, obj } end,
  GetConsoleVariable = function() return CONSOLE_LANG end,
  GetString = function() return CANCEL_TEXT end,
  GetDisplaySize = function() return { nWidth = 1280, nHeight = 720 } end,
  GetTextWidth = function(_, s) return #s * 7 end,
  LoadSprites = function(f, n) SPRITES = { f, n } end,
}
TOPLEVEL = {}
CONSOLE_LANG, CANCEL_TEXT = 2, "Abbrechen"
ApolloTimer = { Create = function(n, b, fn, obj) assert(obj[fn]); local t = { fn = fn, obj = obj }; table.insert(TIMERS, t); return t end }
function Event_FireGenericEvent(ev, ...) local h = EVENTS[ev]; if h then h[2][h[1]](h[2], ...) end end
function FIRE(ev, ...) local h = EVENTS[ev]; assert(h, "event not registered: " .. ev); h[2][h[1]](h[2], ...) end
function TICK(nSeconds) CLOCK = CLOCK + nSeconds; for _, t in ipairs(TIMERS) do t.obj[t.fn](t.obj) end end

-- units
local U = {}
U.__index = U
function UNIT(name, class, opts)
  opts = opts or {}
  return setmetatable({ name = name, class = class, char = opts.char ~= false, me = opts.me or false,
    group = opts.group or false, combat = false }, U)
end
function U:GetName() return self.name end
function U:GetClassId() return self.class end
function U:IsACharacter() return self.char end
function U:IsThePlayer() return self.me end
function U:IsInYourGroup() return self.group end
function U:IsInCombat() return self.combat end
function U:GetMaxHealth() return self.maxhp end
function U:GetHealth() return self.hp end
SPELL = function(name) return { GetName = function() return name end } end

GameLib = {
  GetGameTime = function() return CLOCK end,
  GetPlayerUnit = function() return PLAYER end,
  GetTargetUnit = function() return TARGET end,
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumCombatResult = { Hit = 0, Critical = 1 },
  CodeEnumInputMouse = { Left = 0, Right = 1 },
  CodeEnumAddonSaveLevel = { General = 1, Account = 2, Realm = 3, Character = 4 },
}
GROUP = {}
GroupLib = {
  InGroup = function() return #GROUP > 0 end,
  GetMemberCount = function() return #GROUP end,
  GetUnitForGroupMember = function(i) return GROUP[i] end,
}
ChatSystemLib = {
  ChatChannel_System = 2, ChatChannel_Say = 4, ChatChannel_Party = 5, ChatChannel_Guild = 6, ChatChannel_Instance = 7,
  Command = function(s) table.insert(SENT, s) end,
  GetChannels = function()
    local out = {}
    for _, c in ipairs({ { 2, "?" }, { 4, "/s " }, { 5, "/p " }, { 6, "/g " } }) do
      table.insert(out, { GetType = function() return c[1] end, Send = function(_, s) table.insert(SENT, c[2] .. s) end })
    end
    return out
  end,
  PostOnChannel = function(_, s) PRINTED = s end,
}

-- HTML preview of the top-level windows (only the boxes, colours and texts that the addon set)
local function hex(c) return c and #c == 8 and ("#" .. c:sub(3) ) or nil end
local function alpha(c) return c and #c == 8 and (tonumber(c:sub(1, 2), 16) / 255) or 1 end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;")) end
local function aml(s)
  s = s:gsub('<P[^>]*>', ''):gsub('</P>', ''):gsub('<T TextColor="ff(%x+)">', '<span style="color:#%1">'):gsub('</T>', '</span>')
  return s
end
function PREVIEW(list)
  local out = { '<!DOCTYPE html><html><head><meta charset="utf-8"><style>body{margin:0;background:radial-gradient(circle at 30% 30%,#3b4a3a,#1a2328 60%,#0f1418);width:760px;height:620px;font-family:"Segoe UI",Arial,sans-serif;font-size:12px;color:#f2f4f6}div{position:absolute;box-sizing:border-box;white-space:nowrap;overflow:hidden}.t{display:flex;align-items:center;text-shadow:0 1px 1px #000}</style></head><body>' }
  local function draw(w)
    if not w.shown then return end
    local l, t, r, b = w:Rect()
    local style = string.format("left:%dpx;top:%dpx;width:%dpx;height:%dpx;", l, t, r - l, b - t)
    local inner = ""
    if w.def.sprite == "NexMeter:Dot" then
      style = style .. "border-radius:50%;background:" .. hex(w.bg) .. ";display:flex;align-items:center;justify-content:center;overflow:visible;"
      local lab = w:FindChild("Label")
      inner = '<span style="color:#111418;font-size:9px;font-weight:700">' .. esc(lab.text or "") .. '</span>'
      if w:FindChild("Ring").shown then style = style .. "box-shadow:0 0 0 2px #fff;" end
      table.insert(out, string.format('<div class="t" style="%s">%s</div>', style, inner))
      return "dot"
    end
    if w.def.cls ~= "MLWindow" and w.bg and #w.bg == 8 and w.bg ~= "white" and (w.name ~= "Title" and w.name ~= "Segment") then
      if w.name == "BtnLock" then
        inner = '<span style="color:' .. hex(w.bg) .. ';font-size:11px">&#128274;</span>'
      else
        style = style .. string.format("background:%s;opacity:1;background-color:rgba(%d,%d,%d,%.2f);",
          hex(w.bg), tonumber(w.bg:sub(3, 4), 16), tonumber(w.bg:sub(5, 6), 16), tonumber(w.bg:sub(7, 8), 16), alpha(w.bg))
      end
    end
    if w.text and w.text ~= "" then
      local col = w.textcolor or w.def.textcolor or "fff2f4f6"
      local just = (w.name == "FooterRight" or w.name == "BtnClose") and "flex-end" or "flex-start"
      if w.name == "BtnClose" then just = "center" end
      local fw = (w.name == "Title") and "font-weight:600;font-size:13px;" or ""
      inner = string.format('<span style="color:%s;%s">%s</span>', hex(col) or "#f2f4f6", fw, esc(w.text))
      style = style .. "display:flex;align-items:center;justify-content:" .. just .. ";"
    end
    if w.aml then
      local just = "flex-end"
      if w.aml:find('Align="Left"') then just = "flex-start" elseif w.aml:find('Align="Center"') then just = "center" end
      inner = "<span>" .. aml(w.aml):gsub("  ", " &nbsp;") .. "</span>"; style = style .. "justify-content:" .. just .. ";"
    end
    if w.tooltip and w.tooltip ~= "" then style = style end
    table.insert(out, string.format('<div class="t" style="%s">%s', style, inner))
    for _, c in ipairs(w.children) do draw(c) end
    table.insert(out, '</div>')
  end
  -- children are drawn relative to the page, so close each div right away instead of nesting
  local function drawflat(w)
    if not w.shown then return end
    local l, t, r, b = w:Rect()
    if w.def.sprite == "NexMeter:Dot" then draw(w); return end
    local saved = w.children; w.children = {}
    draw(w); w.children = saved
    for _, c in ipairs(saved) do drawflat(c) end
  end
  for _, w in ipairs(list) do drawflat(w) end
  table.insert(out, '</body></html>')
  return table.concat(out, "\n")
end
