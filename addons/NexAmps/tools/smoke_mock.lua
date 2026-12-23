-- Mocked client API for tools/smoke_test.py (only what NexAmps uses), plus fake Carbine
-- "Abilities" and "AbilityAMPs" addons with an AMP wheel built like AbilityAMPs:RedrawAll.
ERRORS, CHECKS = 0, 0
function CHECK(bOk, strWhat)
  CHECKS = CHECKS + 1
  if not bOk then ERRORS = ERRORS + 1; print("FAIL: " .. strWhat) end
end
function require() end

local SCREEN = { 0, 0, 1920, 1080 }
local W = {}
W.__index = W
local function newwin(def, parent, handler)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, children = {}, shown = def.visible,
    text = def.text, bg = def.bg, textcolor = def.textcolor, ap = { def.ap[1], def.ap[2], def.ap[3], def.ap[4] },
    ao = { def.ao[1], def.ao[2], def.ao[3], def.ao[4] }, parent = parent, handler = handler, valid = true, opacity = 1 }, W)
  for strEvent, strFn in pairs(def.events) do
    assert(handler and handler[strFn], "XML event " .. strEvent .. " -> missing handler " .. strFn)
  end
  for _, c in ipairs(def.children) do table.insert(w.children, newwin(c, w, handler)) end
  return w
end
function PLAINWIN(name, parent, ao, ap)
  local def = { name = name, cls = "Window", text = "", visible = true, bg = "white", textcolor = "white",
    ap = ap or { 0, 0, 0, 0 }, ao = ao or { 0, 0, 0, 0 }, events = {}, children = {}, font = "" }
  local w = newwin(def, parent, nil)
  if parent then table.insert(parent.children, w) end
  return w
end
function W:Rect()
  local p = self.parent and { self.parent:Rect() } or SCREEN
  local pw, ph = p[3] - p[1], p[4] - p[2]
  return p[1] + pw * self.ap[1] + self.ao[1], p[2] + ph * self.ap[2] + self.ao[2],
         p[1] + pw * self.ap[3] + self.ao[3], p[2] + ph * self.ap[4] + self.ao[4]
end
function W:GetRect() return self:Rect() end
function W:GetHeight() local _, t, _, b = self:Rect(); return b - t end
function W:GetWidth() local l, _, r = self:Rect(); return r - l end
function W:GetName() return self.name end
function W:IsValid() return self.valid end
function W:FindChild(n)
  local first, rest = n:match("^([^:]+):(.+)$")
  if first then local c = self:FindChild(first); return c and c:FindChild(rest) end
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local r = c:FindChild(n); if r then return r end
  end
end
function W:GetChildren() local t = {}; for i, c in ipairs(self.children) do t[i] = c end; return t end
function W:DestroyChildren() for _, c in ipairs(self.children) do c.valid = false end; self.children = {} end
function W:Destroy()
  self.valid = false
  if self.parent then
    for i, c in ipairs(self.parent.children) do if c == self then table.remove(self.parent.children, i); break end end
  end
end
function W:SetData(d) self.data = d end
function W:GetData() return self.data end
function W:SetTooltip(s) assert(type(s) == "string", "SetTooltip " .. tostring(s)); self.tooltip = s end
function W:SetText(s) assert(type(s) == "string", "SetText " .. tostring(s) .. " on " .. self.name); self.text = s end
function W:GetText() return self.text or "" end
function W:SetTextColor(c) assert(type(c) == "string" and #c == 8, "SetTextColor " .. tostring(c)); self.textcolor = c end
function W:SetBGColor(c) assert(type(c) == "string" and #c == 8, "SetBGColor " .. tostring(c) .. " on " .. self.name); self.bg = c end
function W:SetSprite(s) assert(type(s) == "string"); self.sprite = s end
function W:SetAnchorOffsets(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number", "offsets on " .. self.name) end; self.ao = { a, b, c, d } end
function W:GetAnchorOffsets() return self.ao[1], self.ao[2], self.ao[3], self.ao[4] end
function W:SetAnchorPoints(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.ap = { a, b, c, d } end
function W:Show(b) self.shown = b and true or false end
function W:IsShown() return self.shown end
function W:Close()
  local bWas = self.shown
  self.shown = false
  local fn = self.def.events.WindowClosed
  if bWas and fn then self.handler[fn](self.handler, self, self) end
end
function W:ToFront() self.front = true end
function W:SetPrompt(s) assert(self.cls == "EditBox" and type(s) == "string"); self.prompt = s end
function W:SetPromptColor(c) assert(self.cls == "EditBox" and #c == 8) end
function W:SetAML(s) assert(self.cls == "MLWindow", "SetAML on " .. self.cls .. " " .. self.name); assert(type(s) == "string"); self.aml = s end
function W:SetOpacity(f, r) assert(type(f) == "number"); self.opacity = f end
function W:GetOpacity() return self.opacity end
function W:RecalculateContentExtents() self.recalc = (self.recalc or 0) + 1 end
function W:GetVScrollRange() return 900 end
function W:SetVScrollPos(n) assert(type(n) == "number"); self.vscroll = n end
function W:GetVScrollPos() return self.vscroll or 0 end

XmlDoc = { CreateFromFile = function()
  local doc = {}
  function doc:RegisterCallback(strFn, obj) self.fn, self.obj = strFn, obj end
  function doc:IsLoaded() return true end
  PENDING_DOC = doc
  return doc
end }

LANGID = 2  -- client language: 1 en, 2 de, 3 fr
EVENTS, SLASH, TIMERS, PRINTED, FIRED, ADDONS = {}, {}, {}, {}, {}, {}
TOPLEVEL = {}
Apollo = {
  RegisterAddon = function(addon, ...) assert(select("#", ...) == 0, "no dependencies please"); ADDON = addon end,
  LoadForm = function(_, name, parent, handler)
    local def = FORMS[name]; assert(def, "no form " .. name)
    local w = newwin(def, parent, handler)
    if parent then table.insert(parent.children, w) else table.insert(TOPLEVEL, w) end
    return w
  end,
  RegisterEventHandler = function(ev, fn, obj)
    assert(obj[fn], "no handler " .. fn)
    EVENTS[ev] = EVENTS[ev] or {}
    table.insert(EVENTS[ev], { fn, obj })
  end,
  RegisterSlashCommand = function(cmd, fn, obj) assert(obj[fn]); SLASH[cmd] = { fn, obj } end,
  GetConsoleVariable = function() return LANGID end,
  GetString = function(s)
    local t = { CRB_Cancel = "Abbrechen", AMP_Assault = "Angriff", AMP_Support = "Unterstützung", AMP_Utility = "Nützliches",
      AMP_Hybrid = "Hybrid", AMP_PvPOffense = "PvP-Angriff", AMP_PvPDefense = "PvP-Verteidigung" }
    return t[s] or ("#" .. s)
  end,
  GetAddon = function(s) return ADDONS[s] end,
}
ApolloTimer = { Create = function(n, b, fn, obj)
  assert(obj[fn]); local t = { fn = fn, obj = obj, running = true, rep = b }
  function t:Stop() self.running = false end
  function t:Start() self.running = true end
  function t:Set() end
  table.insert(TIMERS, t); return t
end }
function FIRE(ev, ...)
  local arH = EVENTS[ev]; assert(arH, "event not registered: " .. ev)
  for _, h in ipairs(arH) do h[2][h[1]](h[2], ...) end
end
function Event_FireGenericEvent(ev, ...) table.insert(FIRED, { ev, ... }); if EVENTS[ev] then FIRE(ev, ...) end end
function TICK() for _, t in ipairs(TIMERS) do if t.running then if not t.rep then t.running = false end; t.obj[t.fn](t.obj) end end end
function Print(s) table.insert(PRINTED, s) end

GameLib = {
  GetPlayerUnit = function() return { IsInCombat = function() return false end } end,
  CodeEnumInputMouse = { Left = 0, Right = 1 },
  CodeEnumAddonSaveLevel = { General = 1, Account = 2, Realm = 3, Character = 4 },
}

-----------------------------------------------------------------------------------------------
-- AMP data. AMPS is filled by the test (fixture or a real class from Datacube las.json).
-----------------------------------------------------------------------------------------------
AV = { Unavailable = 0, Inaccessible = 1, Activated = 2, Inactivated = 3 }
AMPS, TOTAL_POWER, CACHED = {}, 47, {}
function SPENT()
  local n = 0
  for _, a in ipairs(AMPS) do if a.eEldanAvailability == AV.Activated then n = n + a.nPowerCost end end
  return n
end
AbilityBook = {
  CodeEnumEldanAvailability = AV,
  GetCurrentSpec = function() return 1 end,
  GetEldanAugmentationData = function(n)
    assert(n == 1)
    return { tAugments = AMPS, tCategories = {} }
  end,
  GetTotalPower = function() return TOTAL_POWER end,
  GetAvailablePower = function() return TOTAL_POWER - SPENT() end,
  UpdateEldanAugmentationSpec = function(nId)
    for _, a in ipairs(AMPS) do
      if a.nId == nId then a.eEldanAvailability = AV.Activated; a.bIsCached = true end
    end
    UPDATED = nId
    return 0
  end,
}

-- Fake Carbine "Abilities" window (908 wide like AbilitiesBuilderForm) with the AMP page.
local ABIL = { tWndRefs = {} }
function ABIL:OnLevelUpUnlock_AMPSystem()
  self.tWndRefs.wndMain = PLAINWIN("AbilitiesBuilderForm", nil, { 300, 120, 1208, 960 })
  local bg = PLAINWIN("BGFrame", self.tWndRefs.wndMain, { 0, 0, 0, 0 }, { 0, 0, 1, 1 })
  self.wndAmpParent = PLAINWIN("AMPBuilderMain", bg, { 0, 139, 0, -64 }, { 0, 0, 1, 1 })
  Event_FireGenericEvent("GenericEvent_OpenEldanAugmentation", self.wndAmpParent)
end
function ABIL:OnClose() if self.tWndRefs.wndMain then self.tWndRefs.wndMain.shown = false end end
ADDONS.Abilities = ABIL

-- Fake Carbine "AbilityAMPs": radial wheel, positions like AbilityAMPs:RedrawAll
local AMPADDON = { tWndRefs = {}, tCachedAmps = {} }
local kCatClock = { [1] = 1, [5] = 2, [3] = 3, [4] = 4, [2] = 5, [6] = 6 }  -- karCategoriesInClockwiseOrder inverted
function AMPADDON:Initialize(wndParent) self:OnStartRedrawAll(wndParent) end
function AMPADDON:OnStartRedrawAll(wndParent)
  if self.tWndRefs.wndMain and self.tWndRefs.wndMain.valid then self.tWndRefs.wndMain:Destroy() end
  self.tWndRefs = {}
  local m = PLAINWIN("AbilityAMPsForm", wndParent, { 0, 0, 848, 0 }, { 0, 0, 0, 1 })
  self.tWndRefs.wndMain = m
  local sc = PLAINWIN("ScrollContainer", m, { 4, 44, -4, 0 }, { 0, 0, 1, 1 })
  PLAINWIN("Triangles", sc, { 0, 0, 1560, 1560 })
  PLAINWIN("Amps", sc, { 0, 0, 1560, 1560 })
  PLAINWIN("LightBulbLayer", sc, { 0, 0, 1560, 1560 })
  self:RedrawAll()
end
function AMPADDON:RedrawAll()
  local zoom = 21.31
  local nMax = zoom * 38
  local cx, cy = nMax / 2, nMax / 2
  local sc = self.tWndRefs.wndMain:FindChild("ScrollContainer")
  local wndAmps = sc:FindChild("Amps")
  wndAmps:DestroyChildren()
  wndAmps.ao = { 0, 0, nMax, nMax }
  sc:FindChild("LightBulbLayer").ao = { 0, 0, nMax, nMax }
  -- like Carbine: a fresh LightBulbLayer content (NexAmps' marker lives there)
  local tData = AbilityBook.GetEldanAugmentationData(1)
  REDRAWS = (REDRAWS or 0) + 1
  for _, tAmp in ipairs(tData.tAugments) do
    local w = Apollo.LoadForm(nil, "AmpFormMock", wndAmps, self)
    w:SetData(tAmp)
    w:FindChild("AmpFormButton"):SetData(tAmp)
    local row = tAmp.nDisplayRow + 4
    local ang = (tAmp.nDisplayColumn + (kCatClock[tAmp.nCategoryId] or 1) * 8) / 48
    local x = cx + zoom * row * math.cos(2 * math.pi * ang)
    local y = cy + zoom * row * math.sin(2 * math.pi * ang)
    w.ao = { x - 15, y - 15, x + 15, y + 15 }
  end
  sc.vscroll = 170
end
function AMPADDON:OnAmpFormBtn(wndHandler, wndControl)
  local tAmp = wndHandler:GetData()
  assert(tAmp and tAmp.nId, "OnAmpFormBtn without AMP data")
  PICKED = tAmp.nId
  self.tCachedAmps[tAmp.nId] = tAmp
  AbilityBook.UpdateEldanAugmentationSpec(tAmp.nId)
end
ADDONS.AbilityAMPs = AMPADDON
FORMS.AmpFormMock = { name = "AmpForm", cls = "Window", text = "", visible = true, bg = "white", textcolor = "white",
  ap = { 0, 0, 0, 0 }, ao = { 0, 0, 30, 30 }, events = {}, font = "",
  children = { { name = "AmpFormButton", cls = "Button", text = "", visible = true, bg = "white", textcolor = "white",
    ap = { 0, 0, 1, 1 }, ao = { 4, 4, -4, -4 }, events = {}, children = {}, font = "" } } }

-----------------------------------------------------------------------------------------------
-- HTML preview
-----------------------------------------------------------------------------------------------
local function rgba(c, fMul)
  if not c or #c ~= 8 then return nil end
  return string.format("rgba(%d,%d,%d,%.3f)", tonumber(c:sub(3, 4), 16), tonumber(c:sub(5, 6), 16), tonumber(c:sub(7, 8), 16), tonumber(c:sub(1, 2), 16) / 255 * (fMul or 1))
end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;")) end

local function aml2html(s)
  s = s:gsub('<P[^>]-TextColor="(%x+)"[^>]*>', function(c) return '<span style="color:' .. rgba(c) .. '">' end)
  s = s:gsub('<T TextColor="(%x+)">', function(c) return '<span style="color:' .. rgba(c) .. ';font-weight:700;text-shadow:0 0 6px ' .. rgba(c, 0.8) .. '">' end)
  s = s:gsub("</P>", "</span>"):gsub("</T>", "</span>")
  return s
end

local CATCOL = { [1] = "#ffd23f", [2] = "#3dff8a", [3] = "#ff4a5a", [4] = "#c86bff", [5] = "#ff8f2e", [6] = "#3fd6ff" }

local function draw(out, w, clip)
  if not w.shown or not w.valid then return end
  local l, t, r, b = w:Rect()
  if clip and (b < clip[2] or t > clip[4]) then return end
  if w.name == "List" then clip = { l, t, r, b } end
  local style = string.format("left:%dpx;top:%dpx;width:%dpx;height:%dpx;", l, t, r - l, b - t)
  if clip then
    local ct, cb = math.max(0, clip[2] - t), math.max(0, b - clip[4])
    if ct > 0 or cb > 0 then style = style .. string.format("clip-path:inset(%dpx 0 %dpx 0);", ct, cb) end
  end
  local bg = (w.cls ~= "EditBox") and rgba(w.bg) or nil
  if bg and w.def.bg ~= "white" or (w.bg ~= w.def.bg and bg) then style = style .. "background:" .. bg .. ";" end
  local inner = ""
  if w.cls == "MLWindow" and w.aml then
    inner = '<div style="position:static;white-space:normal;font-size:' .. (w.def.font:find("Medium") and "14px;font-weight:700" or "11.5px") .. '">' .. aml2html(w.aml) .. "</div>"
  else
    local strText = w.text or ""
    local col = w.textcolor
    if w.cls == "EditBox" and strText == "" and w.prompt then strText = w.prompt; col = "ff5d6b7e" end
    if strText ~= "" then
      local just = (w.def.center and "center") or (w.def.right and "flex-end") or "flex-start"
      local f = w.def.font
      local fs = (f:find("HeaderLarge") and "26px;font-weight:800;letter-spacing:2px;font-style:italic")
        or (f:find("Medium_B") and "14px;font-weight:700") or (f:find("Medium") and "14px")
        or (f:find("_O") and "11px;font-weight:700;letter-spacing:.5px") or "12px"
      style = style .. "display:flex;align-items:center;justify-content:" .. just .. ";color:" .. (rgba(col) or "#fff") .. ";font-size:" .. fs .. ";"
      if w.def.wordbreak then style = style .. "white-space:pre-line;text-align:center;" end
      inner = "<span>" .. esc(strText):gsub("\n", "<br>") .. "</span>"
    end
  end
  table.insert(out, string.format('<div style="%s">%s</div>', style, inner))
  for _, c in ipairs(w.children) do draw(out, c, clip) end
end

-- Carbine wheel (fake): dark circle area with AMP dots, opacity from NexAmps, marker on top
local function drawWheel(out)
  local m = AMPADDON.tWndRefs.wndMain
  local sc = m:FindChild("ScrollContainer")
  local l, t, r, b = sc:Rect()
  local scroll = sc.vscroll or 0
  table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:radial-gradient(circle at 50%% %dpx,#22324a 0,#121a28 260px,#0a0f18 420px);overflow:hidden">', l, t, r - l, b - t, 405 - scroll))
  local wndAmps = sc:FindChild("Amps")
  for _, w in ipairs(wndAmps.children) do
    local a = w:GetData()
    local x1, y1 = w.ao[1], w.ao[2] - scroll
    local col = CATCOL[a.nCategoryId] or "#888"
    local bOn = a.eEldanAvailability == AV.Activated
    table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:22px;height:22px;border-radius:50%%;opacity:%.2f;border:2px solid %s;background:%s;box-shadow:%s"></div>',
      x1 + 4, y1 + 4, w.opacity, col, bOn and col or "#0d1420", bOn and ("0 0 10px " .. col) or "none"))
  end
  local wndLayer = sc:FindChild("LightBulbLayer")
  for _, w in ipairs(wndLayer.children) do
    if w.valid and w.shown then
      local lx, ly = w.ao[1], w.ao[2] - scroll
      for _, c in ipairs(w.children) do
        table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;box-shadow:0 0 6px %s"></div>',
          lx + c.ao[1], ly + c.ao[2], c.ao[3] - c.ao[1], c.ao[4] - c.ao[2], rgba(c.bg), rgba(c.bg)))
      end
    end
  end
  table.insert(out, '</div>')
end

function PREVIEW(wndPanel)
  local wndAb = ABIL.tWndRefs.wndMain
  local l, t, r, b = wndAb:Rect()
  local out = { '<!DOCTYPE html><html><head><meta charset="utf-8"><style>body{margin:0;background:#05070b;width:1620px;height:900px;font-family:"Segoe UI",Arial,sans-serif;color:#f2f4f6;position:relative;overflow:hidden}div{position:absolute;box-sizing:border-box;white-space:nowrap;overflow:hidden}</style></head><body>' }
  -- Abilities window frame (fake)
  table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:linear-gradient(#3a4350,#232a33);border:2px solid #59636e;border-radius:6px"></div>', l, t, r - l, b - t))
  table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:40px;display:flex;align-items:center;justify-content:center;font-size:18px;font-weight:700;color:#e6edf3">Fähigkeiten</div>', l, t + 8, r - l))
  table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:36px;display:flex"><div style="position:static;flex:1;background:#2b333d;color:#9aa6b2;display:flex;align-items:center;justify-content:center">Fähigkeiten</div><div style="position:static;flex:1;background:#4b5a6b;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700">AMPs</div></div>', l + 4, t + 70, r - l - 8))
  drawWheel(out)
  draw(out, wndPanel)
  table.insert(out, '</body></html>')
  return table.concat(out, "\n")
end
