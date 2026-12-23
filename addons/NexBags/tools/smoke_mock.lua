-- Mocked client API for tools/smoke_test.py (only what NexBags uses).
ERRORS, CHECKS = 0, 0
function CHECK(bOk, strWhat)
  CHECKS = CHECKS + 1
  if not bOk then ERRORS = ERRORS + 1; print("FAIL: " .. strWhat) end
end
function require() end

local SCREEN = { 0, 0, 1280, 800 }
local W = {}
W.__index = W
local function newwin(def, parent, handler)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, children = {}, shown = def.visible,
    text = def.text, bg = def.bg, textcolor = def.textcolor, ap = { def.ap[1], def.ap[2], def.ap[3], def.ap[4] },
    ao = { def.ao[1], def.ao[2], def.ao[3], def.ao[4] }, parent = parent, handler = handler }, W)
  for strEvent, strFn in pairs(def.events) do
    assert(handler and handler[strFn], "XML event " .. strEvent .. " -> missing handler " .. strFn)
  end
  for _, c in ipairs(def.children) do table.insert(w.children, newwin(c, w, handler)) end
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
function W:GetName() return self.name end
function W:FindChild(n)
  for _, c in ipairs(self.children) do
    if c.name == n then return c end
    local r = c:FindChild(n); if r then return r end
  end
end
function W:GetChildren() local t = {}; for i, c in ipairs(self.children) do t[i] = c end; return t end
function W:DestroyChildren() self.children = {} end
function W:ArrangeChildrenVert()
  local y = 0
  for _, c in ipairs(self.children) do
    local h = c.ao[4] - c.ao[2]
    c.ao[2], c.ao[4] = y, y + h; y = y + h
  end
end
function W:SetData(d) self.data = d end
function W:GetData() return self.data end
function W:SetSizingMinimum(x, y) assert(type(x) == "number" and type(y) == "number") end
function W:SetTooltip(s) assert(type(s) == "string", "SetTooltip " .. tostring(s)); self.tooltip = s end
function W:SetTooltipDoc() end
function W:SetText(s) assert(type(s) == "string", "SetText " .. tostring(s) .. " on " .. self.name); self.text = s end
function W:GetText() return self.text or "" end
function W:SetTextColor(c) assert(type(c) == "string" and #c == 8, "SetTextColor " .. tostring(c)); self.textcolor = c end
function W:SetBGColor(c) assert(type(c) == "string" and #c == 8, "SetBGColor " .. tostring(c)); self.bg = c end
function W:SetSprite(s) assert(type(s) == "string"); self.sprite = s end
function W:SetAnchorOffsets(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.ao = { a, b, c, d } end
function W:GetAnchorOffsets() return self.ao[1], self.ao[2], self.ao[3], self.ao[4] end
function W:Move(x, y, w, h) self.ao = { x, y, x + w, y + h } end
function W:Show(b) self.shown = b and true or false end
function W:IsShown() return self.shown end
function W:Invoke() self.shown = true end
function W:Close()
  local bWas = self.shown
  self.shown = false
  local fn = self.def.events.WindowClosed
  if bWas and fn then self.handler[fn](self.handler, self, self) end
end
function W:ToFront() self.front = true end
function W:GetVScrollPos() return self.vscroll or 0 end
function W:SetStyle(s, b) assert(type(s) == "string" and type(b) == "boolean"); self.styles = self.styles or {}; self.styles[s] = b end
function W:GetStyle(s) return self.styles and self.styles[s] end
function W:SetAnchorPoints(a, b, c, d) for _, v in ipairs({ a, b, c, d }) do assert(type(v) == "number") end; self.ap = { a, b, c, d } end
function W:SetPrompt(s) assert(self.cls == "EditBox" and type(s) == "string"); self.prompt = s end
function W:SetPromptColor(c) assert(self.cls == "EditBox") end
function W:SetVScrollPos() end
-- CashWindow
function W:SetAmount(mon) assert(self.cls == "CashWindow"); self.amount = mon:GetAmount() end
-- Spinner
function W:SetMinMax(a, b) assert(self.cls == "Spinner"); self.min, self.max = a, b end
function W:SetValue(v) self.value = v end
function W:GetValue() return self.value end
-- ActionConfirmButton
function W:SetActionData(eType, n) assert(self.cls == "ActionConfirmButton"); self.action = { eType, n } end
function W:Enable(b) assert(type(b) == "boolean"); self.enabled = b end
-- Echter Mausklick auf einen ActionConfirmButton: nur mit Aktionsdaten, sichtbar und nicht gesperrt.
function W:CLICK()
  assert(self.cls == "ActionConfirmButton")
  if not self.action or not self.shown or self.enabled == false then return false end
  table.insert(REQUESTED, self.action)
  for _, ev in ipairs({ "SalvageItemRequested", "DeleteItemRequested" }) do
    local fn = self.def.events[ev]
    if fn then self.handler[fn](self.handler, self, self) end
  end
  return true
end
-- BagWindow
function W:SetSort(b) assert(self.cls == "BagWindow"); self.sort = b end
function W:SetItemSortComparer(fn) assert(self.cls == "BagWindow" and type(fn) == "function"); self.comparer = fn end
function W:SetSquareSize(x, y) assert(self.cls == "BagWindow" and type(x) == "number" and type(y) == "number"); self.square = x end
function W:SetBoxesPerRow(n) assert(self.cls == "BagWindow" and type(n) == "number" and n >= 1); self.boxes = n end
function W:GetTotalBagSlots() return BAGSLOTS end
function W:GetTotalEmptyBagSlots() return BAGSLOTS - #INVENTORY end
function W:GetBagItem(i) return BAGS[i] end
function W:MarkAllItemsAsSeen() self.seen = true end
function W:StartSplitStack(item, n) SPLIT = { item, n } end

XmlDoc = { CreateFromFile = function()
  local doc = {}
  function doc:RegisterCallback(strFn, obj) self.fn, self.obj = strFn, obj end
  function doc:IsLoaded() return true end
  PENDING_DOC = doc
  return doc
end }

KEYS = { ctrl = false, alt = false, shift = false }
LANGID = 2  -- client language: 1 en, 2 de, 3 fr
EVENTS, SLASH, TIMERS, PRINTED, FIRED = {}, {}, {}, {}, {}
REQUESTED = {}   -- ausgeloeste ActionConfirmButtons: { Typ, Wert }
TOPLEVEL = {}
Apollo = {
  RegisterAddon = function(addon) ADDON = addon end,
  LoadForm = function(_, name, parent, handler)
    local def = FORMS[name]; assert(def, "no form " .. name)
    local w = newwin(def, parent, handler)
    if parent then table.insert(parent.children, w) else table.insert(TOPLEVEL, w) end
    return w
  end,
  RegisterEventHandler = function(ev, fn, obj) assert(obj[fn], "no handler " .. fn); EVENTS[ev] = { fn, obj } end,
  RegisterSlashCommand = function(cmd, fn, obj) assert(obj[fn]); SLASH[cmd] = { fn, obj } end,
  GetConsoleVariable = function() return LANGID end,
  GetString = function() return "Abbrechen" end,
  GetTextWidth = function(_, s) return #s * 6 end,
  GetMouse = function() return { x = 600, y = 400 } end,
  IsControlKeyDown = function() return KEYS.ctrl end,
  IsAltKeyDown = function() return KEYS.alt end,
  IsShiftKeyDown = function() return KEYS.shift end,
  DragDropCancelReason = { EscapeKey = 0, ClickedOnNothing = 1, ClickedOnWorld = 2, DroppedOnNothing = 3 },
}
ApolloTimer = { Create = function(n, b, fn, obj)
  assert(obj[fn]); local t = { fn = fn, obj = obj, running = true, rep = b }
  function t:Stop() self.running = false end
  function t:Start() self.running = true end
  table.insert(TIMERS, t); return t
end }
function Event_FireGenericEvent(ev, ...) table.insert(FIRED, { ev, ... }); local h = EVENTS[ev]; if h then h[2][h[1]](h[2], ...) end end
function FIRE(ev, ...) local h = EVENTS[ev]; assert(h, "event not registered: " .. ev); h[2][h[1]](h[2], ...) end
function TICK() for _, t in ipairs(TIMERS) do if t.running then if not t.rep then t.running = false end; t.obj[t.fn](t.obj) end end end

-- money
local function MONEY(n, eType) return { GetAmount = function() return n end, GetMoneyType = function() return eType or 0 end } end
Money = { CodeEnumCurrencyType = { Credits = 0, Renown = 1, ElderGems = 2 } }

-- items
Item = {
  CodeEnumItem2Family = { Armor = 1, Weapon = 2, Consumable = 3, Reagent = 4, Crafting = 5, Quest = 6, Schematic = 7, Tool = 8, Rune = 9, Costume = 10, General = 11, Container = 12 },
  GetItemFromInventoryLoc = function(n) for _, s in ipairs(INVENTORY) do if s.nBagSlot == n then return s.itemInBag end end end,
}
local I = {}
I.__index = I
local nNextId = 1000
function ITEM(name, t)
  nNextId = nNextId + 1
  return setmetatable({ name = name, q = t.q or 2, fam = t.fam or 11, cat = t.cat or 1, catName = t.catName or "Misc",
    price = t.price, count = t.count or 1, equip = t.equip or false, id = nNextId, icon = "IconSprites:Icon_" .. nNextId,
    priceType = t.priceType, slots = t.slots, candelete = t.candelete ~= false,
    salvage = t.salvage or false, autosalvage = t.autosalvage or false, key = t.key or false }, I)
end
function I:GetName() return self.name end
function I:GetItemQuality() return self.q end
function I:GetItemFamily() return self.fam end
function I:GetItemCategory() return self.cat end
function I:GetItemCategoryName() return self.catName end
function I:GetItemTypeName() return self.catName end
function I:GetStackCount() return self.count end
function I:IsEquippable() return self.equip end
function I:GetSellPrice() if self.price then return MONEY(self.price, self.priceType) end end
function I:GetInventoryId() return self.id end
function I:GetIcon() return self.icon end
function I:GetEquippedItemForItemType() return nil end
function I:CanDelete() return self.candelete end
function I:CanSalvage() return self.salvage end
function I:CanAutoSalvage() return self.autosalvage end
function I:DoesSalvageRequireKey() return self.key end
function I:GetBagSlots() return self.slots end

BAGSLOTS = 96
BAGS = { ITEM("Fieldmaster's Satchel", { slots = 16 }), ITEM("Fieldmaster's Satchel", { slots = 16 }), nil, nil }
local F = Item.CodeEnumItem2Family
local tDefs = {
  { "Rusty Bolt", { q = 1, cat = 94, catName = "Junk", price = 3, count = 12 } },
  { "Broken Tooth", { q = 1, cat = 94, catName = "Junk", price = 3, count = 5 } },
  { "Cracked Helm", { q = 1, cat = 94, catName = "Junk", price = 102 } },
  { "Old Cloth", { q = 1, cat = 94, catName = "Junk", price = 2, count = 20 } },
  { "Augmented Chestplate", { q = 4, fam = F.Armor, catName = "Heavy Armor", price = 5520, equip = true } },
  { "Ring of the Scout", { q = 3, fam = F.Armor, catName = "Implant", price = 880, equip = true } },
  { "Medishot", { q = 2, fam = F.Consumable, catName = "Medishot", price = 25, count = 14 } },
  { "Field Ration", { q = 2, fam = F.Consumable, catName = "Food", price = 10, count = 8 } },
  { "Iron Chunk", { q = 2, fam = F.Reagent, catName = "Mining", price = 6, count = 40 } },
  { "Rough Leather", { q = 2, fam = F.Reagent, catName = "Survivalist", price = 5, count = 23 } },
  { "Strange Datacube", { q = 2, fam = F.Quest, catName = "Quest Item" } },
  { "Elder Gem Voucher", { q = 5, fam = F.General, catName = "Token", price = 4, priceType = 2 } },
  { "Purple Plasma Rifle", { q = 5, fam = F.Weapon, catName = "Pistols", price = 12400, equip = true } },
  { "Rusty Bolt", { q = 1, cat = 94, catName = "Junk", price = 3, count = 7 } },
}
INVENTORY = {}
for i, d in ipairs(tDefs) do INVENTORY[i] = { itemInBag = ITEM(d[1], d[2]), nBagSlot = i - 1 } end

PLAYER = { GetInventoryItems = function() return INVENTORY end }
SOLD, SOLDJUNK = {}, 0
SALVAGEKEYS = 2
GameLib = {
  GetPlayerUnit = function() return PLAYER end,
  SalvageKeyCount = function() return SALVAGEKEYS end,
  GetPlayerCurrency = function() return MONEY(12481203) end,
  CodeEnumInputMouse = { Left = 0, Right = 1 },
  CodeEnumAddonSaveLevel = { General = 1, Account = 2, Realm = 3, Character = 4 },
  CodeEnumConfirmButtonType = { DeleteItem = 7, SalvageItem = 8 },
}
function SellItemToVendorById(id, n) table.insert(SOLD, { id, n }) end
function SellJunkToVendor() SOLDJUNK = SOLDJUNK + 1 end
ChatSystemLib = { ChatChannel_System = 2, PostOnChannel = function(_, s) table.insert(PRINTED, s) end }
TOOLTIPS = 0
Tooltip = { GetItemTooltipForm = function(_, wnd, item) assert(wnd and item); TOOLTIPS = TOOLTIPS + 1 end }

-----------------------------------------------------------------------------------------------
-- HTML preview: draws the main window like the mock laid it out; the BagWindow is drawn as a
-- grid of item squares in the order the addon's comparer gives.
-----------------------------------------------------------------------------------------------
local QCOL = { "9d9d9d", "e8e8e8", "3fd14a", "3a8cff", "b157ff", "ff9a2e", "ff5fd2" }
local function rgba(c)
  if not c or #c ~= 8 then return nil end
  return string.format("rgba(%d,%d,%d,%.2f)", tonumber(c:sub(3, 4), 16), tonumber(c:sub(5, 6), 16), tonumber(c:sub(7, 8), 16), tonumber(c:sub(1, 2), 16) / 255)
end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;")) end
local function hue(s) local n = 0; for i = 1, #s do n = (n * 31 + s:byte(i)) % 360 end; return n end

local function bagHTML(w, l, t, r)
  local tItems = {}
  if w.sort and w.comparer then
    for _, s in ipairs(INVENTORY) do table.insert(tItems, s.itemInBag) end
    table.sort(tItems, function(a, b) return w.comparer(a, b) < 0 end)
  else
    for _, s in ipairs(INVENTORY) do tItems[s.nBagSlot + 1] = s.itemInBag end
  end
  local cols = w.boxes or 9
  local out, size, gap = {}, (r - l) / cols, 0   -- wie im Client: Felder ueber die ganze Breite verteilt
  local shown = math.min(BAGSLOTS, cols * math.floor((select(4, w:Rect()) - t) / size))
  for i = 1, shown do
    local x = math.floor(l + ((i - 1) % cols) * size + 0.5)
    local y = math.floor(t + math.floor((i - 1) / cols) * size + 0.5)
    local it = tItems[i]
    if it then
      local strCount = it.count > 1 and string.format('<span style="position:absolute;right:3px;bottom:1px;font-size:10px;text-shadow:0 0 2px #000">%d</span>', it.count) or ""
      table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;border:1px solid #%s;background:#0d1014"><div style="left:3px;top:3px;right:3px;bottom:3px;background:hsl(%d,28%%,34%%)"></div>%s</div>',
        x + 2, y + 2, size - 4, size - 4, QCOL[it.q] .. "66", hue(it.name), strCount))
    else
      table.insert(out, string.format('<div style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;border:1px solid #1f262e;background:#0d1014"></div>', x + 2, y + 2, size - 4, size - 4))
    end
  end
  return table.concat(out, "\n")
end

local function draw(out, w, clip)
  if not w.shown then return end
  local l, t, r, b = w:Rect()
  if clip and w.name == "BBCell" and (t < clip[2] or b > clip[4]) then return end
  if w.name == "Overlay" then clip = { l, t, r, b } end
  local style = string.format("left:%dpx;top:%dpx;width:%dpx;height:%dpx;", l, t, r - l, b - t)
  if w.cls == "BagWindow" then
    table.insert(out, bagHTML(w, l, t, r))
    for _, c in ipairs(w.children) do draw(out, c, clip) end
    return
  end
  local bg = (w.def.cls ~= "EditBox") and rgba(w.bg) or nil
  if bg and w.bg ~= "white" and w.bg:sub(1, 2) ~= "00" and (w.name ~= "BtnClose") then
    if w.def.font ~= "" and w.text == "" and (w.cls == "Window") and w.def.bg == "white" then bg = nil end
  end
  if bg and w.bg ~= "white" then style = style .. "background:" .. bg .. ";" end
  if w.cls == "ItemSlotWindow" then
    local i = tonumber(w.name:match("%d"))
    style = style .. "border:1px solid " .. (BAGS[i] and "#e8e8e8" or "#232a33") .. ";"
    if BAGS[i] then style = style .. "background:hsl(30,25%,30%);" end
  end
  if w.name == "Icon" and w.sprite then style = style .. "background:hsl(" .. hue(w.sprite) .. ",28%,34%);" end
  local strText = w.text or ""
  if w.cls == "CashWindow" and w.amount then
    local n = w.amount
    strText = string.format('%d <span style="color:#c7d3e0">P</span> %d <span style="color:#f0c040">G</span> %02d <span style="color:#b8c0c8">S</span> %02d <span style="color:#c48a5a">K</span>',
      math.floor(n / 1000000), math.floor(n / 10000) % 100, math.floor(n / 100) % 100, n % 100)
  else
    strText = esc(strText)
  end
  local inner = ""
  if w.cls == "EditBox" and strText == "" and w.prompt then
    strText = esc(w.prompt); w = setmetatable({ textcolor = "ff5d6773" }, { __index = w })
  end
  if strText ~= "" then
    local col = rgba(w.textcolor ~= "white" and w.textcolor or "fff2f4f6") or "#f2f4f6"
    local just = (w.def.center and "center") or (w.def.right and "flex-end") or "flex-start"
    local fs = (w.def.font:find("Medium") and "13px;font-weight:600") or (w.def.font:find("Tiny") and "10px") or "12px"
    style = style .. "display:flex;align-items:center;justify-content:" .. just .. ";color:" .. col .. ";font-size:" .. fs .. ";"
    inner = "<span>" .. strText .. "</span>"
  end
  table.insert(out, string.format('<div style="%s">%s</div>', style, inner))
  for _, c in ipairs(w.children) do draw(out, c, clip) end
end

function PREVIEW(tPanels)
  local out = { '<!DOCTYPE html><html><head><meta charset="utf-8"><style>body{margin:0;background:radial-gradient(circle at 30% 30%,#3b4a3a,#1a2328 60%,#0f1418);width:' .. (#tPanels * 430 + 20) .. 'px;height:600px;font-family:"Segoe UI",Arial,sans-serif;color:#f2f4f6;position:relative}div{position:absolute;box-sizing:border-box;white-space:nowrap;overflow:hidden}</style></head><body>' }
  for _, p in ipairs(tPanels) do table.insert(out, p) end
  table.insert(out, '</body></html>')
  return table.concat(out, "\n")
end

function SNAPSHOT(wnd, nX)
  local saved = { wnd.ap[1], wnd.ap[2], wnd.ap[3], wnd.ap[4], wnd.ao[1], wnd.ao[2], wnd.ao[3], wnd.ao[4] }
  wnd.ap = { 0, 0, 0, 0 }; wnd.ao = { nX, 20, nX + 390, 580 }
  local out = {}
  draw(out, wnd)
  wnd.ap = { saved[1], saved[2], saved[3], saved[4] }; wnd.ao = { saved[5], saved[6], saved[7], saved[8] }
  return table.concat(out, "\n")
end

function SNAPSHOT_RAW(wnd)
  local out = {}
  draw(out, wnd)
  return table.concat(out, "\n")
end
