# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads NexUnitFrames against mocked Apollo/window APIs, feeds it a player and a target that
# cast spells, and checks cast bar names and times, the aura rows, options, lock and saving.
# Languages: client detection (en/de/fr), identical keys and placeholders in all three tables, the
# /nexuf lang override, the language button, saving (old saves without a language), and building
# everything in every language. The main run uses English (the original texts).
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


forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'NexUnitFrames.xml')).getroot()}
lua.globals().FORMS = tolua(forms)

MOCK = r'''
CHECKS, ERRORS = 0, 0
local function check(ok, what)
  CHECKS = CHECKS + 1
  if not ok then ERRORS = ERRORS + 1; print("FAIL: " .. what) end
end
CHECK = check
function require() end
local handlers, slash, timers, chat = {}, {}, {}, {}
CHAT = chat

-- window mock ---------------------------------------------------------------------------
local Wnd = {}; Wnd.__index = Wnd
local function build(def, parent, owner)
  local w = setmetatable({ def = def, name = def.name, cls = def.cls, text = def.text, shown = def.visible,
    parent = parent, owner = owner, children = {}, style = {}, anchors = { 0, 0, 0, 0 } }, Wnd)
  for i = 1, #def.children do w.children[#w.children + 1] = build(def.children[i], w, owner) end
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
function Wnd:GetText() return self.text end
function Wnd:Show(b) self.shown = b and true or false end
function Wnd:IsShown() return self.shown end
function Wnd:Close() self.shown = false end
function Wnd:Invoke() self.shown = true end
function Wnd:SetBarColor(c) self.barColor = c end
function Wnd:SetTextColor(c) self.textColor = c end
function Wnd:SetBGColor(c) self.bg = c end
function Wnd:SetMax(v) assert(type(v) == "number"); self.max = v end
function Wnd:SetProgress(v) assert(type(v) == "number"); self.progress = v end
function Wnd:SetStyle(k, v) self.style[k] = v end
function Wnd:SetCheck(b) self.checked = b and true or false end
function Wnd:IsChecked() return self.checked end
function Wnd:SetData(d) self.data = d end
function Wnd:GetData() return self.data end
function Wnd:SetAnchorOffsets(l, t, r, b) self.anchors = { l, t, r, b } end
function Wnd:GetAnchorOffsets() return unpack(self.anchors) end
function Wnd:SetScale(v) assert(type(v) == "number"); self.scale = v end
function Wnd:SetMinMax(a, b, c) self.min, self.maxv, self.tick = a, b, c end
function Wnd:SetValue(v) self.value = v end
function Wnd:SetFont(f) assert(type(f) == "string", "SetFont needs a string"); self.font = f end
function Wnd:DestroyChildren() self.children = {} end
function Wnd:ArrangeChildrenVert() self.arranged = true end
function Wnd:SetUnit(u)
  assert(self.cls == "BuffContainerWindow", "SetUnit on " .. self.cls)
  self.unit = u; self.setUnitCalls = (self.setUnitCalls or 0) + 1
end

LANGID, CANCEL = 1, nil   -- what the mocked client reports: locale.languageId and CRB_Cancel
Apollo = {
  GetConsoleVariable = function() return LANGID end,
  GetString = function() return CANCEL end,
  RegisterAddon = function(a) ADDON = a end,
  RegisterSlashCommand = function(c, f, o) slash[c] = { f, o } end,
  RegisterEventHandler = function(e, f, o) handlers[e] = { f, o } end,
  IsControlKeyDown = function() return CTRL end,
  GetGameFonts = function()
    return { { index = 0, name = "CRB_Pixel", face = "Pixel", size = 12 }, { index = 1, name = "CRB_HeaderGigantic", face = "Header", size = 48 },
             { index = 2, name = "CRB_Pixel", face = "Pixel", size = 12 }, { index = 3, name = "Nameplates", face = "Interface", size = 14 } }
  end,
  LoadForm = function(doc, name, parent, owner)
    local def = FORMS[name]
    if not def then return nil end -- the client returns nil for an unknown form
    local w = build(def, nil, owner)
    if type(parent) == "table" and parent.children then w.parent = parent; parent.children[#parent.children + 1] = w end
    return w
  end,
}
XmlDoc = { CreateFromFile = function()
  local d = {}
  function d:RegisterCallback(f, o) self.cb = { f, o } end
  function d:IsLoaded() return true end
  DOC = d; return d end }
ApolloTimer = { Create = function(n, r, f, o) timers[#timers + 1] = { f, o }; return {} end }
Event_FireGenericEvent = function() end
CTRL = false
ChatSystemLib = { ChatChannel_System = 1, PostOnChannel = function(_, m) chat[#chat + 1] = m end }
Unit = { CodeEnumCCState = { Vulnerability = 9 },
  CodeEnumCastBarType = { None = 0, Normal = 1, Telegraph_Backlash = 2, Telegraph_Evade = 3 } }
TOOLTIPS = 0
Tooltip = { GetBuffTooltipForm = function(owner, wnd, spl, opt) TOOLTIPS = TOOLTIPS + 1 end }

-- units ---------------------------------------------------------------------------------
local function mkunit(id, name)
  local u = { id = id, name = name, hp = 800, maxhp = 1000, cast = nil, vuln = 0, ia = 0, iamax = 0, castType = 1 }
  function u:IsValid() return true end
  function u:GetId() return self.id end
  function u:GetName() return self.name end
  function u:GetLevel() return 50 end
  function u:GetHealth() return self.hp end
  function u:GetMaxHealth() return self.maxhp end
  function u:GetShieldCapacity() return 100 end
  function u:GetShieldCapacityMax() return 200 end
  function u:GetTarget() return self.target end
  function u:GetClassId() return 2 end
  function u:GetResource() return 3 end
  function u:GetMaxResource() return 5 end
  function u:GetCastDuration() return self.cast and self.cast[2] or 0 end
  function u:GetCastElapsed() return self.cast and self.cast[3] or 0 end
  function u:GetCastName() return self.cast and self.cast[1] or "" end
  function u:ShouldShowCastBar() return self.cast ~= nil end
  function u:GetCastBarType() return self.cast and self.castType or 0 end
  function u:GetCCStateTimeRemaining() return self.vuln end
  function u:GetInterruptArmorValue() return self.ia end
  function u:GetInterruptArmorMax() return self.iamax end
  return u
end
PLAYER = mkunit(1, "Hero")
TARGET = mkunit(2, "Wrathbone")
CURTARGET = nil
GameLib = {
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumAddonSaveLevel = { Account = 3, Character = 2 },
  GetPlayerUnit = function() return PLAYER end,
  GetTargetUnit = function() return CURTARGET end,
}
function FIRE(ev, ...) local h = handlers[ev]; assert(h, "no handler " .. ev); h[2][h[1]](h[2], ...) end
function TICK() for _, t in ipairs(timers) do t[2][t[1]](t[2]) end end
function SLASH(c, a) local h = slash[c]; h[2][h[1]](h[2], c, a) end
'''

PLAY = r'''
local A = ADDON
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { bLocked = true, nVersion = 1,
  tAnchors = { Player = { 1, 2, 3, 4 }, ToT = { 9, 9, 9, 9 }, PlayerCast = { 8, 8, 8, 8 } } })
CHECK(A.tSettings.tAnchors.ToT == nil and A.tSettings.tAnchors.PlayerCast == nil, "old ToT/cast anchors dropped on upgrade")
CHECK(A.tSettings.tAnchors.Player ~= nil, "player anchor kept on upgrade")
CHECK(A.tSettings.bPlayerAuras == true and A.tSettings.bTargetAuras == true, "aura defaults filled in")
A:OnLoad()
DOC.cb[2][DOC.cb[1]](DOC.cb[2])
CHECK(A.wndPlayer.anchors[1] == 1, "player anchor restored")

-- player aura rows get the player once, target rows stay hidden without a target
TICK(); TICK()
local pb, pd = A.wndPlayerBuffs:FindChild("Auras"), A.wndPlayerDebuffs:FindChild("Auras")
CHECK(pb.unit == PLAYER and pd.unit == PLAYER, "player buff and debuff rows show the player")
CHECK(pb.setUnitCalls == 1, "SetUnit only once for the same unit, not every tick")
CHECK(A.wndPlayerBuffs.shown and A.wndPlayerDebuffs.shown, "player aura rows visible")
CHECK(not A.wndTargetBuffs.shown and not A.wndTargetDebuffs.shown, "target aura rows hidden without target")
CHECK(not A.wndPlayerBuffs:FindChild("Label").shown, "aura labels hidden while locked")

-- player casts a spell: bar shows the name and seconds left (durations are milliseconds)
PLAYER.cast = { "Shred", 2000, 500 }
TICK()
local pc = A.wndPlayerCast
CHECK(pc.shown, "player cast bar shown while casting")
CHECK(pc:FindChild("SpellName").text == "Shred", "player cast bar shows the spell name")
CHECK(pc:FindChild("Time").text == "1.5s", "player cast bar shows seconds left, got " .. pc:FindChild("Time").text)
CHECK(pc:FindChild("Progress").max == 2000 and pc:FindChild("Progress").progress == 500, "player cast progress in ms")
CHECK(not pc:FindChild("Badge").shown, "no interrupt badge on own cast bar")

-- cast ends: name stays for the afterglow, then the bar hides
PLAYER.cast = nil
TICK()
CHECK(pc.shown and pc:FindChild("SpellName").text == "Shred", "finished cast stays readable")
for i = 1, 6 do TICK() end
CHECK(not pc.shown, "cast bar hides after the afterglow")

-- target with interrupt armor casts a telegraph
TARGET.cast = { "Magma Shard", 3000, 1000 }; TARGET.ia = 2; TARGET.iamax = 2; TARGET.castType = 2
CURTARGET = TARGET; PLAYER.target = TARGET; TARGET.target = PLAYER
FIRE("TargetUnitChanged")
local tc = A.wndTargetCast
CHECK(tc.shown and tc:FindChild("SpellName").text == "Magma Shard", "target cast bar shows the spell name")
CHECK(tc:FindChild("Time").text == "2.0s", "target cast time left")
CHECK(tc:FindChild("Badge").shown and tc:FindChild("Badge").text == "IA 2", "interrupt armor badge")
CHECK(tc:FindChild("Progress").barColor == "FFFF4F5E", "backlash telegraph colour")
CHECK(A.wndTargetBuffs:FindChild("Auras").unit == TARGET and A.wndTargetDebuffs:FindChild("Auras").unit == TARGET, "target aura rows show the target")
CHECK(A.wndTargetBuffs.shown, "target aura rows visible with a target")
CHECK(A.wndToT.shown and A.wndToT:FindChild("Name").text:find("Hero"), "target of target shows the player")
TARGET.ia = 0; TICK()
CHECK(tc:FindChild("Badge").text == "BREAK", "badge says BREAK when armor is gone")
TARGET.iamax = -1; TICK()
CHECK(tc:FindChild("Badge").text == "LOCKED" and tc:FindChild("Progress").barColor == "FF6F7C88", "infinite armor looks locked")

-- vulnerable target: drain bar in magenta, no badge
TARGET.cast = nil; TARGET.vuln = 2.5; TICK()
CHECK(tc.shown and tc:FindChild("SpellName").text == "VULNERABLE", "vulnerable window shown")
CHECK(tc:FindChild("Time").text == "2.5s" and tc:FindChild("Progress").progress == 2500, "vulnerable drains")
CHECK(not tc:FindChild("Badge").shown, "no badge while vulnerable")
TARGET.vuln = 0; TICK()
CHECK(not tc.shown, "vulnerable bar gone, no afterglow")

-- new target with the same container: SetUnit again
local other = TARGET; CURTARGET = nil; FIRE("TargetUnitChanged")
CHECK(not A.wndTargetBuffs.shown, "aura rows hide when target is cleared")
CURTARGET = other; FIRE("TargetUnitChanged")
CHECK(A.wndTargetBuffs:FindChild("Auras").setUnitCalls == 2, "target re-selected: rows get the unit again")

-- tooltip handler
A:OnGenerateBuffTooltip({}, {}, 1, { spell = true })
CHECK(TOOLTIPS == 1, "buff tooltip built")
local w = {}; A:OnGenerateBuffTooltip(w, w, 1, {})
CHECK(TOOLTIPS == 1, "tooltip ignored for the container itself")

-- options: switch target auras off
SLASH("nexuf", "")
CHECK(A.wndOptions.shown, "options open")
CHECK(A.wndOptions:FindChild("TargetAurasCheck").checked == true, "target aura check reflects setting")
local cb = A.wndOptions:FindChild("TargetAurasCheck"); cb.checked = false
A:OnOptionChanged(cb, cb)
CHECK(A.tSettings.bTargetAuras == false and not A.wndTargetBuffs.shown, "target auras can be switched off")

-- unlock: aura rows show where they are even without units
CURTARGET = nil; PLAYER.target = nil
SLASH("nexuf", "unlock")
CHECK(A.wndPlayerCast.shown and A.wndPlayerCast:FindChild("SpellName").text:find("PLAYER CAST BAR"), "player cast bar placeholder while unlocked")
CHECK(A.wndTargetCast.shown and A.wndTargetCast:FindChild("SpellName").text:find("TARGET CAST BAR"), "target cast bar placeholder while unlocked")
CHECK(A.wndTarget.shown and A.wndTarget:FindChild("Name").text:find("TARGET"), "target frame placeholder without target")
CHECK(A.wndToT.shown, "target of target placeholder")
PLAYER.cast = { "Shred", 2000, 500 }; TICK()
CHECK(A.wndPlayerCast:FindChild("SpellName").text == "Shred", "real cast replaces placeholder")
PLAYER.cast = nil
-- Ctrl + mouse wheel: only that frame
CTRL = false
CHECK(A:OnFrameMouseWheel(A.wndPlayerCast, A.wndPlayerCast, 0, 0, 1) == false, "wheel without Ctrl does nothing")
CTRL = true
A:OnFrameMouseWheel(A.wndPlayerCast, A.wndPlayerCast, 0, 0, 1)
A:OnFrameMouseWheel(A.wndPlayerCast, A.wndPlayerCast, 0, 0, 1)
CHECK(math.abs(A.wndPlayerCast.scale - A.tSettings.nScale * 1.1) < 1e-6, "Ctrl+wheel up twice = +10 % on that frame")
CHECK(A.wndTargetCast.scale == nil or A.wndTargetCast.scale == A.tSettings.nScale, "other frames keep their size")
for i = 1, 40 do A:OnFrameMouseWheel(A.wndToT, A.wndToT, 0, 0, -1) end
CHECK(A.tSettings.tScales.ToT == 0.5, "single frame size clamped at 50 %")
CHECK(A.tSettings.tScales.PlayerCast == 1.1, "single frame size kept in settings")
CTRL = false
SLASH("nexuf", "unlock")
CHECK(A.wndPlayerBuffs:FindChild("Label").shown and A.wndPlayerBuffs:FindChild("Backdrop").shown, "labels shown while unlocked")
CHECK(A.wndPlayerBuffs.style.Moveable == true and A.wndPlayerBuffs.style.IgnoreMouse == false, "aura rows draggable while unlocked")
SLASH("nexuf", "lock")
for i = 1, 6 do TICK() end
CHECK(not A.wndPlayerCast.shown and not A.wndTarget.shown, "placeholders gone when locked")
CHECK(A.wndPlayerBuffs.style.IgnoreMouse == true, "aura rows let clicks through while locked")
SLASH("nexuf", "reset")
CHECK(A.wndToT.anchors[1] == -584 and A.wndTargetBuffs.anchors[2] == -342, "reset puts frames back")

-- scale: slider, slash command, limits, every frame scaled, label
SLASH("nexuf", "")
CHECK(A.wndOptions:FindChild("ScaleSlider").value == 100, "scale slider starts at 100")
local sl = A.wndOptions:FindChild("ScaleSlider")
A:OnScaleChanged(sl, sl, 130, 100)
CHECK(A.tSettings.nScale == 1.3, "slider sets scale 1.3")
CHECK(A.wndPlayer.scale == 1.3 and A.wndTargetBuffs.scale == 1.3 and A.wndResource.scale == 1.3, "all frames scaled")
CHECK(A.wndOptions:FindChild("ScaleLabel").text == "Scale 130%", "scale label")
CHECK(A.wndOptions.scale == nil, "options window itself not scaled")
SLASH("nexuf", "scale 500")
CHECK(A.tSettings.nScale == 2.0, "scale clamped to 200 %")
SLASH("nexuf", "scale 80")
CHECK(A.tSettings.nScale == 0.8 and A.wndToT.scale == 0.8, "slash command scale")
-- fonts: picker lists all client fonts once (sorted, no duplicates) plus Default
CHECK(A.wndPlayer:FindChild("Name").font == "CRB_InterfaceMedium_B", "original name font applied")
local nb = A.wndOptions:FindChild("NameFontButton")
A:OnOpenFontPicker(nb, nb)
local fp = A.wndFontPicker
CHECK(fp.shown and fp:FindChild("Title").text == "Name font", "font picker opens for names")
local rows = fp:FindChild("List").children
CHECK(#rows == 4, "Default + 3 unique fonts, got " .. #rows)
CHECK(rows[1].data == false and rows[2].data == "CRB_HeaderGigantic" and rows[4].data == "Nameplates", "fonts sorted by name")
CHECK(rows[2].font == "CRB_HeaderGigantic" and rows[2].anchors[4] == 66, "row previews its font, taller for big fonts")
CHECK(rows[1].text:find(">") ~= nil, "current choice (Default) marked")
A:OnFontRowPicked(rows[3], rows[3])
CHECK(A.tSettings.strNameFont == "CRB_Pixel", "picked font saved")
CHECK(A.wndPlayer:FindChild("Name").font == "CRB_Pixel" and A.wndTargetCast:FindChild("SpellName").font == "CRB_Pixel", "name font applied to names and spell names")
CHECK(A.wndPlayer:FindChild("HealthText").font == "CRB_InterfaceSmall_B", "number font untouched")
CHECK(nb.text == "Name font: CRB_Pixel", "button shows chosen font")
A:OnFontSearchChanged(fp:FindChild("Search"), fp:FindChild("Search"), "plate")
CHECK(#fp:FindChild("List").children == 1, "search filters fonts")
local numb = A.wndOptions:FindChild("NumberFontButton")
A:OnOpenFontPicker(numb, numb)
A:OnFontRowPicked(fp:FindChild("List").children[2], fp:FindChild("List").children[2])
CHECK(A.wndResource:FindChild("Text").font == "CRB_HeaderGigantic" and A.wndToT:FindChild("ShieldText").font == "CRB_HeaderGigantic", "number font applied")
A:OnFontRowPicked(fp:FindChild("List").children[1], fp:FindChild("List").children[1])
CHECK(A.tSettings.strNumberFont == nil and A.wndToT:FindChild("HealthText").font == "CRB_InterfaceTiny_B", "Default restores original fonts")
SLASH("nexuf", "fonts reset")
CHECK(A.tSettings.strNameFont == nil and A.wndPlayer:FindChild("Name").font == "CRB_InterfaceMedium_B", "fonts reset")
A.tSettings.strNameFont = "Nameplates"
local saved = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
CHECK(saved.nScale == 0.8, "scale saved")
A.tSettings.tScales.PlayerCast = 1.1
CHECK(A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account).tScales.PlayerCast == 1.1, "single frame size saved")
SLASH("nexuf", "scale reset")
CHECK(next(A.tSettings.tScales) == nil and A.wndPlayerCast.scale == A.tSettings.nScale, "scale reset clears single sizes")
CHECK(saved.strNameFont == "Nameplates", "font saved")
CHECK(saved.nVersion == 2 and saved.tAnchors.PlayerBuffs ~= nil and saved.tAnchors.TargetDebuffs ~= nil, "aura row positions saved")
CHECK(A:OnSave(GameLib.CodeEnumAddonSaveLevel.Character) == nil, "nothing saved per character")

-- ---- languages -------------------------------------------------------------------------------
local Loc = NexUnitFramesLocale
local function placeholders(str)
  local t = {}
  for p in string.gmatch((string.gsub(str, "%%%%", "")), "%%[%-%d%.]*%a") do t[#t + 1] = p end
  return table.concat(t, " ")
end
local nKeys = 0
for k, v in pairs(Loc.tStrings.en) do
  nKeys = nKeys + 1
  for _, lg in ipairs({ "de", "fr" }) do
    local o = Loc.tStrings[lg][k]
    CHECK(type(o) == "string" and o ~= "", lg .. " has key " .. k)
    if type(o) == "string" then CHECK(placeholders(o) == placeholders(v), lg .. " placeholders of " .. k) end
  end
end
for _, lg in ipairs({ "de", "fr" }) do
  for k in pairs(Loc.tStrings[lg]) do CHECK(Loc.tStrings.en[k] ~= nil, lg .. " has no extra key " .. k) end
end
CHECK(nKeys > 50, "locale tables are filled")
-- every class resource name has a key
for _, k in ipairs({ "ResWarrior", "ResEngineer", "ResEsper", "ResMedic", "ResStalker", "ResSpellslinger" }) do
  CHECK(Loc.tStrings.en[k] ~= nil, "class resource key " .. k)
end

-- detection: console variable first, then the text of CRB_Cancel, otherwise English
LANGID, CANCEL = 1, nil; CHECK(Loc.Detect() == "en", "detect en")
LANGID, CANCEL = 2, nil; CHECK(Loc.Detect() == "de", "detect de")
LANGID, CANCEL = 3, nil; CHECK(Loc.Detect() == "fr", "detect fr")
LANGID, CANCEL = nil, "Annuler"; CHECK(Loc.Detect() == "fr", "detect fr by CRB_Cancel")
LANGID, CANCEL = nil, "Abbrechen"; CHECK(Loc.Detect() == "de", "detect de by CRB_Cancel")
LANGID, CANCEL = nil, nil; CHECK(Loc.Detect() == "en", "detect falls back to en")
LANGID, CANCEL = 1, nil

-- /nexuf lang
local ow = A.wndOptions
CHECK(A.tSettings.strLang == "auto", "language defaults to auto")
CHECK(ow:FindChild("LangButton").text == "Language: auto", "language button: " .. tostring(ow:FindChild("LangButton").text))
SLASH("nexuf", "lang de")
CHECK(A.tSettings.strLang == "de" and ow:FindChild("PlayerCheck").text == "Spielerrahmen", "lang de relabels the options")
CHECK(CHAT[#CHAT]:find("de", 1, true) and CHAT[#CHAT]:find("Sprache", 1, true), "lang de confirmed: " .. tostring(CHAT[#CHAT]))
CHECK(ow:FindChild("ScaleLabel").text:find("Größe", 1, true), "scale label in de: " .. ow:FindChild("ScaleLabel").text)
CHECK(ow:FindChild("LangButton").text == "Sprache: DE", "language button in de")
CHECK(A.wndPlayerBuffs:FindChild("Label").text == "BUFFS  (Rechtsklick bricht ab)", "aura label in de")
CHECK(ow:FindChild("Help").text:find("/nexuf scale 120", 1, true) and ow:FindChild("Help").text:find("Strg", 1, true), "help keeps commands, translates the rest")
SLASH("nexuf", "lang fr")
CHECK(ow:FindChild("PlayerCheck").text == "Cadre du joueur" and ow:FindChild("TargetAurasCheck").text == "Buffs et debuffs de la cible", "lang fr relabels the options")
CHECK(A.wndTargetBuffs:FindChild("Label").text == "BUFFS DE LA CIBLE", "aura label in fr")
SLASH("nexuf", "lang")
CHECK(A.tSettings.strLang == "fr" and CHAT[#CHAT]:find("fr", 1, true), "lang without argument shows the language: " .. tostring(CHAT[#CHAT]))
SLASH("nexuf", "lang xx")
CHECK(A.tSettings.strLang == "fr" and CHAT[#CHAT]:find("Utilisation", 1, true), "bad language ignored, usage shown: " .. tostring(CHAT[#CHAT]))
-- placeholders, shield text and chat messages in French; the slash commands stay the same
SLASH("nexuf", "unlock")
CHECK(CHAT[#CHAT] == "NexUnitFrames: Cadres déverrouillés. Faites-les glisser pour les repositionner.", "unlock message in fr")
CURTARGET = TARGET; PLAYER.target = nil; TICK()
CHECK(A.wndTargetCast:FindChild("SpellName").text:find("BARRE D'INCANTATION DE LA CIBLE", 1, true), "cast placeholder in fr")
CHECK(A.wndTargetCast:FindChild("Time").text == "Ctrl+molette" or A.wndTargetCast.shown, "cast bar in fr")
CHECK(A.wndPlayer:FindChild("ShieldText").text == "Bouclier  100 / 200", "shield text in fr: " .. A.wndPlayer:FindChild("ShieldText").text)
CHECK(A.wndPlayer:FindChild("Name").text == "Hero  -  50", "unit name stays")
CHECK(A.wndResource:FindChild("PsiText").text:find("^ÉNERGIE") == nil, "no raw keys in resource text")
CURTARGET = nil; TICK()
CHECK(A.wndTarget:FindChild("Name").text == "CIBLE  -  faites-moi glisser" and A.wndTarget:FindChild("HealthText").text == "Ctrl + molette : taille", "target placeholder in fr")
SLASH("nexuf", "lock")
CHECK(ow:FindChild("LockButton").text == "Cadres déverrouillés", "lock button in fr")
SLASH("nexuf", "scale abc")
CHECK(CHAT[#CHAT] == "NexUnitFrames: Utilisation : /nexuf scale 50-200 (pourcentage)", "scale usage in fr")
-- the target interrupt badge
TARGET.cast = { "Magma Shard", 3000, 1000 }; TARGET.iamax = 2; TARGET.ia = 2; TARGET.castType = 2
CURTARGET = TARGET; TICK()
CHECK(A.wndTargetCast:FindChild("Badge").text == "AI 2", "badge in fr")
TARGET.iamax = -1; TICK(); CHECK(A.wndTargetCast:FindChild("Badge").text == "VERROUILLÉE", "locked badge in fr")
TARGET.cast = nil; TARGET.iamax = 0; TARGET.vuln = 2.5; TICK()
CHECK(A.wndTargetCast:FindChild("SpellName").text == "VULNÉRABLE", "vulnerable in fr")
TARGET.vuln = 0; CURTARGET = nil; TICK()
-- font picker
local nbf = ow:FindChild("NameFontButton")
A:OnOpenFontPicker(nbf, nbf)
CHECK(A.wndFontPicker:FindChild("Title").text == "Police des noms" and A.wndFontPicker:FindChild("List").children[1].text:find("Par défaut", 1, true), "font picker in fr")
SLASH("nexuf", "lang en")
CHECK(A.wndFontPicker:FindChild("Title").text == "Name font" and A.wndFontPicker:FindChild("List").children[1].text:find("Default (original fonts)", 1, true), "open font picker relabelled in en")
CHECK(A.wndFontPicker:FindChild("Count").text == "3 fonts", "font count in en")
A:OnCloseFontPicker()

-- the language button cycles auto -> de -> en -> fr -> auto
A.tSettings.strLang = "auto"
local seq = {}
for i = 1, 4 do A:OnLangToggle(); seq[#seq + 1] = A.tSettings.strLang end
CHECK(table.concat(seq, ",") == "de,en,fr,auto", "button cycle: " .. table.concat(seq, ","))
-- auto follows the client
LANGID = 3; SLASH("nexuf", "lang auto")
CHECK(ow:FindChild("PlayerCheck").text == "Cadre du joueur" and CHAT[#CHAT]:find("auto", 1, true) and CHAT[#CHAT]:find("fr", 1, true), "auto follows a French client: " .. tostring(CHAT[#CHAT]))
LANGID = 1; SLASH("nexuf", "lang auto")
CHECK(ow:FindChild("PlayerCheck").text == "Player frame", "auto follows an English client")

-- saving: the language is part of the settings; old saves and junk fall back to auto
SLASH("nexuf", "lang de")
local sv = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
CHECK(sv.strLang == "de", "language saved")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { bLocked = true, nVersion = 2, tAnchors = {} })
CHECK(A.tSettings.strLang == "auto" and ow:FindChild("PlayerCheck").text == "Player frame", "old save without language -> auto")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strLang = "xx", tAnchors = {} })
CHECK(A.tSettings.strLang == "auto", "junk language -> auto")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strLang = 7, tAnchors = {} })
CHECK(A.tSettings.strLang == "auto", "non-string language -> auto")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, sv)
CHECK(A.tSettings.strLang == "de" and ow:FindChild("PlayerCheck").text == "Spielerrahmen", "language restored and applied")
'''

# Build everything from scratch in each language: nothing may error, no raw key may show up.
LANG_PLAY = r'''
local A = ADDON
local Loc = NexUnitFramesLocale
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { bLocked = false, nVersion = 2, tAnchors = {}, strLang = LG })
local ok, err = pcall(function()
  A:OnLoad()
  DOC.cb[2][DOC.cb[1]](DOC.cb[2])
  PLAYER.cast = { "Shred", 2000, 500 }; CURTARGET = TARGET; PLAYER.target = TARGET; TARGET.target = PLAYER
  TARGET.cast = { "Magma Shard", 3000, 1000 }; TARGET.iamax = 2; TARGET.ia = 1; TARGET.castType = 2
  TICK(); TICK()
  SLASH("nexuf", ""); SLASH("nexuf", "fonts"); SLASH("nexuf", "unlock"); SLASH("nexuf", "lock")
  PLAYER.cast = nil; TARGET.cast = nil; CURTARGET = nil; TICK()
  A:OnLockToggle()
end)
CHECK(ok, "everything builds and runs in " .. LG .. ": " .. tostring(err))
local KEYS = {}
for k in pairs(Loc.tStrings.en) do KEYS[k] = true end
local function walk(w)
  CHECK(not (KEYS[w.text] and #w.text > 8), "raw key shown in " .. LG .. ": " .. w.name .. "=" .. w.text)
  for _, c in ipairs(w.children) do walk(c) end
end
walk(A.wndOptions); walk(A.wndFontPicker); walk(A.wndPlayerBuffs); walk(A.wndTargetDebuffs)
CHECK(A.wndOptions:FindChild("PlayerCheck").text == Loc.tStrings[LG].PlayerCheck, "options text in " .. LG)
CHECK(A.wndOptions:FindChild("LockButton").text == Loc.tStrings[LG].FramesUnlocked or A.wndOptions:FindChild("LockButton").text == Loc.tStrings[LG].FramesLocked, "lock button in " .. LG)
CHECK(A.wndPlayerDebuffs:FindChild("Label").text == Loc.tStrings[LG].LblPlayerDebuffs, "aura label in " .. LG)
'''

# Older forms layout (1.1.0 XML next to the new Lua, e.g. only the .lua was copied): must not crash.
OLD_PLAY = r'''
local A = ADDON
A:OnLoad()
DOC.cb[2][DOC.cb[1]](DOC.cb[2])
PLAYER.cast = { "Shred", 2000, 500 }
CURTARGET = TARGET; TARGET.cast = { "Magma Shard", 3000, 1000 }; TARGET.iamax = 2; TARGET.ia = 1
TICK()
CHECK(A.wndPlayerCast:FindChild("Text").text == "Shred  1.5s", "old layout: name and time in the one text field")
PLAYER.cast = nil; TARGET.cast = nil; TICK()
SLASH("nexuf", ""); SLASH("nexuf", "unlock"); SLASH("nexuf", "lock")
CHECK(true, "old layout: options and lock run")
'''


def run(xml_forms, play):
    global lua
    lua = lupa51.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().FORMS = tolua(xml_forms)
    lua.execute(MOCK)
    lua.execute(open(os.path.join(root, 'Locale.lua'), encoding='utf-8').read())
    lua.execute(open(os.path.join(root, 'NexUnitFrames.lua'), encoding='utf-8').read())
    lua.execute(play)
    return lua.globals().CHECKS, lua.globals().ERRORS


checks, errors = run(forms, PLAY)
OLD_FORMS = os.path.join(os.path.dirname(__file__), 'old_layout_1.1.0.xml')
old = {f.get('Name'): conv(f) for f in ET.parse(OLD_FORMS).getroot()}
c2, e2 = run(old, OLD_PLAY)
c3 = e3 = 0
for lg in ('en', 'de', 'fr'):
    c, e = run(forms, 'LG = "%s"\n' % lg + LANG_PLAY)
    c3, e3 = c3 + c, e3 + e
    # the same in the old layout (1.1.0 XML): relabelling must not crash on missing windows
    c, e = run(old, 'LG = "%s"\n' % lg + OLD_PLAY.replace('local A = ADDON', 'local A = ADDON\nA:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strLang = LG })'))
    c3, e3 = c3 + c, e3 + e
print('checks:', checks + c2 + c3, 'errors:', errors + e2 + e3)
sys.exit(1 if errors + e2 + e3 else 0)
