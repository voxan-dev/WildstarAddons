require "Window"
require "GameLib"

local SCT = {}
local translations = {
    en = {
        Title = "Combat Text", Area = "SCROLL AREA", Style = "APPEARANCE",
        Hint = "Drag the colored area to move it.", Reset = "Reset area", Preview = "Preview",
        sides = {"Incoming", "Outgoing"}, move = "Drag to move", sample = "Sample", decimal = ".",
        width = "Width", height = "Height", direction = "Scroll direction", duration = "Duration",
        font = "Font", size = "Font size", damage = "Damage", heal = "Healing",
        name = "Ability name", icon = "Icon",
        crit = "Critical hits", critSize = "Crit size", shield = "Shield", absorb = "Absorb",
        critSizes = {"Normal", "Big", "Huge", "Mega"}, multi = "MULTI",
        directions = {"Up", "Down"}, toggle = {"Off", "On"},
        fonts = {"Regular", "Bold", "Italic", "Header"},
        colors = {"Coral", "Gold", "Mint", "Ice blue", "White", "Violet", "Orange", "Pink", "Turquoise"},
    },
    de = {
        Title = "Kampftext", Area = "ANZEIGEBEREICH", Style = "DARSTELLUNG",
        Hint = "Zum Verschieben die farbige Fläche ziehen.", Reset = "Bereich zurücksetzen", Preview = "Vorschau",
        sides = {"Eingehend", "Ausgehend"}, move = "Verschieben", sample = "Beispiel", decimal = ",",
        width = "Breite", height = "Höhe", direction = "Scrollrichtung", duration = "Dauer",
        font = "Schriftart", size = "Schriftgröße", damage = "Schaden", heal = "Heilung",
        name = "Fähigkeitsname", icon = "Symbol",
        crit = "Kritische Treffer", critSize = "Krit-Größe", shield = "Schild", absorb = "Absorption",
        critSizes = {"Normal", "Groß", "Riesig", "Mega"}, multi = "MULTI",
        directions = {"Nach oben", "Nach unten"}, toggle = {"Aus", "An"},
        fonts = {"Normal", "Fett", "Kursiv", "Titel"},
        colors = {"Koralle", "Gold", "Mint", "Eisblau", "Weiß", "Violett", "Orange", "Rosa", "Türkis"},
    },
    fr = {
        Title = "Texte de combat", Area = "ZONE D’AFFICHAGE", Style = "APPARENCE",
        Hint = "Faites glisser la zone colorée pour la déplacer.", Reset = "Réinitialiser la zone", Preview = "Aperçu",
        sides = {"Reçus", "Infligés"}, move = "Déplacer", sample = "Exemple", decimal = ",",
        width = "Largeur", height = "Hauteur", direction = "Défilement", duration = "Durée",
        font = "Police", size = "Taille du texte", damage = "Dégâts", heal = "Soins",
        name = "Nom du sort", icon = "Icône",
        crit = "Coups critiques", critSize = "Taille critique", shield = "Bouclier", absorb = "Absorption",
        critSizes = {"Normal", "Grand", "Énorme", "Méga"}, multi = "MULTI",
        directions = {"Vers le haut", "Vers le bas"}, toggle = {"Non", "Oui"},
        fonts = {"Normal", "Gras", "Italique", "Titre"},
        colors = {"Corail", "Or", "Menthe", "Bleu glacier", "Blanc", "Violet", "Orange", "Rose", "Turquoise"},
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

local L, fields
local sizes = {9, 10, 11, 12, 14, 16}
local swatches = {damage = true, heal = true, crit = true, shield = true, absorb = true}
local colors = {"FF746D", "FFD468", "67F5A5", "76DEFF", "FFFFFF", "C39AFF", "FF9C53", "FF94CB", "42F0DF"}

local function localizedFields()
    -- key, caption, minimum, maximum, increment, optional display names
    return {
        {"width", L.width, 200, 600, 20},
        {"height", L.height, 120, 480, 20},
        {"direction", L.direction, 1, 2, 1, L.directions},
        {"duration", L.duration, 5, 60, 5},
        {"font", L.font, 1, #L.fonts, 1, L.fonts},
        {"size", L.size, 1, #sizes, 1, sizes},
        {"damage", L.damage, 1, #colors, 1},
        {"heal", L.heal, 1, #colors, 1},
        {"crit", L.crit, 1, #colors, 1},
        {"critsize", L.critSize, 1, #L.critSizes, 1, L.critSizes},
        {"shield", L.shield, 1, #colors, 1},
        {"absorb", L.absorb, 1, #colors, 1},
        {"name", L.name, 1, 2, 1, L.toggle},
        {"icon", L.icon, 1, 2, 1, L.toggle},
    }
end

local function defaults(i)
    return {
        x = i == 1 and -560 or 220, y = -140, width = 340, height = 260,
        direction = 1, duration = 20, font = 2, size = 5,
        damage = i, heal = 3, name = 2, icon = 2,
        crit = 7, critsize = 2, shield = 4, absorb = 6,
    }
end

local function fontName(c)
    local size = sizes[c.size]
    if c.font == 4 then return "CRB_Header" .. size end
    return "CRB_Interface" .. size .. ({"", "_B", "_I"})[c.font]
end

local function tint(index)
    return ApolloColor.new("FF" .. colors[index])
end

function SCT:OnLoad()
    L = translations[clientLanguage()]
    fields = localizedFields()
    self.config = self.config or {defaults(1), defaults(2)}
    self.side = 1
    self.doc = XmlDoc.CreateFromFile("BezSCT.xml")
    self.doc:RegisterCallback("OnReady", self)
end

function SCT:OnReady()
    if not self.doc:IsLoaded() then return end
    self.options = Apollo.LoadForm(self.doc, "Options", nil, self)
    for _, key in ipairs({"Title", "Area", "Style", "Hint"}) do
        self.options:FindChild(key):SetText(L[key])
    end
    for key, text in pairs({Incoming = L.sides[1], Outgoing = L.sides[2], Reset = L.Reset, Preview = L.Preview}) do
        self.options:FindChild(key):FindChild("Caption"):SetText(text)
    end
    self:BuildRows()
    self.lanes = {}
    for i, title in ipairs(L.sides) do
        local lane = {
            guide = Apollo.LoadForm(self.doc, "Guide", "InWorldHudStratum", self),
            wnd = Apollo.LoadForm(self.doc, "Lane", "InWorldHudStratum", self),
            active = {}, pool = {},
        }
        lane.guide:SetText(title .. "  •  " .. L.move)
        lane.guide:SetBGColor(ApolloColor.new(i == 1 and "55D85453" or "5542C5F5"))
        self.lanes[i] = lane
        self:Place(i)
    end
    self.timer = ApolloTimer.Create(1 / 30, true, "OnTick", self)
    self.timer:Stop()
    Apollo.RegisterSlashCommand("bezsct", "OnConfigure", self)
    Apollo.RegisterSlashCommand("sct", "OnConfigure", self)
    Apollo.RegisterEventHandler("CombatLogDamage", "OnDamage", self)
    Apollo.RegisterEventHandler("CombatLogDamageShields", "OnDamage", self)
    Apollo.RegisterEventHandler("CombatLogMultiHit", "OnMultiHit", self)
    Apollo.RegisterEventHandler("CombatLogMultiHitShields", "OnMultiHit", self)
    Apollo.RegisterEventHandler("CombatLogTransference", "OnTransference", self)
    Apollo.RegisterEventHandler("CombatLogHeal", "OnHeal", self)
    Apollo.RegisterEventHandler("CombatLogMultiHeal", "OnMultiHeal", self)
    Apollo.RegisterEventHandler("CombatLogAbsorption", "OnAbsorption", self)
    Apollo.RegisterEventHandler("BezSCT_Toggle", "OnConfigure", self)
    Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "RegisterMenu", self)
    Apollo.RegisterEventHandler("CharacterCreated", "SuppressNumbers", self)
    Apollo.RegisterEventHandler("ChangeWorld", "SuppressNumbers", self)
    self:RegisterMenu()
    self:SuppressNumbers()
end

function SCT:RegisterMenu()
    Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "BezSCT",
        {"BezSCT_Toggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_Abilities"})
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
    local c, lane = self.config[i], self.lanes[i]
    local screen = Apollo.GetDisplaySize()
    local x, y = math.floor(screen.nWidth / 2), math.floor(screen.nHeight / 2)
    c.x = math.max(-x, math.min(c.x, x - c.width))
    c.y = math.max(-y, math.min(c.y, y - c.height))
    lane.guide:SetAnchorOffsets(c.x, c.y, c.x + c.width, c.y + c.height)
    lane.wnd:SetAnchorOffsets(c.x, c.y, c.x + c.width, c.y + c.height)
end

function SCT:ReadPositions()
    for i, lane in ipairs(self.lanes) do
        local c = self.config[i]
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
    return self.config
end

function SCT:OnRestore(level, data)
    if level ~= GameLib.CodeEnumAddonSaveLevel.Account or not data then return end
    self.config = {defaults(1), defaults(2)}
    for i, c in ipairs(self.config) do
        local saved = data[i] or {}
        for _, f in ipairs(fields) do
            local v = saved[f[1]]
            if type(v) == "number" and v >= f[3] and v <= f[4] and (v - f[3]) % f[5] == 0 then
                c[f[1]] = v
            end
        end
        if type(saved.x) == "number" and type(saved.y) == "number" then
            c.x, c.y = saved.x, saved.y
        end
        if self.lanes then self:Place(i) end
    end
end

function SCT:BuildRows()
    self.rows = {}
    for i, f in ipairs(fields) do
        local y = 124 + (i - 1) * 32 + (i > 4 and 28 or 0)
        local row = {choices = {}}
        self.rows[i] = row
        local wnd = Apollo.LoadForm(self.doc, "Setting", self.options, self)
        wnd:SetAnchorOffsets(22, y, 442, y + 32)
        wnd:FindChild("Label"):SetText(f[2])
        if f[6] or swatches[f[1]] then
            local step = 288 / f[4]
            for j = 1, f[4] do
                local btn = Apollo.LoadForm(self.doc, "Choice", wnd, self)
                row.choices[j] = btn
                btn:SetData({i, j})
                btn:SetAnchorOffsets(132 + math.floor((j - 1) * step), 2, 128 + math.floor(j * step), 30)
                if f[6] then
                    btn:FindChild("Caption"):SetText(tostring(f[6][j]))
                else
                    btn:FindChild("Fill"):SetBGColor(tint(j))
                    btn:SetTooltip(L.colors[j])
                end
            end
        else
            row.slider = Apollo.LoadForm(self.doc, "Range", wnd, self)
            row.slider:SetData(i)
            row.slider:SetMinMax(0, (f[4] - f[3]) / f[5])
            row.value = wnd:FindChild("Value")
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

function SCT:Refresh()
    self.refreshing = true
    local c = self.config[self.side]
    highlight(self.options:FindChild("Incoming"), self.side == 1)
    highlight(self.options:FindChild("Outgoing"), self.side == 2)
    for i, f in ipairs(fields) do
        local row, v = self.rows[i], c[f[1]]
        if row.slider then
            row.slider:SetValue((v - f[3]) / f[5])
            row.value:SetText(f[1] == "duration" and string.format("%d%s%d s", math.floor(v / 10), L.decimal, v % 10) or v .. " px")
        else
            for j, btn in ipairs(row.choices) do highlight(btn, v == j, not f[6]) end
        end
    end
    self.refreshing = false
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
    if key == "Incoming" then self.side = 1 end
    if key == "Outgoing" then self.side = 2 end
    if key == "Reset" then
        self.config[self.side] = defaults(self.side)
        self:Place(self.side)
    end
    self:Refresh()
    self:Preview()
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
    local f, c = fields[i], self.config[self.side]
    if v == c[f[1]] or v < f[3] or v > f[4] then return end
    self:ReadPositions()
    c[f[1]] = v
    self:Place(self.side)
    self:Refresh()
    self:Preview(self.side)
end

local function recycle(lane, index)
    local entry = table.remove(lane.active, index)
    entry.wnd:Show(false)
    table.insert(lane.pool, entry.wnd)
end

-- Crit sizes: 1 same font, 2 two steps larger, 3 and 4 the client's big header fonts
-- (font name, line height in px).
local bigFonts = {[3] = {"CRB_HeaderLarge_O", 40}, [4] = {"CRB_HeaderGigantic_O", 60}}

local function lineHeight(c, size)
    return sizes[size or c.size] * 2 + 8
end

local function critFont(c)
    if c.critsize == 2 then
        local bigger = math.min(c.size + 2, #sizes)
        return fontName({font = c.font, size = bigger}), lineHeight(c, bigger)
    end
    local big = bigFonts[c.critsize]
    if big then return big[1], big[2] end
    return fontName(c), lineHeight(c)
end

local function chipFont(c)
    local size = sizes[math.max(1, c.size - 2)]
    return "CRB_Interface" .. size .. "_B", size * 2 + 4
end

local function withAlpha(alpha, index)
    return ApolloColor.new(string.format("%02X%s", math.max(0, math.min(255, math.floor(alpha))), colors[index]))
end

function SCT:Preview(side)
    local spell = GameLib.GetCurrentClassInnateAbilitySpell()
    for i = 1, 2 do
        if not side or side == i then
            local lane = self.lanes[i]
            for j = #lane.active, 1, -1 do
                if lane.active[j].preview then recycle(lane, j) end
            end
            self:Add(i, {kind = "absorb", amount = 800, spell = spell, preview = true})
            self:Add(i, {kind = "heal", amount = 536, crit = true, spell = spell, preview = true})
            self:Add(i, {kind = "damage", amount = 1248, shield = 300, absorb = 120, spell = spell, preview = true})
            self:Add(i, {kind = "damage", amount = 312, multi = true, spell = spell, preview = true})
            self:Add(i, {kind = "damage", amount = 2496, crit = true, spell = spell, preview = true})
        end
    end
end

-- Combat log -------------------------------------------------------------------------------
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

-- 1 = incoming (the player is the target), 2 = outgoing (the player or a pet is the caster).
local function side(caster, casterOwner, target)
    local player = GameLib.GetPlayerUnit()
    if not player then return end
    if target == player then return 1 end
    if caster == player or casterOwner == player then return 2 end
end

function SCT:OnDamage(e, multi)
    if type(e) ~= "table" then return end
    local i = side(e.unitCaster, e.unitCasterOwner, e.unitTarget)
    if not i then return end
    local health, shield, absorb = amount(e.nDamageAmount), amount(e.nShield), amount(e.nAbsorption or e.nAbsorbtion)
    local total = health + shield + absorb
    if total <= 0 then return end
    self:Add(i, {
        kind = "damage", amount = total, crit = critical(e), spell = e.splCallingSpell,
        shield = shield, absorb = absorb, blocked = health == 0, multi = multi,
    })
end

function SCT:OnMultiHit(e)
    self:OnDamage(e, true)
end

function SCT:OnHeal(e, multi)
    if type(e) ~= "table" then return end
    local i, value = side(e.unitCaster, e.unitCasterOwner, e.unitTarget), amount(e.nHealAmount)
    if not i or value <= 0 then return end
    local shields = e.eEffectType ~= nil and e.eEffectType == effect("HealShields")
    self:Add(i, {
        kind = shields and "shieldheal" or "heal", amount = value, crit = critical(e),
        spell = e.splCallingSpell, multi = multi,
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
            self:Add(i, {kind = kind, amount = value, crit = critical(e), spell = e.splCallingSpell})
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

-- Display -----------------------------------------------------------------------------------

function SCT:Add(i, hit)
    local c, lane = self.config[i], self.lanes[i]
    local baseFont, h = fontName(c), lineHeight(c)
    local font = baseFont
    if hit.crit then font, h = critFont(c) end
    h = math.max(h, lineHeight(c))
    local kind = hit.kind
    local color = c[({damage = "damage", heal = "heal", shieldheal = "shield", absorb = "absorb"})[kind]]
    local shield, absorb = hit.shield or 0, hit.absorb or 0
    if kind == "damage" and hit.crit then
        color = c.crit
    elseif kind == "damage" and hit.blocked then
        color = shield > 0 and c.shield or c.absorb
    end
    local sign = (kind == "damage") and (i == 1 and "-" or "") or "+"
    local text = sign .. hit.amount .. (hit.crit and "!" or "")

    -- Chips: how much of the hit the shield and an absorb took, and the Multi-Hit mark.
    local chips = {}
    if kind == "damage" and not (hit.blocked and (shield == 0 or absorb == 0)) then
        if shield > 0 then chips[#chips + 1] = {tostring(shield), c.shield} end
        if absorb > 0 then chips[#chips + 1] = {tostring(absorb), c.absorb} end
    end
    if hit.multi then chips[#chips + 1] = {L.multi, color} end

    local icon = c.icon == 2 and hit.spell and hit.spell:GetIcon()
    local name = c.name == 2 and hit.spell and hit.spell:GetName()
    if hit.preview and not hit.spell then
        if c.name == 2 then name = L.sample end
        if c.icon == 2 then icon = "BasicSprites:WhiteFill" end
    end
    if name == "" then name = nil end

    local cFont, cHeight = chipFont(c)
    cHeight = math.min(cHeight, h - 4)
    local rail = hit.crit and 8 or 0
    local pad = icon and icon ~= "" and lineHeight(c) or 0
    local textWidth = Apollo.GetTextWidth(font, text) + 2
    local need = rail * 2 + pad + textWidth
    for _, chip in ipairs(chips) do
        chip.width = Apollo.GetTextWidth(cFont, chip[1]) + 10
        need = need + 4 + chip.width
    end
    if name then need = need + 10 + Apollo.GetTextWidth(baseFont, name) end
    local width = math.min(c.width, need + 6)

    local wnd = table.remove(lane.pool) or Apollo.LoadForm(self.doc, "Entry", lane.wnd, self)
    local flash, left, right = wnd:FindChild("Flash"), wnd:FindChild("RailL"), wnd:FindChild("RailR")
    flash:Show(hit.crit and true or false)
    left:Show(hit.crit and true or false)
    right:Show(hit.crit and true or false)
    if hit.crit then
        flash:SetAnchorOffsets(0, 0, width, h)
        flash:SetBGColor(withAlpha(190, color))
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
    label:SetText(text)
    x = x + textWidth
    for n = 1, 3 do
        local chip, box = chips[n], wnd:FindChild("Chip" .. n)
        box:Show(chip ~= nil and x + 4 < width - rail)
        if chip and x + 4 < width - rail then
            local top = math.floor((h - cHeight) / 2)
            box:SetAnchorOffsets(x + 4, top, math.min(width - rail, x + 4 + chip.width), top + cHeight)
            box:SetBGColor(withAlpha(235, chip[2]))
            local caption = box:FindChild("Caption")
            caption:SetFont(cFont)
            caption:SetText(chip[1])
            x = x + 4 + chip.width
        end
    end
    local title = wnd:FindChild("Name")
    title:Show(name ~= nil)
    if name then
        title:SetAnchorOffsets(x + 10, 0, math.max(x + 10, width - rail), h)
        title:SetFont(baseFont)
        title:SetTextColor(tint(color))
        title:SetText(name)
    end

    table.insert(lane.active, 1, {
        wnd = wnd, flash = hit.crit and flash, color = color,
        start = GameLib.GetGameTime(), duration = c.duration / 10 * (hit.crit and 1.3 or 1),
        h = h, x = math.floor((c.width - width) / 2), width = width, preview = hit.preview,
    })
    wnd:Show(true)
    self:OnTick()
    if not self.running then
        self.running = true
        self.timer:Start()
    end
end

function SCT:OnTick()
    if self.editing then self:ReadPositions() end
    local now, busy = GameLib.GetGameTime(), self.editing
    for i, lane in ipairs(self.lanes) do
        local c = self.config[i]
        local index, edge = 1, 0
        -- Newest first. Push older lines along the scroll path on bursts.
        while index <= #lane.active do
            local entry = lane.active[index]
            local age = (now - entry.start) / entry.duration
            local distance = math.max(edge, entry.distance or 0, math.floor(age * (c.height - entry.h)))
            if age >= 1 or distance + entry.h > c.height or (entry.preview and not self.editing) then
                recycle(lane, index)
            else
                entry.distance = distance
                edge = distance + entry.h
                local y = c.direction == 1 and c.height - edge or distance
                local x = entry.x
                if entry.flash then
                    -- Crit: a bright flash that fades in under half a second and a short shake.
                    local t = now - entry.start
                    entry.flash:SetBGColor(withAlpha(190 * math.max(0, 1 - t / 0.45) + 40, entry.color))
                    if t < 0.3 then x = x + math.floor(math.sin(t * 70) * 7 * (1 - t / 0.3) + 0.5) end
                end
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

Apollo.RegisterAddon(SCT, true, "BezSCT")
