require "Window"
require "GameLib"

-- NexSCT: scrolling combat text in three areas (incoming, outgoing, alerts), in the spirit of
-- MikScrollingBattleText: animation styles, sticky crits (Pow, Jiggle), merged hits, short
-- numbers, overhealing, damage type colors and alerts. WildStar flavor: holo option window,
-- shield and absorb parts as colored chips.

local SCT = {}
local VERSION = "1.6.2"
local AREAS = 3

local translations = {
    en = {
        Title = "Combat Text", Hint = "Drag the colored areas to move them.", Reset = "Reset", Preview = "Preview",
        sides = {"Incoming", "Outgoing", "Alerts"}, pages = {"Area", "Text", "Crits", "General"},
        move = "Drag to move", sample = "Sample", decimal = ".",
        width = "Width", height = "Height", anim = "Animation", direction = "Direction", align = "Alignment",
        duration = "Duration", font = "Font", size = "Font size", damage = "Damage", heal = "Healing",
        crit = "Crit color", critSize = "Crit size", sticky = "Crit style", shield = "Shield", absorb = "Absorb",
        name = "Ability name", icon = "Icon",
        school = "Type colors", abbrev = "Short numbers", overheal = "Overhealing", merge = "Merge hits", multihit = "Multi-Hits",
        min = "Minimum", combat = "Combat on/off", kill = "Killing blows", lowhp = "Low health",
        misses = "Deflect, immune", interrupts = "Interrupts",
        anims = {"Straight", "Arc", "Sideways", "Angled", "Static"}, directions = {"Up", "Down"},
        aligns = {"Left", "Center", "Right"}, stickies = {"Scroll", "Pow", "Jiggle"},
        critSizes = {"Normal", "Big", "Huge", "Mega"}, toggle = {"Off", "On"},
        fonts = {"Regular", "Bold", "Italic", "Header", "Comic"},
        colors = {"Coral", "Gold", "Mint", "Ice blue", "White", "Violet", "Orange", "Pink", "Turquoise"},
        multi = "MULTI", enter = "+ Combat", leave = "- Combat", killed = "Killing blow", low = "Low health!",
        deflect = "Deflect", immune = "Immune", interrupted = "Interrupted",
        lang = "Language", langNow = "Language: %s", langUsage = "Usage: /sct lang auto|de|en|fr",
    },
    de = {
        Title = "Kampftext", Hint = "Zum Verschieben die farbigen Flächen ziehen.", Reset = "Zurücksetzen", Preview = "Vorschau",
        sides = {"Eingehend", "Ausgehend", "Meldungen"}, pages = {"Bereich", "Schrift", "Krits", "Allgemein"},
        move = "Verschieben", sample = "Beispiel", decimal = ",",
        width = "Breite", height = "Höhe", anim = "Animation", direction = "Richtung", align = "Ausrichtung",
        duration = "Dauer", font = "Schriftart", size = "Schriftgröße", damage = "Schaden", heal = "Heilung",
        crit = "Krit-Farbe", critSize = "Krit-Größe", sticky = "Krit-Stil", shield = "Schild", absorb = "Absorption",
        name = "Fähigkeitsname", icon = "Symbol",
        school = "Schadensarten", abbrev = "Zahlen kürzen", overheal = "Überheilung", merge = "Zusammenfassen", multihit = "Multi-Hits",
        min = "Mindestwert", combat = "Kampf an/aus", kill = "Todesstöße", lowhp = "Wenig Leben",
        misses = "Abgelenkt, immun", interrupts = "Unterbrechungen",
        anims = {"Gerade", "Bogen", "Seitlich", "Schräg", "Fest"}, directions = {"Hoch", "Runter"},
        aligns = {"Links", "Mitte", "Rechts"}, stickies = {"Scrollen", "Pow", "Wackeln"},
        critSizes = {"Normal", "Groß", "Riesig", "Mega"}, toggle = {"Aus", "An"},
        fonts = {"Normal", "Fett", "Kursiv", "Titel", "Comic"},
        colors = {"Koralle", "Gold", "Mint", "Eisblau", "Weiß", "Violett", "Orange", "Rosa", "Türkis"},
        multi = "MULTI", enter = "+ Kampf", leave = "- Kampf", killed = "Todesstoß", low = "Wenig Leben!",
        deflect = "Abgelenkt", immune = "Immun", interrupted = "Unterbrochen",
        lang = "Sprache", langNow = "Sprache: %s", langUsage = "Verwendung: /sct lang auto|de|en|fr",
    },
    fr = {
        Title = "Texte de combat", Hint = "Faites glisser les zones colorées pour les déplacer.", Reset = "Réinitialiser", Preview = "Aperçu",
        sides = {"Reçus", "Infligés", "Alertes"}, pages = {"Zone", "Texte", "Critiques", "Général"},
        move = "Déplacer", sample = "Exemple", decimal = ",",
        width = "Largeur", height = "Hauteur", anim = "Animation", direction = "Sens", align = "Alignement",
        duration = "Durée", font = "Police", size = "Taille du texte", damage = "Dégâts", heal = "Soins",
        crit = "Couleur crit.", critSize = "Taille crit.", sticky = "Style crit.", shield = "Bouclier", absorb = "Absorption",
        name = "Nom du sort", icon = "Icône",
        school = "Types de dégâts", abbrev = "Nombres courts", overheal = "Soins en excès", merge = "Regrouper", multihit = "Multi-Hits",
        min = "Minimum", combat = "Combat on/off", kill = "Coups de grâce", lowhp = "Vie basse",
        misses = "Dévié, immunisé", interrupts = "Interruptions",
        anims = {"Droit", "Arc", "Latéral", "Oblique", "Fixe"}, directions = {"Haut", "Bas"},
        aligns = {"Gauche", "Centre", "Droite"}, stickies = {"Défiler", "Pow", "Secousse"},
        critSizes = {"Normal", "Grand", "Énorme", "Méga"}, toggle = {"Non", "Oui"},
        fonts = {"Normal", "Gras", "Italique", "Titre", "Comic"},
        colors = {"Corail", "Or", "Menthe", "Bleu glacier", "Blanc", "Violet", "Orange", "Rose", "Turquoise"},
        multi = "MULTI", enter = "+ Combat", leave = "- Combat", killed = "Coup de grâce", low = "Vie basse !",
        deflect = "Dévié", immune = "Immunisé", interrupted = "Interrompu",
        lang = "Langue", langNow = "Langue : %s", langUsage = "Utilisation : /sct lang auto|de|en|fr",
    },
}

local function clientLanguage()
    local ok, id = pcall(Apollo.GetConsoleVariable, "locale.languageId")
    local language = ok and ({"en", "de", "fr"})[tonumber(id)]
    if language then return language end
    local found, cancel = pcall(Apollo.GetString, "CRB_Cancel")
    if found and cancel == "Abbrechen" then return "de" end
    if found and cancel == "Annuler" then return "fr" end
    return "en"
end

-- Spracheinstellung: Index in LANGS (1 = auto). Als Auswahlfeld auf der Seite Allgemein gespeichert.
local LANGS = {"auto", "de", "en", "fr"}
local LANG_NAMES = {"Auto", "Deutsch", "English", "Français"}

local L, fields
local resolvedLang = "en"
local sizes = {9, 10, 11, 12, 14, 16}
local colors = {"FF746D", "FFD468", "67F5A5", "76DEFF", "FFFFFF", "C39AFF", "FF9C53", "FF94CB", "42F0DF"}
local swatches = {damage = true, heal = true, crit = true, shield = true, absorb = true}
local GENERAL = 4 -- the options page that holds settings for all areas
local MISS_COLOR = "D7E3EA"
-- Damage type colors (WildStar schools): physical steel, tech teal, magic violet.
local SCHOOL = {Physical = "E8EEF2", Tech = "3FE0D0", Magic = "D27BFF"}
local MERGE_WINDOW = 0.4
local POW_TIME = 0.12

local function localizedFields()
    -- key, caption, minimum, maximum, increment, display names (or nil), options page
    return {
        {"width", L.width, 200, 600, 20, nil, 1},
        {"height", L.height, 100, 480, 20, nil, 1},
        {"anim", L.anim, 1, #L.anims, 1, L.anims, 1},
        {"direction", L.direction, 1, 2, 1, L.directions, 1},
        {"align", L.align, 1, 3, 1, L.aligns, 1},
        {"duration", L.duration, 5, 60, 5, nil, 1},
        {"font", L.font, 1, #L.fonts, 1, L.fonts, 2},
        {"size", L.size, 1, #sizes, 1, sizes, 2},
        {"damage", L.damage, 1, #colors, 1, nil, 2},
        {"heal", L.heal, 1, #colors, 1, nil, 2},
        {"shield", L.shield, 1, #colors, 1, nil, 2},
        {"absorb", L.absorb, 1, #colors, 1, nil, 2},
        {"crit", L.crit, 1, #colors, 1, nil, 3},
        {"critsize", L.critSize, 1, #L.critSizes, 1, L.critSizes, 3},
        {"sticky", L.sticky, 1, #L.stickies, 1, L.stickies, 3},
        {"name", L.name, 1, 2, 1, L.toggle, 3},
        {"icon", L.icon, 1, 2, 1, L.toggle, 3},
        {"school", L.school, 1, 2, 1, L.toggle, GENERAL},
        {"abbrev", L.abbrev, 1, 2, 1, L.toggle, GENERAL},
        {"overheal", L.overheal, 1, 2, 1, L.toggle, GENERAL},
        {"merge", L.merge, 1, 2, 1, L.toggle, GENERAL},
        {"multihit", L.multihit, 1, 2, 1, L.toggle, GENERAL},
        {"min", L.min, 0, 1000, 50, nil, GENERAL},
        {"combat", L.combat, 1, 2, 1, L.toggle, GENERAL},
        {"kill", L.kill, 1, 2, 1, L.toggle, GENERAL},
        {"lowhp", L.lowhp, 1, 2, 1, L.toggle, GENERAL},
        {"misses", L.misses, 1, 2, 1, L.toggle, GENERAL},
        {"interrupts", L.interrupts, 1, 2, 1, L.toggle, GENERAL},
        {"lang", L.lang, 1, #LANGS, 1, LANG_NAMES, GENERAL},
    }
end

local function defaults(i)
    return {
        x = ({-560, 220, -170})[i], y = ({-140, -140, -400})[i],
        width = 340, height = i == 3 and 180 or 260,
        -- MSBT layout: incoming arcs to the left, outgoing to the right, alerts rise straight.
        anim = i == 3 and 1 or 2, direction = 1, align = ({3, 1, 2})[i],
        duration = i == 3 and 25 or 20, font = 2, size = 5,
        damage = ({1, 2, 1})[i], heal = 3, shield = 4, absorb = 6,
        crit = i == 3 and 2 or 7, critsize = 2, sticky = 2, name = 2, icon = 2,
    }
end

local function generalDefaults()
    return {
        school = 1, abbrev = 1, overheal = 1, merge = 2, multihit = 2, min = 0,
        combat = 2, kill = 2, lowhp = 2, misses = 2, interrupts = 2, lang = 1,
    }
end

-- Font choice 5 "Comic": the client loads no own fonts, so every character is a sprite
-- (Glyphs.xml and the widths in Glyphs.lua, both made by tools/make_glyphs.py).
local COMIC = 5

-- The characters of a text at line height h, with their left edges, and the text's width.
-- Nil if a character has no sprite (other alphabets), then the client font draws the text.
local function layoutGlyphs(text, h)
    local set = NexSCT_Glyphs
    local scale = h / set.line
    local overlap = math.floor(6 * scale + 0.5) -- neighbours share their outlines
    local list, x, right = {}, 0, 0
    for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if char == " " then
            x = x + math.floor(set.space * scale + 0.5)
        else
            local b1, b2, b3, b4 = char:byte(1, -1)
            local code = b1
            if b4 then code = nil
            elseif b3 then code = (b1 - 224) * 4096 + (b2 - 128) * 64 + (b3 - 128)
            elseif b2 then code = (b1 - 192) * 64 + (b2 - 128) end
            local width = code and set.widths[code]
            if not width then return nil end
            width = math.floor(width * scale + 0.5)
            list[#list + 1] = {string.format("u%04x", code), x, width}
            right = x + width
            x = x + width - overlap
        end
    end
    return list, right
end

local function fontName(c, size)
    size = sizes[size or c.size]
    if c.font == 4 then return "CRB_Header" .. size end
    return "CRB_Interface" .. size .. ({"", "_B", "_I", "", "_B"})[c.font]
end

local function lineHeight(c, size)
    return sizes[size or c.size] * 2 + 8
end

-- Crit size levels: 1 the area's font, 2 two steps larger, 3 and 4 the client's big header fonts.
local function levelFont(c, level)
    if level <= 1 then return fontName(c), lineHeight(c) end
    if level == 2 then
        local bigger = math.min(c.size + 2, #sizes)
        return fontName(c, bigger), lineHeight(c, bigger)
    end
    if level == 3 then return "CRB_HeaderLarge_O", 40 end
    return "CRB_HeaderGigantic_O", 60
end

local function chipFont(c)
    local size = sizes[math.max(1, c.size - 2)]
    return "CRB_Interface" .. size .. "_B", size * 2 + 4
end

local function tint(hex)
    return ApolloColor.new("FF" .. hex)
end

local function withAlpha(alpha, hex)
    return ApolloColor.new(string.format("%02X%s", math.max(0, math.min(255, math.floor(alpha))), hex))
end

-- Sprache aus Einstellung oder Client waehlen; beschriftet bei offenem Fenster alles neu.
function SCT:ApplyLanguage()
    local choice = LANGS[self.config.general.lang or 1] or "auto"
    resolvedLang = choice == "auto" and clientLanguage() or choice
    L = translations[resolvedLang] or translations.en
    fields = localizedFields()
    if self.options then self:Relabel() end
end

function SCT:Relabel()
    self.options:FindChild("Title"):SetText(L.Title)
    self.options:FindChild("Hint"):SetText(L.Hint)
    for key, text in pairs({Incoming = L.sides[1], Outgoing = L.sides[2], Alerts = L.sides[3], Reset = L.Reset, Preview = L.Preview}) do
        self.options:FindChild(key):FindChild("Caption"):SetText(text)
    end
    for p, title in ipairs(L.pages) do self.tabs[p]:FindChild("Caption"):SetText(title) end
    if self.rows then self:LabelRows() end
    if self.lanes then
        for i, lane in ipairs(self.lanes) do lane.guide:SetText(L.sides[i] .. "  •  " .. L.move) end
    end
    if self.editing then
        self:Refresh()
        self:Preview()
    end
end

function SCT:GetTranslations() return translations end
function SCT:GetLanguage() return resolvedLang end

function SCT:OnLoad()
    if not self.config then
        self.config = {areas = {}, general = generalDefaults()}
        for i = 1, AREAS do self.config.areas[i] = defaults(i) end
    end
    self:ApplyLanguage()
    self.side, self.page = 1, 1
    Apollo.LoadSprites("Glyphs.xml", "NexSCTGlyphs")
    self.glyphs = {} -- entry window -> its glyph windows per text, reused with the window
    self.doc = XmlDoc.CreateFromFile("NexSCT.xml")
    self.doc:RegisterCallback("OnReady", self)
end

function SCT:OnReady()
    if not self.doc:IsLoaded() then return end
    self.options = Apollo.LoadForm(self.doc, "Options", nil, self)
    self.options:FindChild("Brand"):SetText("NexSCT " .. VERSION)
    self.tabs = {}
    for p = 1, #L.pages do
        local tab = Apollo.LoadForm(self.doc, "Tab", self.options, self)
        local left = 22 + (p - 1) * 104
        tab:SetAnchorOffsets(left, 90, left + 100, 116)
        tab:SetData(p)
        self.tabs[p] = tab
    end
    self:BuildRows()
    self:Relabel()
    self.lanes = {}
    local guideColors = {"55D85453", "5542C5F5", "55E8C547"}
    for i, title in ipairs(L.sides) do
        local lane = {
            guide = Apollo.LoadForm(self.doc, "Guide", "InWorldHudStratum", self),
            wnd = Apollo.LoadForm(self.doc, "Lane", "InWorldHudStratum", self),
            active = {}, sticky = {}, pool = {}, row = 0,
        }
        lane.guide:SetText(title .. "  •  " .. L.move)
        lane.guide:SetBGColor(ApolloColor.new(guideColors[i]))
        self.lanes[i] = lane
        self:Place(i)
    end
    self.timer = ApolloTimer.Create(1 / 30, true, "OnTick", self)
    self.timer:Stop()
    Apollo.RegisterSlashCommand("nexsct", "OnSlash", self)
    Apollo.RegisterSlashCommand("sct", "OnSlash", self)
    Apollo.RegisterEventHandler("CombatLogDamage", "OnDamage", self)
    Apollo.RegisterEventHandler("CombatLogDamageShields", "OnDamage", self)
    Apollo.RegisterEventHandler("CombatLogMultiHit", "OnMultiHit", self)
    Apollo.RegisterEventHandler("CombatLogMultiHitShields", "OnMultiHit", self)
    Apollo.RegisterEventHandler("CombatLogTransference", "OnTransference", self)
    Apollo.RegisterEventHandler("CombatLogHeal", "OnHeal", self)
    Apollo.RegisterEventHandler("CombatLogMultiHeal", "OnMultiHeal", self)
    Apollo.RegisterEventHandler("CombatLogAbsorption", "OnAbsorption", self)
    Apollo.RegisterEventHandler("CombatLogDeflect", "OnDeflect", self)
    Apollo.RegisterEventHandler("CombatLogImmunity", "OnImmunity", self)
    Apollo.RegisterEventHandler("CombatLogInterrupted", "OnInterrupted", self)
    Apollo.RegisterEventHandler("UnitEnteredCombat", "OnCombatState", self)
    Apollo.RegisterEventHandler("NexSCT_Toggle", "OnConfigure", self)
    Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "RegisterMenu", self)
    Apollo.RegisterEventHandler("CharacterCreated", "SuppressNumbers", self)
    Apollo.RegisterEventHandler("ChangeWorld", "SuppressNumbers", self)
    self:RegisterMenu()
    self:SuppressNumbers()
end

function SCT:RegisterMenu()
    Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "NexSCT",
        {"NexSCT_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_Abilities"})
end

function SCT:SuppressNumbers()
    -- Leave quest, XP and other FloatText events and the user's console settings intact.
    local float = Apollo.GetAddon("FloatText")
    if not float then return end
    Apollo.RemoveEventHandler("DamageOrHealingDone", float)
    Apollo.RemoveEventHandler("FloaterMultiHit", float)
    Apollo.RemoveEventHandler("FloaterMultiHeal", float)
    Apollo.RemoveEventHandler("FloaterTransference", float)
end

function SCT:Place(i)
    local c, lane = self.config.areas[i], self.lanes[i]
    local screen = Apollo.GetDisplaySize()
    local x, y = math.floor(screen.nWidth / 2), math.floor(screen.nHeight / 2)
    c.x = math.max(-x, math.min(c.x, x - c.width))
    c.y = math.max(-y, math.min(c.y, y - c.height))
    lane.guide:SetAnchorOffsets(c.x, c.y, c.x + c.width, c.y + c.height)
    lane.wnd:SetAnchorOffsets(c.x, c.y, c.x + c.width, c.y + c.height)
end

function SCT:ReadPositions()
    for i, lane in ipairs(self.lanes) do
        local c = self.config.areas[i]
        local x, y = lane.guide:GetAnchorOffsets()
        if x ~= c.x or y ~= c.y then
            c.x, c.y = x, y
            lane.wnd:SetAnchorOffsets(x, y, x + c.width, y + c.height)
        end
    end
end

function SCT:OnSave(level)
    if level ~= GameLib.CodeEnumAddonSaveLevel.Account then return end
    if self.lanes then self:ReadPositions() end
    return {version = 2, areas = self.config.areas, general = self.config.general}
end

local function valid(f, v)
    return type(v) == "number" and v >= f[3] and v <= f[4] and (v - f[3]) % f[5] == 0
end

function SCT:OnRestore(level, data)
    if level ~= GameLib.CodeEnumAddonSaveLevel.Account or type(data) ~= "table" then return end
    -- 1.4 and older saved the two areas as a plain list.
    local areas = type(data.areas) == "table" and data.areas or {data[1], data[2]}
    local general = type(data.general) == "table" and data.general or {}
    self.config = {areas = {}, general = generalDefaults()}
    for i = 1, AREAS do
        local c, saved = defaults(i), type(areas[i]) == "table" and areas[i] or {}
        for _, f in ipairs(fields) do
            if f[7] ~= GENERAL and valid(f, saved[f[1]]) then c[f[1]] = saved[f[1]] end
        end
        if type(saved.x) == "number" and type(saved.y) == "number" then
            c.x, c.y = saved.x, saved.y
        end
        self.config.areas[i] = c
        if self.lanes then self:Place(i) end
    end
    for _, f in ipairs(fields) do
        if f[7] == GENERAL and valid(f, general[f[1]]) then self.config.general[f[1]] = general[f[1]] end
    end
    self:ApplyLanguage()
end

-- Options window -----------------------------------------------------------------------------

function SCT:BuildRows()
    self.rows = {}
    local count = {}
    for i, f in ipairs(fields) do
        local page = f[7]
        count[page] = (count[page] or 0) + 1
        local y = 124 + count[page] * 32
        local row = {choices = {}, page = page}
        self.rows[i] = row
        local wnd = Apollo.LoadForm(self.doc, "Setting", self.options, self)
        row.wnd = wnd
        wnd:SetAnchorOffsets(22, y, 442, y + 32)
        if f[6] or swatches[f[1]] then
            local step = 288 / f[4]
            for j = 1, f[4] do
                local btn = Apollo.LoadForm(self.doc, "Choice", wnd, self)
                row.choices[j] = btn
                btn:SetData({i, j})
                btn:SetAnchorOffsets(132 + math.floor((j - 1) * step), 2, 128 + math.floor(j * step), 30)
                if not f[6] then btn:FindChild("Fill"):SetBGColor(tint(colors[j])) end
            end
        else
            row.slider = Apollo.LoadForm(self.doc, "Range", wnd, self)
            row.slider:SetData(i)
            row.slider:SetMinMax(0, (f[4] - f[3]) / f[5])
            row.value = wnd:FindChild("Value")
        end
    end
end

-- Beschriftungen der Zeilen (Name, Auswahltexte, Farb-Tooltips); auch beim Sprachwechsel.
function SCT:LabelRows()
    for i, f in ipairs(fields) do
        local row = self.rows[i]
        row.wnd:FindChild("Label"):SetText(f[2])
        for j, btn in ipairs(row.choices) do
            if f[6] then
                btn:FindChild("Caption"):SetText(tostring(f[6][j]))
            else
                btn:SetTooltip(L.colors[j])
            end
        end
    end
end

local function highlight(btn, selected, swatch)
    btn:FindChild("Edge"):SetBGColor(ApolloColor.new(selected and "FF70F4FF" or "FF234559"))
    if swatch then
        btn:FindChild("Caption"):SetText(selected and "X" or "")
    else
        btn:FindChild("Fill"):SetBGColor(ApolloColor.new(selected and "FF116376" or "FF102937"))
        btn:FindChild("Caption"):SetTextColor(ApolloColor.new(selected and "FFFFFFFF" or "FFACCDD8"))
    end
end

function SCT:Settings(f)
    return f[7] == GENERAL and self.config.general or self.config.areas[self.side]
end

function SCT:Refresh()
    self.refreshing = true
    for i, key in ipairs({"Incoming", "Outgoing", "Alerts"}) do
        highlight(self.options:FindChild(key), self.side == i and self.page ~= GENERAL)
    end
    for p, tab in ipairs(self.tabs) do highlight(tab, self.page == p) end
    for i, f in ipairs(fields) do
        local row = self.rows[i]
        row.wnd:Show(row.page == self.page)
        if row.page == self.page then
            local v = self:Settings(f)[f[1]]
            if row.slider then
                row.slider:SetValue((v - f[3]) / f[5])
                if f[1] == "duration" then
                    row.value:SetText(string.format("%d%s%d s", math.floor(v / 10), L.decimal, v % 10))
                elseif f[1] == "min" then
                    row.value:SetText(tostring(v))
                else
                    row.value:SetText(v .. " px")
                end
            else
                for j, btn in ipairs(row.choices) do highlight(btn, v == j, not f[6]) end
            end
        end
    end
    self.refreshing = false
end

-- /sct [lang [auto|de|en|fr]]: ohne Argument das Optionsfenster, mit "lang" die Sprache.
function SCT:OnSlash(command, args)
    local word, rest = tostring(args or ""):lower():match("^%s*(%a*)%s*(%a*)")
    if word == "lang" or word == "sprache" or word == "langue" then
        local index
        for i, code in ipairs(LANGS) do if code == rest then index = i end end
        if rest ~= "" and not index then
            ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, L.langUsage, "")
            return
        end
        if index then
            self.config.general.lang = index
            self:ApplyLanguage()
            if self.options and self.editing then self:Refresh() end
        end
        local shown = LANGS[self.config.general.lang] == "auto" and ("auto → " .. resolvedLang) or resolvedLang
        ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, string.format(L.langNow, shown), "")
        return
    end
    self:OnConfigure()
end

function SCT:OnConfigure()
    if not self.options then return end
    if self.editing then return self:OnClose() end
    self.editing = true
    self:Refresh()
    for _, lane in ipairs(self.lanes) do lane.guide:Show(true) end
    self.options:Show(true)
    self.options:ToFront()
    self.timer:Start()
    self:Preview()
end

function SCT:OnClose()
    if not self.editing then return end
    self.editing = false
    self:ReadPositions()
    for i, lane in ipairs(self.lanes) do
        lane.guide:Show(false)
        self:Place(i)
    end
    self.options:Show(false)
end

function SCT:OnClick(handler, control)
    local key = control:GetName()
    if key == "Close" then return self:OnClose() end
    self:ReadPositions()
    local side = ({Incoming = 1, Outgoing = 2, Alerts = 3})[key]
    if side then
        self.side = side
        if self.page == GENERAL then self.page = 1 end
    end
    if key == "Reset" then
        if self.page == GENERAL then
            self.config.general = generalDefaults()
        else
            self.config.areas[self.side] = defaults(self.side)
            self:Place(self.side)
        end
    end
    self:Refresh()
    self:Preview()
end

function SCT:OnTab(handler, control)
    local page = control:GetData()
    if not page then return end
    self.page = page
    self:Refresh()
end

function SCT:OnSlider(handler, control, value)
    if self.refreshing or not self.editing then return end
    local i = control:GetData()
    if not i then return end
    local f = fields[i]
    self:Change(i, f[3] + math.floor(value + 0.5) * f[5])
end

function SCT:OnChoice(handler, control)
    local data = control:GetData()
    self:Change(data[1], data[2])
end

function SCT:Change(i, v)
    local f = fields[i]
    local c = self:Settings(f)
    if v == c[f[1]] or v < f[3] or v > f[4] then return end
    self:ReadPositions()
    c[f[1]] = v
    if f[1] == "lang" then self:ApplyLanguage() end
    if f[7] ~= GENERAL then self:Place(self.side) end
    self:Refresh()
    self:Preview(f[7] ~= GENERAL and self.side or nil)
end

-- Entries ------------------------------------------------------------------------------------

local function recycle(lane, list, index)
    local entry = table.remove(list, index)
    entry.wnd:Show(false)
    table.insert(lane.pool, entry.wnd)
end

function SCT:Preview(side)
    local spell = GameLib.GetCurrentClassInnateAbilitySpell()
    for i = 1, AREAS do
        if not side or side == i then
            local lane = self.lanes[i]
            for _, list in ipairs({lane.active, lane.sticky}) do
                for j = #list, 1, -1 do
                    if list[j].preview then recycle(lane, list, j) end
                end
            end
            if i == 3 then
                local c = self.config.areas[3]
                self:Add(3, {kind = "note", text = L.enter, color = colors[c.damage], preview = true})
                self:Add(3, {kind = "note", text = L.interrupted .. ": " .. L.sample, color = colors[c.shield], spell = spell, preview = true})
                self:Add(3, {kind = "note", text = L.killed .. "!", color = colors[c.crit], crit = true, preview = true})
            else
                self:Add(i, {kind = "absorb", amount = 800, spell = spell, preview = true})
                self:Add(i, {kind = "heal", amount = 536, overheal = 120, spell = spell, preview = true})
                self:Add(i, {kind = "damage", amount = 1248, shield = 300, absorb = 120, spell = spell, preview = true})
                self:Add(i, {kind = "damage", amount = 1872, count = 3, spell = spell, preview = true})
                self:Add(i, {kind = "miss", text = L.deflect, spell = spell, preview = true})
                self:Add(i, {kind = "damage", amount = 312, multi = true, spell = spell, preview = true})
                self:Add(i, {kind = "damage", amount = 2496, crit = true, spell = spell, preview = true})
            end
        end
    end
end

-- Combat log ---------------------------------------------------------------------------------
-- The amounts of one hit: nDamageAmount is what reached health, nShield what the shield took,
-- nAbsorption (spelled nAbsorbtion in some docs) what an absorb took. The hit is their sum.

local function amount(v)
    return type(v) == "number" and math.abs(v) or 0
end

local function critical(e)
    local results = GameLib.CodeEnumCombatResult
    return results ~= nil and e.eCombatResult == results.Critical
end

local function effect(name)
    local types = Spell and Spell.CodeEnumSpellEffectType
    return types and types[name]
end

local function unitName(unit)
    if not unit then return nil end
    local ok, name = pcall(unit.GetName, unit)
    return ok and type(name) == "string" and name ~= "" and name or nil
end

local function spellName(spell)
    if not spell then return nil end
    local ok, name = pcall(spell.GetName, spell)
    return ok and type(name) == "string" and name ~= "" and name or nil
end

local function schoolColor(eDamageType)
    local types = GameLib.CodeEnumDamageType
    if not types or eDamageType == nil then return nil end
    for key, hex in pairs(SCHOOL) do
        if types[key] == eDamageType then return hex end
    end
end

-- 1 = incoming (the player is the target), 2 = outgoing (the player or a pet is the caster).
local function side(caster, casterOwner, target)
    local player = GameLib.GetPlayerUnit()
    if not player then return end
    if target == player then return 1 end
    if caster == player or casterOwner == player then return 2 end
end

function SCT:Alert(text, colorKey, crit, spell)
    local c = self.config.areas[3]
    self:Add(3, {kind = "note", text = text, color = colors[c[colorKey]], crit = crit, spell = spell})
end

function SCT:CheckHealth()
    local player = GameLib.GetPlayerUnit()
    if not player or self.config.general.lowhp ~= 2 then return end
    local ok, hp = pcall(player.GetHealth, player)
    local ok2, max = pcall(player.GetMaxHealth, player)
    if not ok or not ok2 or type(hp) ~= "number" or type(max) ~= "number" or max <= 0 then return end
    if hp > 0 and hp / max < 0.35 and not self.lowWarned then
        self.lowWarned = true
        self:Alert(L.low, "damage", true)
    elseif hp / max > 0.5 then
        self.lowWarned = false
    end
end

function SCT:OnDamage(e, multi)
    if type(e) ~= "table" then return end
    local i = side(e.unitCaster, e.unitCasterOwner, e.unitTarget)
    if not i then return end
    local health, shield, absorb = amount(e.nDamageAmount), amount(e.nShield), amount(e.nAbsorption or e.nAbsorbtion)
    local total = health + shield + absorb
    if total > 0 and not (multi and self.config.general.multihit ~= 2) then
        self:Add(i, {
            kind = "damage", amount = total, crit = critical(e), spell = e.splCallingSpell,
            shield = shield, absorb = absorb, blocked = health == 0, multi = multi, school = e.eDamageType,
        })
    end
    if i == 1 then self:CheckHealth() end
    if i == 2 and e.bTargetKilled and self.config.general.kill == 2 then
        local name = unitName(e.unitTarget)
        self:Alert(name and (L.killed .. ": " .. name) or (L.killed .. "!"), "crit", true)
    end
end

function SCT:OnMultiHit(e)
    self:OnDamage(e, true)
end

function SCT:OnHeal(e, multi)
    if type(e) ~= "table" then return end
    local i, value = side(e.unitCaster, e.unitCasterOwner, e.unitTarget), amount(e.nHealAmount)
    if i == 1 then self:CheckHealth() end
    if not i or value <= 0 or (multi and self.config.general.multihit ~= 2) then return end
    local shields = e.eEffectType ~= nil and e.eEffectType == effect("HealShields")
    self:Add(i, {
        kind = shields and "shieldheal" or "heal", amount = value, crit = critical(e),
        spell = e.splCallingSpell, multi = multi, overheal = amount(e.nOverheal),
    })
end

function SCT:OnMultiHeal(e)
    self:OnHeal(e, true)
end

-- Damage to the target and heals for the caster (Stalker Nano Dart and others).
function SCT:OnTransference(e)
    if type(e) ~= "table" then return end
    self:OnDamage(e)
    local vitals = GameLib.CodeEnumVital or {}
    for _, heal in ipairs(type(e.tHealData) == "table" and e.tHealData or {}) do
        local value = amount(heal.nHealAmount)
        local i = side(e.unitCaster, e.unitCasterOwner, heal.unitHealed or e.unitCaster)
        local kind = (heal.eVitalType == nil or heal.eVitalType == vitals.Health) and "heal"
            or heal.eVitalType == vitals.ShieldCapacity and "shieldheal"
        if i and kind and value > 0 then
            self:Add(i, {kind = kind, amount = value, crit = critical(e), spell = e.splCallingSpell, overheal = amount(heal.nOverheal)})
        end
    end
end

-- An absorb shield placed on a unit.
function SCT:OnAbsorption(e)
    if type(e) ~= "table" then return end
    local i, value = side(e.unitCaster, e.unitCasterOwner, e.unitTarget), amount(e.nAmount)
    if i and value > 0 then
        self:Add(i, {kind = "absorb", amount = value, spell = e.splCallingSpell})
    end
end

function SCT:Miss(e, text)
    if type(e) ~= "table" or self.config.general.misses ~= 2 then return end
    local i = side(e.unitCaster, e.unitCasterOwner, e.unitTarget)
    if i then self:Add(i, {kind = "miss", text = text, spell = e.splCallingSpell}) end
end

function SCT:OnDeflect(e)
    self:Miss(e, L.deflect)
end

function SCT:OnImmunity(e)
    self:Miss(e, L.immune)
end

-- The player (or a pet) interrupted someone else's cast.
function SCT:OnInterrupted(e)
    if type(e) ~= "table" or self.config.general.interrupts ~= 2 then return end
    local player = GameLib.GetPlayerUnit()
    if not player or e.unitTarget == player then return end
    if e.unitCaster ~= player and e.unitCasterOwner ~= player then return end
    local name = spellName(e.splCallingSpell)
    self:Alert(name and (L.interrupted .. ": " .. name) or L.interrupted, "shield", false, e.splCallingSpell)
end

function SCT:OnCombatState(unit, inCombat)
    if unit == nil or unit ~= GameLib.GetPlayerUnit() then return end
    if not inCombat then self.lowWarned = false end
    if self.config.general.combat == 2 then
        self:Alert(inCombat and L.enter or L.leave, inCombat and "damage" or "heal", false)
    end
end

-- Display ------------------------------------------------------------------------------------

function SCT:Short(n)
    if self.config.general.abbrev ~= 2 or n < 1000 then return tostring(n) end
    local value, unit = n / 1000, "k"
    if n >= 1000000 then value, unit = n / 1000000, "M" end
    local text = string.format("%.1f", value):gsub("%.0$", ""):gsub("%.", L.decimal)
    return text .. unit
end

-- Text color of a hit, as hex.
function SCT:HitColor(c, hit)
    if hit.kind == "note" then return hit.color end
    if hit.kind == "miss" then return MISS_COLOR end
    if hit.kind == "damage" then
        if hit.crit then return colors[c.crit] end
        if hit.blocked then return colors[(hit.shield or 0) > 0 and c.shield or c.absorb] end
        local school = self.config.general.school == 2 and schoolColor(hit.school)
        return school or colors[c.damage]
    end
    return colors[c[({heal = "heal", shieldheal = "shield", absorb = "absorb"})[hit.kind]]]
end

-- Lay out one line: [rail][icon][number][chips][name][rail]. Sets the entry's width and height.
function SCT:Render(i, entry, level)
    local c, hit, wnd = self.config.areas[i], entry.hit, entry.wnd
    local baseFont = fontName(c)
    local font, h = baseFont, lineHeight(c)
    if hit.crit then font, h = levelFont(c, level) end
    h = math.max(h, lineHeight(c))
    local color = self:HitColor(c, hit)
    local text
    if hit.kind == "note" or hit.kind == "miss" then
        text = hit.text
    else
        text = ((hit.kind == "damage") and (i == 1 and "-" or "") or "+") .. self:Short(hit.amount)
    end

    -- Chips: shield and absorb parts, overhealing, Multi-Hit mark and merged hit count.
    local shield, absorb = hit.shield or 0, hit.absorb or 0
    local chips = {}
    if hit.kind == "damage" and not (hit.blocked and (shield == 0 or absorb == 0)) then
        if shield > 0 then chips[#chips + 1] = {self:Short(shield), colors[c.shield], 235} end
        if absorb > 0 then chips[#chips + 1] = {self:Short(absorb), colors[c.absorb], 235} end
    end
    if (hit.overheal or 0) > 0 and self.config.general.overheal == 2 then
        chips[#chips + 1] = {"(" .. self:Short(hit.overheal) .. ")", color, 110}
    end
    if hit.multi then chips[#chips + 1] = {L.multi, color, 235} end
    if (hit.count or 1) > 1 then chips[#chips + 1] = {"×" .. hit.count, color, 235} end

    local icon = c.icon == 2 and hit.spell and hit.spell:GetIcon()
    local name = hit.kind ~= "note" and c.name == 2 and spellName(hit.spell)
    if hit.preview and not hit.spell then
        if c.name == 2 and hit.kind ~= "note" then name = L.sample end
        if c.icon == 2 then icon = "BasicSprites:WhiteFill" end
    end
    if icon == "" then icon = nil end

    local cFont, cHeight = chipFont(c)
    cHeight = math.min(cHeight, h - 4)
    -- Names and words are a bit smaller than the numbers, as with the client fonts.
    local comic = c.font == COMIC
    local textSize = hit.amount and h or math.floor(h * 0.8)
    local nameSize = math.floor(lineHeight(c) * 0.75)
    local function measure(fontUsed, str, size)
        if comic then
            local glyphs, width = layoutGlyphs(str, size)
            if glyphs then return width, glyphs end
        end
        return Apollo.GetTextWidth(fontUsed, str)
    end
    local rail = hit.crit and 8 or 0
    local pad = icon and lineHeight(c) or 0
    local textWidth, glyphs = measure(font, text, textSize)
    textWidth = textWidth + 2
    local need = rail * 2 + pad + textWidth
    for n = 1, math.min(#chips, 3) do
        local chipWidth, chipGlyphs = measure(cFont, chips[n][1], cHeight)
        chips[n].width, chips[n].glyphs = chipWidth + 10, chipGlyphs
        need = need + 4 + chips[n].width
    end
    local nameWidth, nameGlyphs
    if name then
        nameWidth, nameGlyphs = measure(baseFont, name, nameSize)
        need = need + 10 + nameWidth
    end
    local width = math.min(c.width, need + 6)

    local flash, left, right = wnd:FindChild("Flash"), wnd:FindChild("RailL"), wnd:FindChild("RailR")
    for _, part in ipairs({flash, left, right}) do part:Show(hit.crit and true or false) end
    if hit.crit then
        flash:SetAnchorOffsets(0, 0, width, h)
        left:SetAnchorOffsets(0, 2, 3, h - 2)
        right:SetAnchorOffsets(width - 3, 2, width, h - 2)
        left:SetBGColor(tint(color))
        right:SetBGColor(tint(color))
    end

    local x = rail
    local image = wnd:FindChild("Icon")
    image:Show(pad > 0)
    if pad > 0 then
        image:SetSprite(icon)
        local top = math.floor((h - pad) / 2)
        image:SetAnchorOffsets(x, top + 3, x + pad - 6, top + pad - 3)
        x = x + pad
    end
    local label = wnd:FindChild("Text")
    label:SetAnchorOffsets(x, 0, math.min(width - rail, x + textWidth), h)
    label:SetFont(font)
    label:SetTextColor(tint(color))
    self:Write(wnd, "Text", label, text, glyphs, textSize, h, color, math.min(width - rail - x, textWidth))
    x = x + textWidth
    for n = 1, 3 do
        local chip, box = chips[n], wnd:FindChild("Chip" .. n)
        local fits = chip ~= nil and x + 4 < width - rail
        box:Show(fits)
        if fits then
            local top = math.floor((h - cHeight) / 2)
            box:SetAnchorOffsets(x + 4, top, math.min(width - rail, x + 4 + chip.width), top + cHeight)
            box:SetBGColor(withAlpha(chip[3], chip[2]))
            local caption = box:FindChild("Caption")
            caption:SetFont(cFont)
            self:Write(wnd, "Chip" .. n, caption, chip[1], chip.glyphs, cHeight, cHeight, "FFFFFF",
                math.min(width - rail - x - 4, chip.width), 5)
            x = x + 4 + chip.width
        end
    end
    local title = wnd:FindChild("Name")
    title:Show(name and true or false)
    if name then
        title:SetAnchorOffsets(x + 10, 0, math.max(x + 10, width - rail), h)
        title:SetFont(baseFont)
        title:SetTextColor(tint(color))
    end
    self:Write(wnd, "Name", title, name or "", nameGlyphs, nameSize, h, color, width - rail - x - 10)
    entry.width, entry.h, entry.color = width, h, color
end

-- Puts a text into a label: as sprites if there are glyphs, else in the label's font.
-- size is the glyphs' line height, inside the label's height, left the margin, room the width.
function SCT:Write(wnd, slot, label, text, glyphs, size, height, color, room, left)
    label:SetText(glyphs and "" or text)
    glyphs = glyphs or {}
    self.glyphs[wnd] = self.glyphs[wnd] or {}
    local used = self.glyphs[wnd][slot] or {}
    self.glyphs[wnd][slot] = used
    local scale = size / NexSCT_Glyphs.line
    local top = math.floor((height - size) / 2) - math.floor(NexSCT_Glyphs.above * scale + 0.5)
    local bottom = top + math.floor(NexSCT_Glyphs.height * scale + 0.5)
    left = left or 0
    for n = 1, math.max(#glyphs, #used) do
        local g, box = glyphs[n], used[n]
        -- What would stick out of the line is left away.
        if g and g[2] + g[3] > room + 2 then g = nil end
        if g then
            if not box then
                box = Apollo.LoadForm(self.doc, "Glyph", label, self)
                used[n] = box
            end
            box:SetSprite("NexSCTGlyphs:" .. g[1])
            box:SetBGColor(tint(color))
            box:SetAnchorOffsets(left + g[2], top, left + g[2] + g[3], bottom)
        end
        if box then box:Show(g ~= nil) end
    end
end

local function mergeKey(i, hit)
    if hit.kind ~= "damage" and hit.kind ~= "heal" and hit.kind ~= "shieldheal" then return nil end
    local name = spellName(hit.spell)
    if not name then return nil end
    return table.concat({i, hit.kind, name, hit.crit and "c" or "", hit.multi and "m" or ""}, ":")
end

function SCT:Add(i, hit)
    local c, lane, general = self.config.areas[i], self.lanes[i], self.config.general
    local now = GameLib.GetGameTime()
    if hit.amount and not hit.crit and not hit.preview and hit.amount < general.min then return end

    -- Merge AoE hits and quick ticks of the same ability into the line already on screen.
    local key = general.merge == 2 and not hit.preview and mergeKey(i, hit)
    if key then
        for _, list in ipairs({lane.active, lane.sticky}) do
            for _, entry in ipairs(list) do
                if entry.key == key and now - entry.updated < MERGE_WINDOW then
                    local old = entry.hit
                    old.amount = old.amount + hit.amount
                    old.shield = (old.shield or 0) + (hit.shield or 0)
                    old.absorb = (old.absorb or 0) + (hit.absorb or 0)
                    old.overheal = (old.overheal or 0) + (hit.overheal or 0)
                    old.blocked = old.blocked and hit.blocked
                    old.count = (old.count or 1) + 1
                    entry.updated = now
                    self:Render(i, entry, entry.level)
                    return
                end
            end
        end
    end

    local sticky = hit.crit and c.sticky > 1
    local entry = {
        hit = hit, key = key or nil, start = now, updated = now, preview = hit.preview,
        wnd = table.remove(lane.pool) or Apollo.LoadForm(self.doc, "Entry", lane.wnd, self),
        duration = c.duration / 10 * (hit.crit and 1.3 or 1),
        jiggle = sticky and c.sticky == 3, level = c.critsize,
    }
    if sticky and c.sticky == 2 then
        -- Pow: the crit appears one size larger and snaps to its own size.
        entry.level, entry.pow = math.min(c.critsize + 1, 4), true
    end
    lane.row = lane.row % math.max(1, math.floor(c.height / lineHeight(c))) + 1
    entry.row = lane.row
    entry.bend = (#lane.active % 2 == 0) and 1 or -1
    self:Render(i, entry, entry.level)
    table.insert(sticky and lane.sticky or lane.active, 1, entry)
    entry.wnd:Show(true)
    self:OnTick()
    if not self.running then
        self.running = true
        self.timer:Start()
    end
end

local function clamp(v, low, high)
    return math.max(low, math.min(high, v))
end

-- Horizontal position for an animation at progress p (0 to 1).
local function animX(c, entry, p)
    local room = math.max(0, c.width - entry.width)
    local base = c.align == 1 and 0 or c.align == 3 and room or math.floor(room / 2)
    local out = c.align == 3 and -1 or c.align == 1 and 1 or entry.bend
    if c.anim == 2 then
        return clamp(base + out * math.floor(room * 0.9 * 4 * p * (1 - p) + 0.5), 0, room)
    elseif c.anim == 3 then
        return clamp(base + out * math.floor(p * room * (c.align == 2 and 0.5 or 1) + 0.5), 0, room)
    elseif c.anim == 4 then
        return clamp(base + out * math.floor(p * room * 0.6 + 0.5), 0, room)
    end
    return base
end

function SCT:Effects(entry, now, x, y)
    local t = now - entry.start
    if entry.hit.crit then
        entry.wnd:FindChild("Flash"):SetBGColor(withAlpha(190 * math.max(0, 1 - t / 0.45) + 40, entry.color))
        if not entry.jiggle and t < 0.3 then x = x + math.floor(math.sin(t * 70) * 7 * (1 - t / 0.3) + 0.5) end
    end
    if entry.jiggle and t < entry.duration * 0.8 then
        x, y = x + math.random(-3, 3), y + math.random(-2, 2)
    end
    return x, y
end

function SCT:OnTick()
    if self.editing then self:ReadPositions() end
    local now, busy = GameLib.GetGameTime(), self.editing
    for i, lane in ipairs(self.lanes) do
        local c = self.config.areas[i]

        -- Sticky crits: stacked around the middle of the area, they stay put and fade.
        local offset, index = 0, 1
        while index <= #lane.sticky do
            local entry = lane.sticky[index]
            local t = now - entry.start
            if entry.pow and t >= POW_TIME then
                entry.pow = false
                entry.level = c.critsize
                self:Render(i, entry, entry.level)
            end
            local age = t / entry.duration
            local y = math.floor((c.height - entry.h) / 2) + (c.direction == 1 and -offset or offset)
            if age >= 1 or y < 0 or y + entry.h > c.height or (entry.preview and not self.editing) then
                recycle(lane, lane.sticky, index)
            else
                offset = offset + entry.h
                local room = math.max(0, c.width - entry.width)
                local x = c.align == 1 and 0 or c.align == 3 and room or math.floor(room / 2)
                x, y = self:Effects(entry, now, x, y)
                entry.wnd:SetAnchorOffsets(x, y, x + entry.width, y + entry.h)
                entry.wnd:SetOpacity(math.min(1, (1 - age) * 4))
                index = index + 1
                busy = true
            end
        end

        -- Scrolling lines, newest first. Older lines are pushed along the path on bursts.
        local edge = 0
        index = 1
        while index <= #lane.active do
            local entry = lane.active[index]
            local age = (now - entry.start) / entry.duration
            local travel = math.max(0, c.height - entry.h)
            local x, y, gone
            if c.anim == 3 then
                local top = (entry.row - 1) * lineHeight(c)
                y = c.direction == 1 and c.height - top - entry.h or top
                x = animX(c, entry, age)
                gone = age >= 1 or y < 0 or y + entry.h > c.height
            else
                local moving = c.anim == 5 and 0 or math.floor(age * travel)
                local distance = math.max(edge, entry.distance or 0, moving)
                gone = age >= 1 or distance + entry.h > c.height
                entry.distance = distance
                edge = distance + entry.h
                y = c.direction == 1 and c.height - edge or distance
                x = animX(c, entry, travel > 0 and distance / travel or 0)
            end
            if gone or (entry.preview and not self.editing) then
                recycle(lane, lane.active, index)
            else
                x, y = self:Effects(entry, now, x, y)
                entry.wnd:SetAnchorOffsets(x, y, x + entry.width, y + entry.h)
                entry.wnd:SetOpacity(math.min(1, (1 - age) * 4))
                index = index + 1
                busy = true
            end
        end
    end
    if not busy then
        self.timer:Stop()
        self.running = false
    end
end

Apollo.RegisterAddon(SCT, true, "NexSCT")
