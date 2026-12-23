-- Minimal client stand-in for the NexAlert smoke test (Lua 5.1 like the client).
-- FORMS (from smoke_test.py) holds the window XML as nested tables.
CHECKS, ERRORS, FAILS = 0, 0, {}
function check(bOk, strWhat)
	CHECKS = CHECKS + 1
	if not bOk then ERRORS = ERRORS + 1; table.insert(FAILS, strWhat); print("FAIL: " .. strWhat) end
end

PRINTED = {}
function Print(s) table.insert(PRINTED, s) end
function require() end

-- clock the test can move forward
CLOCK = 100
os.clock = function() return CLOCK end

-- windows
local Wnd = {}
Wnd.__index = Wnd
local function build(tDef, parent)
	local w = setmetatable({ name = tDef.name, text = tDef.text, shown = tDef.visible, parent = parent,
		children = {}, bg = tDef.bg, events = tDef.events, checked = false, valid = true, opacity = 1 }, Wnd)
	for i = 1, #tDef.children do table.insert(w.children, build(tDef.children[i], w)) end
	return w
end
function Wnd:FindChild(n)
	for _, c in ipairs(self.children) do
		if c.name == n then return c end
		local f = c:FindChild(n)
		if f then return f end
	end
end
function Wnd:SetText(s) self.text = s end
function Wnd:GetText() return self.text end
function Wnd:SetBGColor(c) self.bg = c end
function Wnd:SetTextColor(c) self.textcolor = c end
function Wnd:Show(b) self.shown = b and true or false end
function Wnd:IsShown() return self.shown end
function Wnd:SetCheck(b) self.checked = b and true or false end
function Wnd:IsChecked() return self.checked end
function Wnd:SetData(d) self.data = d end
function Wnd:GetData() return self.data end
function Wnd:GetChildren() return self.children end
function Wnd:ArrangeChildrenVert() end
function Wnd:SetOpacity(n) self.opacity = n end
function Wnd:IsValid() return self.valid end
function Wnd:ToFront() end
function Wnd:Destroy() self.valid = false end
-- click a check box like the client: flip, then call the handler named in the XML
function Wnd:Click(handler)
	self.checked = not self.checked
	local strFn = self.events[self.checked and "ButtonCheck" or "ButtonUncheck"] or self.events.ButtonSignal
	handler[strFn](handler, self, self)
end

-- Apollo
LANGID = 2  -- 1 en, 2 de, 3 fr
ADDON, EVENTS, SLASH, ALERTS = nil, {}, {}, 0
Apollo = {
	RegisterAddon = function(a) ADDON = a end,
	RegisterEventHandler = function(ev, fn, obj) EVENTS[ev] = { fn = fn, obj = obj } end,
	RegisterSlashCommand = function(cmd, fn, obj) SLASH[cmd] = { fn = fn, obj = obj } end,
	GetConsoleVariable = function() return LANGID end,  -- German client by default
	GetString = function() return "" end,
	AlertAppWindow = function() ALERTS = ALERTS + 1 end,
	LoadForm = function(xml, strForm, parent)
		local w = build(FORMS[strForm], type(parent) == "table" and parent or nil)
		w.stratum = type(parent) == "string" and parent or nil
		if type(parent) == "table" then table.insert(parent.children, w) end
		return w
	end,
}
function fire(ev, ...)
	local h = EVENTS[ev]
	if h == nil then error("event not registered: " .. ev) end
	h.obj[h.fn](h.obj, ...)
end

XmlDoc = { CreateFromFile = function()
	return { IsLoaded = function() return true end, RegisterCallback = function(self, fn, obj) DOC_CB = { fn = fn, obj = obj } end }
end }

TIMERS = {}
ApolloTimer = { Create = function(n, bRepeat, fn, obj)
	local t = { n = n, bRepeat = bRepeat, fn = fn, obj = obj, running = true }
	function t:Start() self.running = true end
	function t:Stop() self.running = false end
	table.insert(TIMERS, t)
	return t
end }
-- run every running timer once (one-shot timers stop afterwards)
function tick(t)
	if t.running then
		if not t.bRepeat then t.running = false end
		t.obj[t.fn](t.obj)
	end
end

-- units
local function unit(id, name) return { GetId = function() return id end, GetName = function() return name end } end
PLAYER = unit(1, "Ich")
MOB = unit(50, "Shoveljaw Crusher")
PET = unit(2, "Bot")
GameLib = { GetPlayerUnit = function() return PLAYER end, CodeEnumAddonSaveLevel = { Account = 2, Character = 3 } }
ChatSystemLib = { ChatChannel_Say = 1, ChatChannel_Whisper = 4, ChatChannel_AccountWhisper = 25 }
function channel(eType) return { GetType = function() return eType end } end
UNIT = unit
