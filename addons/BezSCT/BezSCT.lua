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
        {"name", L.name, 1, 2, 1, L.toggle},
        {"icon", L.icon, 1, 2, 1, L.toggle},
    }
end

local function defaults(i)
    return {
        x = i == 1 and -560 or 220, y = -140, width = 340, height = 260,
        direction = 1, duration = 20, font = 2, size = 5,
        damage = i, heal = 3, name = 2, icon = 2,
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
    Apollo.RegisterEventHandler("CombatLogHeal", "OnHeal", self)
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
        if f[6] or f[1] == "damage" or f[1] == "heal" then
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

function SCT:Preview(side)
    local spell = GameLib.GetCurrentClassInnateAbilitySpell()
    for i = 1, 2 do
        if not side or side == i then
            local lane = self.lanes[i]
            for j = #lane.active, 1, -1 do
                if lane.active[j].preview then recycle(lane, j) end
            end
            self:Add(i, "damage", 1248, true, spell, true)
            self:Add(i, "heal", 536, false, spell, true)
        end
    end
end

function SCT:OnDamage(e)
    self:Combat(e, "damage", (e.nDamageAmount or 0) + (e.nShield or 0))
end

function SCT:OnHeal(e)
    self:Combat(e, "heal", e.nHealAmount or 0)
end

function SCT:Combat(e, kind, amount)
    local player = GameLib.GetPlayerUnit()
    if not player or amount <= 0 then return end
    local i
    if e.unitTarget == player then
        i = 1
    elseif e.unitCaster == player or e.unitCasterOwner == player then
        i = 2
    else
        return
    end
    self:Add(i, kind, amount, e.eCombatResult == GameLib.CodeEnumCombatResult.Critical, e.splCallingSpell)
end

function SCT:Add(i, kind, amount, crit, spell, preview)
    local c, lane = self.config[i], self.lanes[i]
    local font = fontName(c)
    local h = sizes[c.size] * 2 + 8
    local text = (kind == "heal" and "+" or i == 1 and "-" or "") .. amount .. (crit and "!" or "")
    local icon = c.icon == 2 and spell and spell:GetIcon()
    local name = c.name == 2 and spell and spell:GetName()
    if preview and not spell then
        if c.name == 2 then name = L.sample end
        if c.icon == 2 then icon = "BasicSprites:WhiteFill" end
    end
    if name then text = text .. "  " .. name end
    local pad = icon and icon ~= "" and h or 0
    local width = math.min(c.width, Apollo.GetTextWidth(font, text) + pad + 6)
    local x = math.floor((c.width - width) / 2)
    local wnd = table.remove(lane.pool) or Apollo.LoadForm(self.doc, "Entry", lane.wnd, self)
    local image, label = wnd:FindChild("Icon"), wnd:FindChild("Text")
    image:Show(pad > 0)
    if pad > 0 then
        image:SetSprite(icon)
        image:SetAnchorOffsets(0, 3, h - 6, h - 3)
    end
    label:SetAnchorOffsets(pad, 0, width, h)
    label:SetFont(font)
    label:SetTextColor(tint(c[kind]))
    label:SetText(text)
    table.insert(lane.active, 1, {
        wnd = wnd, start = GameLib.GetGameTime(), duration = c.duration / 10,
        h = h, x = x, width = width, preview = preview,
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
                entry.wnd:SetAnchorOffsets(entry.x, y, entry.x + entry.width, y + entry.h)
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
