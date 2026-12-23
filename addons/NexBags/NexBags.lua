-----------------------------------------------------------------------------------------------
-- NexBags: flaches Taschenfenster als Ersatz fuer die Carbine-Taschen ("Inventory").
--
-- Aufbau:
--   * Raster: das eingebaute Taschenraster des Clients (Fensterklasse BagWindow). Ziehen,
--     Rechtsklick (benutzen/anlegen/verkaufen), Shift-Klick (teilen), Tooltip und Neu-Markierung
--     macht der Client selbst.
--   * Im Raster eine eigene Ebene ("Overlay", Kind des BagWindow, damit sie ueber den Symbolen
--     gezeichnet wird und mitscrollt) mit einem Feld je Taschenplatz:
--       - kraeftige Qualitaetsrahmen (1-3 px einstellbar, Standard 3),
--       - Abdunkeln aller Felder, die nicht zur Suche passen,
--       - Klickfang fuer die Loesch-Kombi (z. B. Strg+Alt+Rechtsklick). Der Klickfang ist nur
--         aktiv, solange die Tasten gedrueckt sind; sonst gehen alle Klicks ans Raster.
--   * Suche wie NexVendorSearch: mehrere Woerter, alle muessen passen (Name, Kategorie, Typ),
--     Esc leert. Treffer stehen vorn, der Rest wird abgedunkelt.
--   * Fusszeile: freie Plaetze, Geld, Muellwert, "Verwerten", "Muell verkaufen" (nur bei offenem Haendler).
--   * Fenster "Verwerten": Ersatz fuer Carbines ImprovedSalvage, das mit "Inventory" wegfaellt.
--
-- Grenzen (API 16, docs/community/lua-api im Bezgelor-Repo):
--   * Gegenstaende wirklich umsortieren geht nicht: BagWindow:SwapBagItems hat laut Client-Doku
--     keine Implementierung. Sortieren aendert nur die Anzeige, wie bei Carbine.
--   * Lua kann nichts selbst loeschen. Das darf nur der geschuetzte Knopf ActionConfirmButton
--     (Typ DeleteItem) nach einem echten Mausklick. Die Loesch-Kombi legt diesen Knopf deshalb
--     direkt unter die Maus; der zweite Klick an derselben Stelle loescht.
--   * Dasselbe gilt fuers Verwerten (Typ SalvageItem): jede Zeile der Liste ist so ein Knopf, ein
--     Klick verwertet genau einen Gegenstand. "Alle auf einmal" geht nicht.
--   * Die Lage der Felder rechnet NexBags aus Feldgroesse und Felder pro Zeile nach. Dass sie im Spiel genau auf den Feldern des Rasters liegt, ist noch ungeprueft.
-----------------------------------------------------------------------------------------------

require "Window"
require "GameLib"
require "Item"
require "Money"
require "Unit"

local NexBags = {}

local kstrVersion = "0.1.1"
local knSaveVersion = 1
local knJunkCategory = 94        -- Item-Kategorie "Junk"; dieselbe Pruefung macht Bezgelor in Vendor.sell_junk
local knMinWidth, knMinHeight = 340, 320   -- 340: Muelltext + zwei Knoepfe in der Fusszeile
local knRefreshDelay = 0.25      -- Sekunden: mehrere UpdateInventory-Ereignisse zu einem Neuaufbau buendeln
local knSalvageRetry = 1.5       -- Sekunden: antwortet der Server nicht aufs Verwerten, Zeile wieder freigeben
local knTick = 0.1               -- Sekunden: Scrollposition und Tasten der Loesch-Kombi abfragen

-- Qualitaet 1..7 (Item.CodeEnumItemQuality: Inferior .. Artifact). Kraeftiger als die Client-Rahmen.
local ktQualityColor = {
	[1] = "8a8a8a", [2] = "f0f0f0", [3] = "2ee05a", [4] = "2f8bff",
	[5] = "b65cff", [6] = "ff9a1f", [7] = "ff4fd0",
}

local ktSortModes = { "slot", "name", "quality", "category", "value" }
local ktCombos = { "ctrl+alt", "ctrl+shift", "alt+shift", "off" }
local ktBorders = { 1, 2, 3 }
local ktSquares = { 36, 40, 44, 48 }

local ktLangNames = { de = "Deutsch", en = "English", fr = "Français" }
local kaLangCycle = { "auto", "de", "en", "fr" }

local ktStrings = {
	en = {
		title = "Bags", prompt = "Search bags …", menu = "Bags", bags = "Bags", money = "Money",
		promptTip = "Name, category or type. Several words: all must match. Esc clears.",
		sort = { slot = "Bag order", name = "Name", quality = "Quality", category = "Category", value = "Value" },
		sortTip = "Click: next sort order, right-click: previous.\nOnly changes the display, items stay in their slots.",
		free = "Free %d / %d", freeTip = "Free bag slots",
		hits = "%d matches", hitsNone = "No matches",
		junkLine = "Junk: %d · %s", junkNone = "No junk",
		sellJunk = "Sell junk", sellJunkTip = "Sells all junk (only while a vendor window is open).",
		needVendor = "Open a vendor first.",
		salvage = "Salvage", salvageTip = "Lists everything in your bags that can be salvaged.",
		salvageCount = "Salvage (%d)", salvageHint = "Click an item to salvage it.", salvageNone = "Nothing to salvage in your bags.",
		salvageKeyMark = "Key", salvageKeyText = "Salvaging %s uses a key. Keys: %s", salvageNoKey = "You need a key to salvage %s.",
		options = "Options", optionsTip = "Delete combo, frame width, dimming, slot size",
		combo = { ["ctrl+alt"] = "Ctrl+Alt", ["ctrl+shift"] = "Ctrl+Shift", ["alt+shift"] = "Alt+Shift", off = "off" },
		optCombo = "Destroy: %s + right-click", optComboOff = "Destroy by key combo: off",
		optBorder = "Quality frame: %d px", optDim = "Search dims other slots: %s", optSize = "Slot size: %d px",
		on = "on", off = "off", optTip = "Click: next value, right-click: previous",
		comboHint = "Right-click destroys",
		deleteText = "Destroy %s?", delete = "Destroy", cancel = "Cancel", ok = "Split",
		close = "Close (B or /nb)",
		optLang = "Language: %s", optLangTip = "Click: next language, right-click: previous (auto, Deutsch, English, Français)",
		langAuto = "Auto",
		langInfo = "NexBags language: %s", langSet = "NexBags language set to %s. The interface menu name changes after /reloadui.",
		langUsage = "Usage: /nb lang [auto|de|en|fr]",
		help = "NexBags %s: /nb (show/hide), /nb options, /nb salvage, /nb reset (window position), /nb lang [auto|de|en|fr]",
		coins = { "p", "g", "s", "c" },
	},
	de = {
		title = "Taschen", prompt = "Taschen durchsuchen …", menu = "Taschen", bags = "Taschen", money = "Geld",
		promptTip = "Name, Kategorie oder Typ. Mehrere Wörter: alle müssen passen. Esc leert.",
		sort = { slot = "Taschen", name = "Name", quality = "Qualität", category = "Kategorie", value = "Wert" },
		sortTip = "Klick: nächste Sortierung, Rechtsklick: vorherige.\nÄndert nur die Anzeige, die Gegenstände bleiben auf ihren Plätzen.",
		free = "Frei %d / %d", freeTip = "Freie Taschenplätze",
		hits = "%d Treffer", hitsNone = "Keine Treffer",
		junkLine = "Müll: %d · %s", junkNone = "Kein Müll",
		sellJunk = "Müll verkaufen", sellJunkTip = "Verkauft allen Müll (nur bei offenem Händlerfenster).",
		needVendor = "Erst einen Händler öffnen.",
		salvage = "Verwerten", salvageTip = "Listet alles in den Taschen auf, was sich verwerten lässt.",
		salvageCount = "Verwerten (%d)", salvageHint = "Klick auf einen Gegenstand verwertet ihn.", salvageNone = "Nichts zum Verwerten in den Taschen.",
		salvageKeyMark = "Schlüssel", salvageKeyText = "%s verwerten verbraucht einen Schlüssel. Schlüssel: %s", salvageNoKey = "Zum Verwerten von %s fehlt ein Schlüssel.",
		options = "Optionen", optionsTip = "Lösch-Kombi, Rahmenstärke, Abdunkeln, Feldgröße",
		combo = { ["ctrl+alt"] = "Strg+Alt", ["ctrl+shift"] = "Strg+Shift", ["alt+shift"] = "Alt+Shift", off = "aus" },
		optCombo = "Zerstören: %s + Rechtsklick", optComboOff = "Zerstören per Tasten: aus",
		optBorder = "Qualitätsrahmen: %d px", optDim = "Suche dunkelt Rest ab: %s", optSize = "Feldgröße: %d px",
		on = "an", off = "aus", optTip = "Klick: nächster Wert, Rechtsklick: vorheriger",
		comboHint = "Rechtsklick zerstört",
		deleteText = "%s zerstören?", delete = "Zerstören", cancel = "Abbrechen", ok = "Teilen",
		close = "Schließen (B oder /nb)",
		optLang = "Sprache: %s", optLangTip = "Klick: nächste Sprache, Rechtsklick: vorherige (auto, Deutsch, English, Français)",
		langAuto = "Auto",
		langInfo = "NexBags-Sprache: %s", langSet = "NexBags-Sprache gesetzt: %s. Der Name im Interface-Menü ändert sich nach /reloadui.",
		langUsage = "Verwendung: /nb lang [auto|de|en|fr]",
		help = "NexBags %s: /nb (zeigen/verbergen), /nb optionen, /nb verwerten, /nb reset (Fensterposition), /nb lang [auto|de|en|fr]",
		coins = { "P", "G", "S", "K" },
	},
	fr = {
		title = "Sacs", prompt = "Rechercher dans les sacs …", menu = "Sacs", bags = "Sacs", money = "Argent",
		promptTip = "Nom, catégorie ou type. Plusieurs mots : tous doivent correspondre. Échap efface.",
		sort = { slot = "Ordre des sacs", name = "Nom", quality = "Qualité", category = "Catégorie", value = "Valeur" },
		sortTip = "Clic : tri suivant, clic droit : tri précédent.\nChange seulement l'affichage, les objets restent à leur place.",
		free = "Libres %d / %d", freeTip = "Emplacements de sac libres",
		hits = "%d résultats", hitsNone = "Aucun résultat",
		junkLine = "Camelote : %d · %s", junkNone = "Pas de camelote",
		sellJunk = "Vendre la camelote", sellJunkTip = "Vend toute la camelote (seulement quand la fenêtre d'un marchand est ouverte).",
		needVendor = "Ouvrez d'abord un marchand.",
		salvage = "Recycler", salvageTip = "Liste tout ce qui peut être recyclé dans vos sacs.",
		salvageCount = "Recycler (%d)", salvageHint = "Cliquez sur un objet pour le recycler.", salvageNone = "Rien à recycler dans vos sacs.",
		salvageKeyMark = "Clé", salvageKeyText = "Recycler %s consomme une clé. Clés : %s", salvageNoKey = "Il vous faut une clé pour recycler %s.",
		options = "Options", optionsTip = "Touches de destruction, épaisseur du cadre, atténuation, taille des cases, langue",
		combo = { ["ctrl+alt"] = "Ctrl+Alt", ["ctrl+shift"] = "Ctrl+Maj", ["alt+shift"] = "Alt+Maj", off = "non" },
		optCombo = "Détruire : %s + clic droit", optComboOff = "Destruction par touches : non",
		optBorder = "Cadre de qualité : %d px", optDim = "La recherche atténue le reste : %s", optSize = "Taille des cases : %d px",
		on = "oui", off = "non", optTip = "Clic : valeur suivante, clic droit : valeur précédente",
		comboHint = "Le clic droit détruit",
		deleteText = "Détruire %s ?", delete = "Détruire", cancel = "Annuler", ok = "Diviser",
		close = "Fermer (B ou /nb)",
		optLang = "Langue : %s", optLangTip = "Clic : langue suivante, clic droit : précédente (auto, Deutsch, English, Français)",
		langAuto = "Auto",
		langInfo = "Langue de NexBags : %s", langSet = "Langue de NexBags réglée sur %s. Le nom dans le menu d'interface change après /reloadui.",
		langUsage = "Utilisation : /nb lang [auto|de|en|fr]",
		help = "NexBags %s : /nb (afficher/masquer), /nb options, /nb recycler, /nb reset (position de la fenêtre), /nb lang [auto|de|en|fr]",
		coins = { "p", "o", "a", "c" },
	},
}

local function DetectLanguage()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 1 then return "en" elseif nId == 3 then return "fr" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and strCancel == "Abbrechen" then return "de" end
	return "en"
end

-----------------------------------------------------------------------------------------------
-- Hilfen
-----------------------------------------------------------------------------------------------

-- Methode sicher aufrufen: fehlt sie oder wirft sie einen Fehler, kommt nil zurueck.
local function Call(obj, strMethod, ...)
	if not obj or type(obj[strMethod]) ~= "function" then return nil end
	local ok, v = pcall(obj[strMethod], obj, ...)
	if ok then return v end
	return nil
end

local function Lower(s)
	return string.lower(s or "")
end

-- "Rostige  Schraube" -> { "rostige", "schraube" }
local function Words(str)
	local t = {}
	for w in Lower(str):gmatch("%S+") do table.insert(t, w) end
	return t
end

local function Cycle(tList, vCurrent, nStep)
	local nIndex = 1
	for i, v in ipairs(tList) do if v == vCurrent then nIndex = i end end
	return tList[(nIndex - 1 + nStep) % #tList + 1]
end

local function InList(tList, v)
	for _, x in ipairs(tList) do if x == v then return true end end
	return false
end

local function IsJunk(item)
	return Call(item, "GetItemCategory") == knJunkCategory
end

-- Gehoert der Gegenstand in die Verwerten-Liste? Dieselbe Auswahl wie bei Carbine: verwertbar, aber
-- nicht "automatisch" (CanAutoSalvage = Beutel und Kisten, die der Rechtsklick im Raster oeffnet).
local function IsSalvageable(item)
	return Call(item, "CanSalvage") == true and not Call(item, "CanAutoSalvage")
end

-- Verkaufswert eines ganzen Stapels in Kupfer (nur Credits; andere Waehrungen zaehlen nicht mit).
local function StackValue(item)
	local monPrice = Call(item, "GetSellPrice")
	if not monPrice then return 0 end
	local eType = Call(monPrice, "GetMoneyType")
	if eType ~= nil and Money.CodeEnumCurrencyType and eType ~= Money.CodeEnumCurrencyType.Credits then
		return 0
	end
	local nEach = Call(monPrice, "GetAmount") or 0
	local nCount = Call(item, "GetStackCount") or 1
	return nEach * math.max(nCount, 1)
end

-- Kupfer -> "1 G 02 S 50 K" (hoechstens drei Stellen)
local function FormatMoney(nCopper, tCoins)
	nCopper = math.floor(nCopper or 0)
	if nCopper <= 0 then return "0 " .. tCoins[4] end
	local tParts = {
		math.floor(nCopper / 1000000),
		math.floor(nCopper / 10000) % 100,
		math.floor(nCopper / 100) % 100,
		nCopper % 100,
	}
	local tOut, nShown = {}, 0
	for i = 1, 4 do
		if (tParts[i] > 0 or nShown > 0) and nShown < 3 then
			local strNum = nShown == 0 and tostring(tParts[i]) or string.format("%02d", tParts[i])
			table.insert(tOut, strNum .. " " .. tCoins[i])
			nShown = nShown + 1
		end
	end
	return table.concat(tOut, " ")
end

-- Ist die eingestellte Tastenkombi gerade gedrueckt? (Apollo.IsControlKeyDown & Co., wie im Carbine-Vendor)
local function ComboHeld(strCombo)
	if strCombo == "off" then return false end
	local bCtrl = Apollo.IsControlKeyDown and Apollo.IsControlKeyDown() or false
	local bAlt = Apollo.IsAltKeyDown and Apollo.IsAltKeyDown() or false
	local bShift = Apollo.IsShiftKeyDown and Apollo.IsShiftKeyDown() or false
	if strCombo == "ctrl+alt" then return bCtrl and bAlt end
	if strCombo == "ctrl+shift" then return bCtrl and bShift end
	if strCombo == "alt+shift" then return bAlt and bShift end
	return false
end

-----------------------------------------------------------------------------------------------
-- Sortierung (Vergleichsfunktionen wie bei Carbine: -1 = links zuerst, 1 = rechts zuerst).
-- Gleichstand wird ueber die Inventar-ID aufgeloest, damit die Reihenfolge eindeutig ist und
-- die Rahmen-Ebene dieselbe Reihenfolge nachrechnen kann wie der Client.
-----------------------------------------------------------------------------------------------

local function Cmp(a, b)
	if a < b then return -1 elseif a > b then return 1 end
	return 0
end

local function ByName(l, r) return Cmp(Call(l, "GetName") or "", Call(r, "GetName") or "") end

local ktComparers = {
	name = ByName,
	quality = function(l, r)
		local n = Cmp(Call(r, "GetItemQuality") or 0, Call(l, "GetItemQuality") or 0)
		if n ~= 0 then return n end
		return ByName(l, r)
	end,
	category = function(l, r)
		local n = Cmp(Call(l, "GetItemCategoryName") or "", Call(r, "GetItemCategoryName") or "")
		if n ~= 0 then return n end
		return ByName(l, r)
	end,
	value = function(l, r)
		local n = Cmp(StackValue(r), StackValue(l))
		if n ~= 0 then return n end
		return ByName(l, r)
	end,
}

-----------------------------------------------------------------------------------------------
-- Start
-----------------------------------------------------------------------------------------------

function NexBags:new(o)
	o = o or {}
	setmetatable(o, self)
	self.__index = self
	o.tSettings = { strSort = "slot", strCombo = "ctrl+alt", nBorder = 3, bDim = true, nSquare = 40, tOffsets = nil }
	o.tWords = {}
	o.bVendorOpen = false
	o.tCells = {}
	o.bComboHeld = false
	o.strLangSetting = "auto"
	o.strLang = "en"
	o.L = ktStrings.en
	return o
end

function NexBags:Init()
	Apollo.RegisterAddon(self, false, "", {})
end

-- Sprache aus der Einstellung ableiten: "auto" folgt dem Client, sonst de|en|fr.
function NexBags:ApplyLanguageSetting()
	local str = ktStrings[self.strLangSetting] and self.strLangSetting or DetectLanguage()
	self.strLang = str
	self.L = ktStrings[str]
end

function NexBags:LangLabel(strSetting)
	if strSetting == "auto" then return self.L.langAuto .. " (" .. (ktLangNames[self.strLang] or self.strLang) .. ")" end
	return ktLangNames[strSetting] or strSetting
end

-- nur fuer den Smoke-Test
function NexBags:GetStrings() return ktStrings end

function NexBags:OnLoad()
	self:ApplyLanguageSetting()
	self.xmlDoc = XmlDoc.CreateFromFile("NexBags.xml")
	self.xmlDoc:RegisterCallback("OnDocLoaded", self)
end

function NexBags:OnDocLoaded()
	if not self.xmlDoc or not self.xmlDoc:IsLoaded() then return end
	local L = self.L

	self.wndMain = Apollo.LoadForm(self.xmlDoc, "BBWindow", nil, self)
	self.wndMain:SetSizingMinimum(knMinWidth, knMinHeight)
	self.wndBag = self.wndMain:FindChild("MainBagWindow")
	self.wndCells = self.wndMain:FindChild("Cells")
	self.wndOptions = self.wndMain:FindChild("Options")
	self.wndDelete = Apollo.LoadForm(self.xmlDoc, "BBDelete", nil, self)
	self.wndSplit = Apollo.LoadForm(self.xmlDoc, "BBSplit", nil, self)
	self.wndSalvage = Apollo.LoadForm(self.xmlDoc, "BBSalvage", nil, self)
	self.wndSalvageKey = Apollo.LoadForm(self.xmlDoc, "BBSalvageKey", nil, self)

	self:ApplyTexts()

	-- Timer: Neuaufbau nach Inventar-Aenderungen (gebuendelt) und schneller Takt fuer Scrollen/Tasten.
	self.timerRefresh = ApolloTimer.Create(knRefreshDelay, false, "OnRefreshTimer", self)
	self.timerRefresh:Stop()
	self.timerSalvage = ApolloTimer.Create(knSalvageRetry, false, "OnSalvageRetryTimer", self)
	self.timerSalvage:Stop()
	self.timerTick = ApolloTimer.Create(knTick, true, "OnTick", self)
	self.timerTick:Stop()

	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnInterfaceMenuListHasLoaded", self)
	Apollo.RegisterEventHandler("WindowManagementReady", "OnWindowManagementReady", self)
	Apollo.RegisterEventHandler("InterfaceMenu_ToggleInventory", "OnToggle", self)
	Apollo.RegisterEventHandler("ToggleInventory", "OnToggle", self)
	Apollo.RegisterEventHandler("ShowInventory", "OnShowAlways", self)
	Apollo.RegisterEventHandler("ShowBank", "OnShowAlways", self)
	Apollo.RegisterEventHandler("GuildBank_ShowPersonalInventory", "OnShowAlways", self)
	Apollo.RegisterEventHandler("InvokeVendorWindow", "OnVendorOpen", self)
	Apollo.RegisterEventHandler("CloseVendorWindow", "OnVendorClose", self)
	Apollo.RegisterEventHandler("UpdateInventory", "OnInventoryChanged", self)
	Apollo.RegisterEventHandler("PlayerEquippedItemChanged", "OnInventoryChanged", self)
	Apollo.RegisterEventHandler("PlayerCurrencyChanged", "OnCurrencyChanged", self)
	Apollo.RegisterEventHandler("CharacterCreated", "OnCurrencyChanged", self)
	Apollo.RegisterEventHandler("GenericEvent_SplitItemStack", "OnSplitItemStack", self)
	Apollo.RegisterEventHandler("RequestSalvageAll", "OnSalvageAll", self)
	Apollo.RegisterEventHandler("SalvageKeyRequiresConfirm", "OnSalvageKeyRequiresConfirm", self)
	Apollo.RegisterSlashCommand("nb", "OnSlash", self)
	Apollo.RegisterSlashCommand("nexbags", "OnSlash", self)

	self:ApplySettings()
	self:OnInterfaceMenuListHasLoaded()
end

-- Alle festen Beschriftungen und Tooltips setzen (beim Laden und nach einem Sprachwechsel).
function NexBags:ApplyTexts()
	local L = self.L
	self.wndMain:FindChild("Title"):SetText(L.title)
	local wndSearch = self.wndMain:FindChild("Search")
	Call(wndSearch, "SetPrompt", L.prompt)
	Call(wndSearch, "SetPromptColor", "ff5d6773")
	wndSearch:SetTooltip(L.promptTip)
	self.wndMain:FindChild("BagLabel"):SetText(L.bags)
	self.wndMain:FindChild("CashLabel"):SetText(L.money)
	self.wndMain:FindChild("BtnSellJunk"):SetText(L.sellJunk)
	self.wndMain:FindChild("BtnSellJunk"):SetTooltip(L.sellJunkTip)
	self.wndMain:FindChild("BtnSalvage"):SetText(L.salvage)
	self.wndMain:FindChild("BtnSalvage"):SetTooltip(L.salvageTip)
	self.wndMain:FindChild("BtnSort"):SetTooltip(L.sortTip)
	self.wndMain:FindChild("BtnOptions"):SetText(L.options)
	self.wndMain:FindChild("BtnOptions"):SetTooltip(L.optionsTip)
	self.wndMain:FindChild("BtnClose"):SetTooltip(L.close)
	self.wndMain:FindChild("FreeText"):SetTooltip(L.freeTip)
	for _, strName in ipairs({ "OptCombo", "OptBorder", "OptDim", "OptSize" }) do
		self.wndOptions:FindChild(strName):SetTooltip(L.optTip)
	end
	self.wndOptions:FindChild("OptLang"):SetTooltip(L.optLangTip)
	self.wndDelete:FindChild("DeleteBtn"):SetText(L.delete)
	self.wndDelete:FindChild("CancelBtn"):SetText(L.cancel)
	self.wndSplit:FindChild("SplitOk"):SetText(L.ok)
	self.wndSplit:FindChild("SplitCancel"):SetText(L.cancel)
	self.wndSalvage:FindChild("Hint"):SetText(L.salvageHint)
	self.wndSalvage:FindChild("Empty"):SetText(L.salvageNone)
	self.wndSalvageKey:FindChild("SalvageBtn"):SetText(L.salvage)
	self.wndSalvageKey:FindChild("CancelBtn"):SetText(L.cancel)
	self.wndSalvageKey:Show(false)   -- Text nennt den Gegenstand; nach einem Sprachwechsel neu fragen
	self:RefreshSalvage(true)
	self:PaintOptions()
end

function NexBags:OnInterfaceMenuListHasLoaded()
	-- Gleicher Eintrag und gleiches Ereignis wie die Carbine-Taschen, damit Menue und Taste B gehen.
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", self.L.menu,
		{ "InterfaceMenu_ToggleInventory", "Inventory", "Icon_Windows32_UI_CRB_InterfaceMenu_Inventory" })
end

function NexBags:OnWindowManagementReady()
	Event_FireGenericEvent("WindowManagementAdd", { wnd = self.wndMain, strName = self.L.title })
	Event_FireGenericEvent("WindowManagementAdd", { wnd = self.wndSalvage, strName = self.L.title .. ": " .. self.L.salvage })
end

-----------------------------------------------------------------------------------------------
-- Speichern je Charakter
-----------------------------------------------------------------------------------------------

function NexBags:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	self:StoreOffsets()
	local t = self.tSettings
	return { nVersion = knSaveVersion, strSort = t.strSort, strCombo = t.strCombo, nBorder = t.nBorder,
		bDim = t.bDim, nSquare = t.nSquare, strLang = self.strLangSetting,
		tOffsets = t.tOffsets and { t.tOffsets[1], t.tOffsets[2], t.tOffsets[3], t.tOffsets[4] } or nil }
end

function NexBags:OnRestore(eLevel, tData)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character or type(tData) ~= "table" then return end
	local t = self.tSettings
	if InList(ktSortModes, tData.strSort) then t.strSort = tData.strSort end
	if InList(ktCombos, tData.strCombo) then t.strCombo = tData.strCombo end
	if InList(ktBorders, tData.nBorder) then t.nBorder = tData.nBorder end
	if InList(ktSquares, tData.nSquare) then t.nSquare = tData.nSquare end
	if tData.bDim ~= nil then t.bDim = tData.bDim and true or false end
	-- Sprache: alte Speicherstaende haben sie nicht, dann bleibt es bei "auto"
	if type(tData.strLang) == "string" and (tData.strLang == "auto" or ktStrings[tData.strLang]) then
		self.strLangSetting = tData.strLang
		self:ApplyLanguageSetting()
	end
	if type(tData.tOffsets) == "table" and #tData.tOffsets == 4 then
		t.tOffsets = { tData.tOffsets[1], tData.tOffsets[2], tData.tOffsets[3], tData.tOffsets[4] }
	end
	if self.wndMain then self:ApplyTexts() self:ApplySettings() end
end

function NexBags:StoreOffsets()
	if not self.wndMain then return end
	local l, t, r, b = self.wndMain:GetAnchorOffsets()
	self.tSettings.tOffsets = { l, t, r, b }
end

function NexBags:OnWindowMove()
	self:StoreOffsets()
end

function NexBags:OnWindowSizeChanged(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:StoreOffsets()
	self:RefreshAll()
end

function NexBags:ApplySettings()
	local o = self.tSettings.tOffsets
	if o then self.wndMain:SetAnchorOffsets(o[1], o[2], o[3], o[4]) end
	self:ApplySort()
	self:PaintOptions()
	self:RefreshAll()
end

-----------------------------------------------------------------------------------------------
-- Zeigen / Verbergen
-----------------------------------------------------------------------------------------------

function NexBags:OnToggle()
	if self.wndMain:IsShown() then
		self.wndMain:Close()
	else
		self:Open()
	end
end

function NexBags:OnShowAlways()
	self:Open()
end

function NexBags:Open()
	self.wndMain:Invoke()
	self.timerTick:Start()
	self:RefreshAll()
end

function NexBags:OnCloseClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.wndMain:Close()
end

function NexBags:OnWindowClosed(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	-- Wie bei Carbine: beim Schliessen gelten alle neuen Gegenstaende als gesehen.
	Call(self.wndBag, "MarkAllItemsAsSeen")
	self.timerTick:Stop()
	self:SetComboHeld(false)
	self.wndOptions:Show(false)
	self.wndDelete:Show(false)
	self.wndSplit:Show(false)
	if self.wndSalvage:IsShown() then self.wndSalvage:Close() end
end

function NexBags:OnSlash(strCmd, strArg)
	local strSub, strSub2 = Lower(strArg):match("^%s*(%S*)%s*(%S*)")
	strSub = strSub or ""
	if strSub == "lang" or strSub == "sprache" or strSub == "langue" then
		if strSub2 == "" then
			self:Print(string.format(self.L.langInfo, self:LangLabel(self.strLangSetting)))
			self:Print(self.L.langUsage)
		elseif strSub2 == "auto" or ktStrings[strSub2] then
			self:SetLanguage(strSub2)
			self:Print(string.format(self.L.langSet, self:LangLabel(self.strLangSetting)))
		else
			self:Print(self.L.langUsage)
		end
	elseif strSub == "" then
		self:OnToggle()
	elseif strSub == "options" or strSub == "optionen" then
		self:Open()
		self.wndOptions:Show(true)
	elseif strSub == "salvage" or strSub == "verwerten" or strSub == "recycler" then
		self:OnSalvageAll()
	elseif strSub == "reset" then
		self.tSettings.tOffsets = nil
		self.wndMain:SetAnchorOffsets(-430, -660, -40, -120)
		self:Open()
	else
		self:Print(string.format(self.L.help, kstrVersion))
	end
end

-- Sprache setzen und sofort wirken lassen: alle Texte neu setzen, Liste neu aufbauen.
function NexBags:SetLanguage(strSetting)
	self.strLangSetting = strSetting
	self:ApplyLanguageSetting()
	if self.wndMain then
		self:ApplyTexts()
		self:ApplySort()
		self:RefreshAll()
	end
end

function NexBags:Print(str)
	if ChatSystemLib and ChatSystemLib.PostOnChannel then
		ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_System, str, "NexBags")
	else
		Print(str)
	end
end

-----------------------------------------------------------------------------------------------
-- Suche und Sortierung
-----------------------------------------------------------------------------------------------

function NexBags:HasSearch()
	return #self.tWords > 0
end

-- Alle Suchwoerter muessen in Name, Kategorie oder Typ vorkommen (wie NexVendorSearch).
function NexBags:Matches(item)
	if not self:HasSearch() then return true end
	local strHay = Lower(Call(item, "GetName")) .. " " .. Lower(Call(item, "GetItemCategoryName")) .. " " .. Lower(Call(item, "GetItemTypeName"))
	for _, w in ipairs(self.tWords) do
		if not string.find(strHay, w, 1, true) then return false end
	end
	return true
end

function NexBags:OnSearchChanged(wndHandler, wndControl, strText)
	strText = strText or wndControl:GetText()
	self.tWords = Words(strText)
	self.wndMain:FindChild("BtnClearSearch"):Show(strText ~= "")
	self:ApplySort()
	self:RefreshAll()
end

function NexBags:OnSearchEscape()
	self:SetSearch("")
end

function NexBags:OnClearSearch(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self:SetSearch("")
end

function NexBags:SetSearch(str)
	local wndSearch = self.wndMain:FindChild("Search")
	wndSearch:SetText(str)
	self:OnSearchChanged(wndSearch, wndSearch, str)
end

function NexBags:OnSortClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local nStep = (eMouseButton == GameLib.CodeEnumInputMouse.Right) and -1 or 1
	self.tSettings.strSort = Cycle(ktSortModes, self.tSettings.strSort, nStep)
	self:ApplySort()
	self:RefreshAll()
end

-- Vergleich fuer das Raster: Suchtreffer zuerst, dann die gewaehlte Sortierung, dann Inventar-ID.
function NexBags:Compare(itemLeft, itemRight)
	if itemLeft == itemRight then return 0 end
	if itemLeft and itemRight == nil then return -1 end
	if itemLeft == nil and itemRight then return 1 end
	if self:HasSearch() then
		local bL, bR = self:Matches(itemLeft), self:Matches(itemRight)
		if bL ~= bR then return bL and -1 or 1 end
	end
	local fnMode = ktComparers[self.tSettings.strSort]
	if fnMode then
		local n = fnMode(itemLeft, itemRight)
		if n ~= 0 then return n end
	end
	return Cmp(Call(itemLeft, "GetInventoryId") or 0, Call(itemRight, "GetInventoryId") or 0)
end

function NexBags:IsSorted()
	return self.tSettings.strSort ~= "slot" or self:HasSearch()
end

function NexBags:ApplySort()
	self.wndMain:FindChild("BtnSort"):SetText(self.L.sort[self.tSettings.strSort])
	-- "Taschen" ohne Suche = Originalreihenfolge; sonst sortiert der Client mit unserer Funktion.
	if self:IsSorted() then
		self.wndBag:SetItemSortComparer(function(l, r) return self:Compare(l, r) end)
	end
	self.wndBag:SetSort(self:IsSorted())
end

-----------------------------------------------------------------------------------------------
-- Daten: welcher Gegenstand steht auf welchem Feld des Rasters?
-----------------------------------------------------------------------------------------------

function NexBags:Collect()
	local tItems = {}
	local unitPlayer = GameLib.GetPlayerUnit()
	local tSlots = unitPlayer and Call(unitPlayer, "GetInventoryItems") or {}
	for _, tSlot in ipairs(tSlots) do
		if tSlot and tSlot.itemInBag then
			table.insert(tItems, { item = tSlot.itemInBag, nSlot = tSlot.nBagSlot or 0 })
		end
	end
	return tItems
end

-- Feld (1..n) -> Gegenstand. Unsortiert: Feld = Taschenplatz + 1. Sortiert: alle Gegenstaende in
-- der Reihenfolge unserer Vergleichsfunktion, leere Plaetze dahinter (so zeigt es der Client).
function NexBags:CellMap(tItems)
	local tMap = {}
	if self:IsSorted() then
		local tSorted = {}
		for _, t in ipairs(tItems) do table.insert(tSorted, t.item) end
		table.sort(tSorted, function(a, b) return self:Compare(a, b) < 0 end)
		for i, item in ipairs(tSorted) do tMap[i] = item end
	else
		for _, t in ipairs(tItems) do tMap[t.nSlot + 1] = t.item end
	end
	return tMap
end

-----------------------------------------------------------------------------------------------
-- Aufbau
-----------------------------------------------------------------------------------------------

function NexBags:OnInventoryChanged()
	if not self.wndMain or not (self.wndMain:IsShown() or self.wndSalvage:IsShown()) then return end
	self.timerRefresh:Stop()
	self.timerRefresh:Start()
end

function NexBags:OnRefreshTimer()
	self:RefreshAll()
	self:RefreshSalvage()
end

function NexBags:OnCurrencyChanged()
	if not self.wndMain then return end
	local monCash = GameLib.GetPlayerCurrency()
	if monCash then self.wndMain:FindChild("Cash"):SetAmount(monCash, true) end
end

function NexBags:RefreshAll()
	if not self.wndMain or not self.wndMain:IsShown() then return end
	local L = self.L
	local tItems = self:Collect()

	-- Taschenplaetze und freie Plaetze
	local nTotal = Call(self.wndBag, "GetTotalBagSlots") or 0
	local nEmpty = Call(self.wndBag, "GetTotalEmptyBagSlots") or 0
	local wndFree = self.wndMain:FindChild("FreeText")
	wndFree:SetText(string.format(L.free, nEmpty, nTotal))
	wndFree:SetTextColor(nEmpty <= 3 and "ffff8a7a" or "ff8a96a3")
	for i = 1, 4 do
		local wndSlot = self.wndMain:FindChild("BagBtn" .. i)
		local itemBag = Call(self.wndBag, "GetBagItem", i)
		local nSlots = itemBag and Call(itemBag, "GetBagSlots")
		wndSlot:SetText(nSlots and ("+" .. nSlots) or "")
		if itemBag and Tooltip and Tooltip.GetItemTooltipForm then
			Tooltip.GetItemTooltipForm(self, wndSlot, itemBag, { bPrimary = true, bSelling = false })
		end
	end
	self:OnCurrencyChanged()

	-- Muell
	local nJunk, nJunkValue, tJunkNames = 0, 0, {}
	for _, t in ipairs(tItems) do
		if IsJunk(t.item) then
			nJunk = nJunk + 1
			nJunkValue = nJunkValue + StackValue(t.item)
			local nCount = Call(t.item, "GetStackCount") or 1
			table.insert(tJunkNames, (Call(t.item, "GetName") or "?") .. (nCount > 1 and (" ×" .. nCount) or ""))
		end
	end
	local wndJunk = self.wndMain:FindChild("JunkText")
	wndJunk:SetText(nJunk > 0 and string.format(L.junkLine, nJunk, FormatMoney(nJunkValue, L.coins)) or L.junkNone)
	wndJunk:SetTooltip(table.concat(tJunkNames, "\n"))
	local bCanSell = self.bVendorOpen and nJunk > 0
	local wndSell = self.wndMain:FindChild("BtnSellJunk")
	wndSell:SetBGColor(bCanSell and "ffff6b5a" or "ff2a2020")
	wndSell:SetTextColor(bCanSell and "ff2a0905" or "ff7a5a55")

	-- Verwerten: Knopf nur hell, wenn es etwas zu verwerten gibt
	local bCanSalvage = false
	for _, t in ipairs(tItems) do if IsSalvageable(t.item) then bCanSalvage = true end end
	local wndSalvageBtn = self.wndMain:FindChild("BtnSalvage")
	wndSalvageBtn:SetBGColor(bCanSalvage and "ff1f4a3c" or "ff1d2422")
	wndSalvageBtn:SetTextColor(bCanSalvage and "ffbff5e3" or "ff5f7a70")

	-- Suchinfo
	local wndInfo = self.wndMain:FindChild("SearchInfo")
	if self:HasSearch() then
		local nHits = 0
		for _, t in ipairs(tItems) do if self:Matches(t.item) then nHits = nHits + 1 end end
		wndInfo:SetText(nHits > 0 and string.format(L.hits, nHits) or L.hitsNone)
	elseif self.bComboHeld then
		wndInfo:SetText(L.comboHint)
	else
		wndInfo:SetText("")
	end

	self:LayoutCells(nTotal, tItems)
	Event_FireGenericEvent("InterfaceMenuList_AlertAddOn", L.menu, { false, nil, nEmpty })
end

-- Rahmen-Ebene: Raster-Masse setzen und je Taschenplatz ein Feld legen und einfaerben.
function NexBags:LayoutCells(nTotal, tItems)
	local nSquare = self.tSettings.nSquare
	local wndPane = self.wndMain:FindChild("GridPane")
	local nWidth, nHeight = wndPane:GetWidth(), wndPane:GetHeight()
	local nCols = math.max(1, math.floor(nWidth / nSquare))
	Call(self.wndBag, "SetSquareSize", nSquare, nSquare)
	Call(self.wndBag, "SetBoxesPerRow", nCols)
	-- Der Client verteilt die Felder gleichmaessig ueber die ganze Breite des Rasters (Ingame-Messung
	-- 2026-12-16: 9 Felder je 40 px in 374 px Breite -> Abstand 41,6 px, waagrecht und senkrecht gleich).
	-- Deshalb Abstand = Breite / Felder pro Zeile, nicht die Feldgroesse.
	local nPitch = nWidth / nCols
	self.nCols, self.nPitch = nCols, nPitch
	self.nRowsHeight = math.floor(math.ceil(nTotal / nCols) * nPitch + 0.5)

	-- Felder anlegen (Pool, nie mehr als noetig)
	while #self.tCells < nTotal do
		table.insert(self.tCells, Apollo.LoadForm(self.xmlDoc, "BBCell", self.wndCells, self))
	end
	local tMap = self:CellMap(tItems)
	local nBorder = self.tSettings.nBorder
	local bDim = self.tSettings.bDim and self:HasSearch()
	for i, wndCell in ipairs(self.tCells) do
		if i > nTotal then
			wndCell:Show(false)
		else
			local nCol, nRow = (i - 1) % nCols, math.floor((i - 1) / nCols)
			local nX, nY = math.floor(nCol * nPitch + 0.5), math.floor(nRow * nPitch + 0.5)
			local nX2, nY2 = math.floor((nCol + 1) * nPitch + 0.5), math.floor((nRow + 1) * nPitch + 0.5)
			wndCell:SetAnchorOffsets(nX, nY, nX2, nY2)
			wndCell:Show(true)
			local item = tMap[i]
			self:PaintCell(wndCell, item, nBorder, bDim and (item == nil or not self:Matches(item)))
		end
	end
	self.wndCells:SetAnchorPoints(0, 0, 1, 0)
	self:SyncScroll(true)
end

function NexBags:PaintCell(wndCell, item, nBorder, bDimmed)
	local strColor = item and ktQualityColor[Call(item, "GetItemQuality") or 2]
	for _, strEdge in ipairs({ "EdgeT", "EdgeB", "EdgeL", "EdgeR" }) do
		local wndEdge = wndCell:FindChild(strEdge)
		wndEdge:Show(strColor ~= nil)
		if strColor then wndEdge:SetBGColor("ff" .. strColor) end
	end
	wndCell:FindChild("EdgeT"):SetAnchorOffsets(0, 0, 0, nBorder)
	wndCell:FindChild("EdgeB"):SetAnchorOffsets(0, -nBorder, 0, 0)
	wndCell:FindChild("EdgeL"):SetAnchorOffsets(0, 0, nBorder, 0)
	wndCell:FindChild("EdgeR"):SetAnchorOffsets(-nBorder, 0, 0, 0)
	wndCell:FindChild("Dim"):Show(bDimmed)
	local wndHit = wndCell:FindChild("Hit")
	wndHit:SetData(item)
	wndHit:SetStyle("IgnoreMouse", not (self.bComboHeld and item ~= nil))
end

-- Die Ebene ist ein Kind des Rasters und scrollt mit ihm; hier nur die Hoehe setzen und nach vorn holen.
function NexBags:SyncScroll(bForce)
	if not bForce then return end
	-- Ebene so hoch wie alle Zeilen, sonst schneidet sie beim Scrollen die unteren Felder ab.
	local wndOverlay = self.wndMain:FindChild("Overlay")
	wndOverlay:SetAnchorPoints(0, 0, 1, 0)
	wndOverlay:SetAnchorOffsets(0, 0, 0, self.nRowsHeight or 0)
	self.wndCells:SetAnchorOffsets(0, 0, 0, self.nRowsHeight or 0)
	Call(wndOverlay, "ToFront")
end

-- Schneller Takt, solange das Fenster offen ist: Scrollen und Loesch-Kombi.
function NexBags:OnTick()
	if not self.wndMain:IsShown() then
		self.timerTick:Stop()
		return
	end
	self:SetComboHeld(ComboHeld(self.tSettings.strCombo))
end

function NexBags:SetComboHeld(bHeld)
	if bHeld == self.bComboHeld then return end
	self.bComboHeld = bHeld
	-- Nur waehrend die Kombi gedrueckt ist, fangen die Felder Klicks ab. Sonst geht jeder Klick ans Raster.
	for _, wndCell in ipairs(self.tCells) do
		local wndHit = wndCell:FindChild("Hit")
		wndHit:SetStyle("IgnoreMouse", not (bHeld and wndHit:GetData() ~= nil))
		wndHit:SetBGColor(bHeld and wndHit:GetData() ~= nil and "18ff4040" or "00000000")
	end
	local wndInfo = self.wndMain:FindChild("SearchInfo")
	if not self:HasSearch() then wndInfo:SetText(bHeld and self.L.comboHint or "") end
end

function NexBags:OnCellClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	if eMouseButton ~= GameLib.CodeEnumInputMouse.Right or not ComboHeld(self.tSettings.strCombo) then return end
	local item = wndControl:GetData()
	if item then self:AskDelete(item, Call(item, "GetInventoryId"), true) end
end

-----------------------------------------------------------------------------------------------
-- Optionen
-----------------------------------------------------------------------------------------------

function NexBags:OnOptionsClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.wndOptions:Show(not self.wndOptions:IsShown())
	self:PaintOptions()
end

function NexBags:PaintOptions()
	local L, t = self.L, self.tSettings
	self.wndOptions:FindChild("OptCombo"):SetText("  " .. (t.strCombo == "off" and L.optComboOff or string.format(L.optCombo, L.combo[t.strCombo])))
	self.wndOptions:FindChild("OptBorder"):SetText("  " .. string.format(L.optBorder, t.nBorder))
	self.wndOptions:FindChild("OptDim"):SetText("  " .. string.format(L.optDim, t.bDim and L.on or L.off))
	self.wndOptions:FindChild("OptSize"):SetText("  " .. string.format(L.optSize, t.nSquare))
	self.wndOptions:FindChild("OptLang"):SetText("  " .. string.format(L.optLang, self:LangLabel(self.strLangSetting)))
end

function NexBags:OnOptionClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl then return end
	local t = self.tSettings
	local nStep = (eMouseButton == GameLib.CodeEnumInputMouse.Right) and -1 or 1
	local strName = wndControl:GetName()
	if strName == "OptCombo" then
		t.strCombo = Cycle(ktCombos, t.strCombo, nStep)
	elseif strName == "OptBorder" then
		t.nBorder = Cycle(ktBorders, t.nBorder, nStep)
	elseif strName == "OptDim" then
		t.bDim = not t.bDim
	elseif strName == "OptSize" then
		t.nSquare = Cycle(ktSquares, t.nSquare, nStep)
	elseif strName == "OptLang" then
		self:SetLanguage(Cycle(kaLangCycle, self.strLangSetting, nStep))
	end
	self:PaintOptions()
	self:RefreshAll()
end

-----------------------------------------------------------------------------------------------
-- Verkaufen
-----------------------------------------------------------------------------------------------

function NexBags:OnSellJunkClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	if not self.bVendorOpen then
		self:Print(self.L.needVendor)
		return
	end
	-- Server verkauft alle Gegenstaende der Kategorie Muell und prueft Haendler und Reichweite selbst.
	if SellJunkToVendor then SellJunkToVendor() end
end

function NexBags:OnVendorOpen()
	self.bVendorOpen = true
	self:Open()
end

function NexBags:OnVendorClose()
	self.bVendorOpen = false
	self:RefreshAll()
end

-----------------------------------------------------------------------------------------------
-- Verwerten (Ersatz fuer Carbines ImprovedSalvage)
--   * Jede Zeile ist ein ActionConfirmButton (SalvageItem, Inventar-ID): ein echter Klick verwertet.
--   * Braucht der Gegenstand einen Schluessel, liegt ein Klickfang ueber der Zeile; er oeffnet die
--     Rueckfrage mit der Schluesselzahl und legt deren Knopf unter die Maus (wie beim Zerstoeren).
-----------------------------------------------------------------------------------------------

function NexBags:OnSalvageClick(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	if self.wndSalvage:IsShown() then
		self.wndSalvage:Close()
	else
		self:OnSalvageAll()
	end
end

-- Auch Ereignis RequestSalvageAll: so oeffnen andere Addons das Carbine-Fenster.
function NexBags:OnSalvageAll()
	self.wndSalvage:Invoke()
	self:RefreshSalvage(true)
end

function NexBags:OnSalvageClose(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.wndSalvage:Close()
end

function NexBags:OnSalvageClosed(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.timerSalvage:Stop()
	self.wndSalvageKey:Show(false)
end

-- Verwertbare Gegenstaende, schlechteste Qualitaet zuerst (wie bei Carbine), dann Name, dann Inventar-ID.
function NexBags:SalvageItems()
	local tList = {}
	for _, t in ipairs(self:Collect()) do
		if IsSalvageable(t.item) then table.insert(tList, t.item) end
	end
	table.sort(tList, function(l, r)
		local n = Cmp(Call(l, "GetItemQuality") or 0, Call(r, "GetItemQuality") or 0)
		if n == 0 then n = ByName(l, r) end
		if n == 0 then n = Cmp(Call(l, "GetInventoryId") or 0, Call(r, "GetInventoryId") or 0) end
		return n < 0
	end)
	return tList
end

-- Liste nur neu bauen, wenn sich etwas geaendert hat, und dann mit frischen Zeilen. Zeilen umzuwidmen
-- waere gefaehrlich: wechselt der Gegenstand zwischen Druecken und Loslassen, traefe es den falschen.
function NexBags:RefreshSalvage(bForce)
	if not self.wndSalvage or not self.wndSalvage:IsShown() then return end
	local tList, tKey = self:SalvageItems(), {}
	for _, item in ipairs(tList) do
		table.insert(tKey, tostring(Call(item, "GetInventoryId")) .. "x" .. tostring(Call(item, "GetStackCount")))
	end
	local strKey = table.concat(tKey, ";")
	if not bForce and strKey == self.strSalvageKey then return end
	self.strSalvageKey = strKey
	self.timerSalvage:Stop()

	local L = self.L
	self.wndSalvage:FindChild("Title"):SetText(string.format(L.salvageCount, #tList))
	self.wndSalvage:FindChild("Empty"):Show(#tList == 0)
	self.wndSalvage:FindChild("Hint"):Show(#tList > 0)
	local wndList = self.wndSalvage:FindChild("List")
	local nScroll = wndList:GetVScrollPos()
	wndList:DestroyChildren()
	for _, item in ipairs(tList) do
		local wndRow = Apollo.LoadForm(self.xmlDoc, "BBSalvageRow", wndList, self)
		local wndBtn, wndKeyHit = wndRow:FindChild("RowBtn"), wndRow:FindChild("KeyHit")
		local nCount = Call(item, "GetStackCount") or 1
		local bKey = Call(item, "DoesSalvageRequireKey") == true
		wndBtn:SetData(item)
		wndKeyHit:SetData(item)
		wndKeyHit:Show(bKey)
		if not bKey then
			wndBtn:SetActionData(GameLib.CodeEnumConfirmButtonType.SalvageItem, item:GetInventoryId())
		end
		wndRow:FindChild("Icon"):SetSprite(Call(item, "GetIcon") or "")
		wndRow:FindChild("Name"):SetText(Call(item, "GetName") or "?")
		wndRow:FindChild("Name"):SetTextColor("ff" .. (ktQualityColor[Call(item, "GetItemQuality") or 2] or ktQualityColor[2]))
		wndRow:FindChild("Count"):SetText(bKey and L.salvageKeyMark or (nCount > 1 and ("×" .. nCount) or ""))
	end
	wndList:ArrangeChildrenVert(0)
	wndList:SetVScrollPos(nScroll)
end

-- Der Client hat das Verwerten angefordert. Die Zeile bleibt gesperrt stehen, bis der Server die Taschen
-- aendert (UpdateInventory): so trifft ein Doppelklick nicht den nachrueckenden Gegenstand.
function NexBags:OnSalvageRequested(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	wndControl:Enable(false)
	wndControl:SetBGColor("ff101317")
	self.timerSalvage:Stop()
	self.timerSalvage:Start()
end

-- Keine Aenderung vom Server (z. B. Taschen voll): Zeilen wieder freigeben.
function NexBags:OnSalvageRetryTimer()
	self:RefreshSalvage(true)
end

function NexBags:OnSalvageTooltip(wndHandler, wndControl)
	self:OnGenerateTooltip(wndHandler, wndControl, nil, wndControl:GetData())
end

function NexBags:OnSalvageKeyClick(wndHandler, wndControl, eMouseButton)
	if wndHandler ~= wndControl or eMouseButton ~= GameLib.CodeEnumInputMouse.Left then return end
	self:AskSalvageKey(wndControl:GetData(), true)
end

-- Ereignis des Clients: ein Gegenstand soll verwertet werden, der einen Schluessel verbraucht.
function NexBags:OnSalvageKeyRequiresConfirm(item)
	self:AskSalvageKey(item, false)
end

function NexBags:AskSalvageKey(item, bAtMouse)
	local nInvId = Call(item, "GetInventoryId")
	if not nInvId then return end
	local L, wnd = self.L, self.wndSalvageKey
	local nKeys = GameLib.SalvageKeyCount and GameLib.SalvageKeyCount() or nil
	local bHasKey = nKeys ~= 0   -- nil = Client nennt keine Zahl: nicht sperren, der Server prueft
	local strName = Call(item, "GetName") or "?"
	wnd:FindChild("Text"):SetText(bHasKey and string.format(L.salvageKeyText, strName, tostring(nKeys or "?"))
		or string.format(L.salvageNoKey, strName))
	local wndBtn = wnd:FindChild("SalvageBtn")
	wndBtn:Show(bHasKey)
	if bHasKey then wndBtn:SetActionData(GameLib.CodeEnumConfirmButtonType.SalvageItem, nInvId) end
	self:PlaceAtMouse(wnd, wndBtn, bAtMouse)
	wnd:Invoke()
end

function NexBags:OnSalvageKeyConfirm()
	self.wndSalvageKey:Close()
end

function NexBags:OnSalvageKeyCancel(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.wndSalvageKey:Close()
end

-----------------------------------------------------------------------------------------------
-- Raster: Tooltip, Zerstoeren (Kombi oder Ziehen in die Welt), Stapel teilen
-----------------------------------------------------------------------------------------------

function NexBags:OnGenerateTooltip(wndHandler, wndControl, eType, item)
	if wndControl ~= wndHandler then return end
	wndControl:SetTooltipDoc(nil)
	if item ~= nil and Tooltip and Tooltip.GetItemTooltipForm then
		local itemEquipped = Call(item, "GetEquippedItemForItemType")
		Tooltip.GetItemTooltipForm(self, wndControl, item, { bPrimary = true, bSelling = self.bVendorOpen, itemCompare = itemEquipped })
	end
end

-- Gegenstand aus dem Raster in die Welt gezogen: wie bei Carbine nachfragen.
function NexBags:OnBagDragDropCancel(wndHandler, wndControl, strType, nIndex, eReason)
	if strType ~= "DDBagItem" then return false end
	local tReason = Apollo.DragDropCancelReason or {}
	if eReason == tReason.ClickedOnWorld or eReason == tReason.DroppedOnNothing then
		local item = Item.GetItemFromInventoryLoc(nIndex)
		if item then self:AskDelete(item, nIndex, false) end
	end
	return false
end

-- nActionData: Wert fuer ActionConfirmButton (Ziehen: Drag-Daten wie bei Carbine; Kombi: Inventar-ID,
-- wie Carbines ImprovedSalvage sie fuer SalvageItem nutzt). bAtMouse: Knopf "Zerstoeren" unter die Maus.
function NexBags:AskDelete(item, nActionData, bAtMouse)
	if not item or not nActionData or Call(item, "CanDelete") == false then return end
	self.wndDelete:FindChild("Text"):SetText(string.format(self.L.deleteText, Call(item, "GetName") or "?"))
	self.wndDelete:SetData(nActionData)
	self.wndDelete:FindChild("DeleteBtn"):SetActionData(GameLib.CodeEnumConfirmButtonType.DeleteItem, nActionData)
	self:PlaceAtMouse(self.wndDelete, self.wndDelete:FindChild("DeleteBtn"), bAtMouse)
	self.wndDelete:Invoke()
end

-- Rueckfrage zur Maus holen. bAtMouse: Mitte des Knopfs = Mausposition (der Knopf haengt unten links
-- im Fenster), sonst liegt das Fenster ueber der Maus.
function NexBags:PlaceAtMouse(wnd, wndBtn, bAtMouse)
	local tMouse = Apollo.GetMouse and Apollo.GetMouse()
	if not tMouse then return end
	local nW, nH = wnd:GetWidth(), wnd:GetHeight()
	if bAtMouse then
		local l, t, r, b = wndBtn:GetAnchorOffsets()
		local nBtnX, nBtnY = math.floor((l + r) / 2), nH + math.floor((t + b) / 2)
		wnd:Move(tMouse.x - nBtnX, tMouse.y - nBtnY, nW, nH)
	else
		wnd:Move(tMouse.x - math.floor(nW / 2), tMouse.y - nH - 20, nW, nH)
	end
end

function NexBags:OnDeleteConfirm()
	self.wndDelete:SetData(nil)
	self.wndDelete:Close()
end

function NexBags:OnDeleteCancel(wndHandler, wndControl)
	self.wndDelete:SetData(nil)
	self.wndDelete:Close()
end

function NexBags:OnSplitItemStack(item)
	if not item then return end
	local nCount = Call(item, "GetStackCount") or 0
	if nCount < 2 then
		self.wndSplit:Show(false)
		return
	end
	local wndValue = self.wndSplit:FindChild("SplitValue")
	wndValue:SetMinMax(1, nCount - 1)
	wndValue:SetValue(math.floor(nCount / 2))
	self.wndSplit:SetData(item)
	local tMouse = Apollo.GetMouse and Apollo.GetMouse()
	if tMouse then
		self.wndSplit:Move(tMouse.x - 90, tMouse.y - 80, self.wndSplit:GetWidth(), self.wndSplit:GetHeight())
	end
	self.wndSplit:Invoke()
end

function NexBags:OnSplitConfirm(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	local item = self.wndSplit:GetData()
	self.wndSplit:Close()
	if item then
		self.wndBag:StartSplitStack(item, self.wndSplit:FindChild("SplitValue"):GetValue())
	end
end

function NexBags:OnSplitCancel(wndHandler, wndControl)
	if wndHandler ~= wndControl then return end
	self.wndSplit:Close()
end

-- Fuer den Smoke-Test (tools/smoke_test.py)
NexBags._test = { FormatMoney = FormatMoney, StackValue = StackValue, Words = Words, ComboHeld = ComboHeld }

local NexBagsInst = NexBags:new()
NexBagsInst:Init()
