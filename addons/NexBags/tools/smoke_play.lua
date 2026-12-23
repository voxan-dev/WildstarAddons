-- Scenarios for tools/smoke_test.py
local L, tPanels = nil, {}

-- Start wie im Client: OnLoad -> XML geladen -> OnDocLoaded
ADDON:OnLoad()
PENDING_DOC.obj[PENDING_DOC.fn](PENDING_DOC.obj)
local B = ADDON
L = B.L
CHECK(L.title == "Taschen", "German strings picked")
for _, ev in ipairs({ "ToggleInventory", "InterfaceMenu_ToggleInventory", "InvokeVendorWindow", "CloseVendorWindow", "UpdateInventory", "GenericEvent_SplitItemStack", "RequestSalvageAll", "SalvageKeyRequiresConfirm" }) do
  CHECK(EVENTS[ev] ~= nil, "event registered: " .. ev)
end
CHECK(SLASH.nb ~= nil, "slash /nb")
local bMenu = false
for _, f in ipairs(FIRED) do if f[1] == "InterfaceMenuList_NewAddOn" and f[3][1] == "InterfaceMenu_ToggleInventory" then bMenu = true end end
CHECK(bMenu, "interface menu entry uses InterfaceMenu_ToggleInventory")

-- Hilfsfunktionen
local T = getmetatable(B).__index._test or B._test
CHECK(T.FormatMoney(0, L.coins) == "0 K", "money 0: " .. T.FormatMoney(0, L.coins))
CHECK(T.FormatMoney(123456, L.coins) == "12 G 34 S 56 K", "money 123456: " .. T.FormatMoney(123456, L.coins))
CHECK(T.FormatMoney(1020050, L.coins) == "1 P 02 G 00 S", "money 1020050: " .. T.FormatMoney(1020050, L.coins))
CHECK(#T.Words("  Rostige   Schraube ") == 2, "words split")

-- Oeffnen mit B
FIRE("ToggleInventory")
local W = B.wndMain
CHECK(W:IsShown(), "window opens on ToggleInventory")
CHECK(W:FindChild("FreeText").text == "Frei 82 / 96", "free slots text: " .. W:FindChild("FreeText").text)
CHECK(W:FindChild("JunkText").text == "Müll: 5 · 2 S 14 K", "junk line: " .. W:FindChild("JunkText").text)
CHECK(W:FindChild("Cash").amount == 12481203, "money shown")
CHECK(W:FindChild("BagBtn1").text == "+16", "bag slot count")
CHECK(B.wndBag.boxes and B.wndBag.boxes >= 7, "boxes per row set: " .. tostring(B.wndBag.boxes))
CHECK(B.wndBag.sort == false, "no sort by default")
CHECK(W:FindChild("Search").prompt == L.prompt, "search prompt set")

-- Rahmen-Ebene: ein Feld je Platz, Rahmen in Qualitaetsfarbe auf dem richtigen Feld
CHECK(#B.tCells == 96, "96 cells: " .. #B.tCells)
local cell5 = B.tCells[5]   -- Taschenplatz 4 = Augmented Chestplate (blau)
CHECK(cell5:FindChild("EdgeT").shown and cell5:FindChild("EdgeT").bg == "ff2f8bff", "blue frame on slot 5: " .. tostring(cell5:FindChild("EdgeT").bg))
CHECK(cell5:FindChild("EdgeT").ao[4] == 3, "frame 3 px by default")
CHECK(not B.tCells[20]:FindChild("EdgeT").shown, "empty slot has no frame")
local ov = W:FindChild("Overlay")
CHECK(ov.parent == B.wndBag, "overlay is a child of the bag window (drawn above the icons)")
local cols = B.wndBag.boxes
local c = B.tCells[cols + 1]
local nW = W:FindChild("GridPane"):GetWidth()
CHECK(c.ao[1] == 0 and c.ao[2] == math.floor(nW / cols + 0.5), "second row starts one pitch down: " .. c.ao[2])
local last = B.tCells[cols]
CHECK(last.ao[3] == nW, "cells spread over the full grid width like the client: " .. last.ao[3] .. " / " .. nW)
table.insert(tPanels, SNAPSHOT(W, 20))

-- Suche wie NexVendorSearch: mehrere Woerter, alle muessen passen
B:SetSearch("rusty bolt")
CHECK(B.wndBag.sort == true and B.wndBag.comparer ~= nil, "search turns on sort with comparer")
CHECK(W:FindChild("SearchInfo").text == "2 Treffer", "hits: " .. W:FindChild("SearchInfo").text)
CHECK(B.tCells[1]:FindChild("Dim").shown == false and B.tCells[2]:FindChild("Dim").shown == false, "hits first, not dimmed")
CHECK(B.tCells[3]:FindChild("Dim").shown == true, "non-hit dimmed")
CHECK(B.tCells[50]:FindChild("Dim").shown == true, "empty slot dimmed while searching")
B:SetSearch("bolt cloth")
CHECK(W:FindChild("SearchInfo").text == "Keine Treffer", "all words must match")
B:SetSearch("junk")
CHECK(W:FindChild("SearchInfo").text == "5 Treffer", "category matches: " .. W:FindChild("SearchInfo").text)
table.insert(tPanels, SNAPSHOT(W, 430))
B:OnSearchEscape()
CHECK(#B.tWords == 0 and B.wndBag.sort == false, "Esc clears search")

-- Sortierung: Qualitaet -> lila zuerst, Rahmen-Ebene folgt
for _ = 1, 2 do B:OnSortClick(W:FindChild("BtnSort"), W:FindChild("BtnSort"), 0) end
CHECK(B.tSettings.strSort == "quality", "sort cycles to quality")
CHECK(B.tCells[1]:FindChild("EdgeT").bg == "ffb65cff", "purple first when sorting by quality")
for _ = 1, 3 do B:OnSortClick(W:FindChild("BtnSort"), W:FindChild("BtnSort"), 0) end
CHECK(B.tSettings.strSort == "slot" and B.wndBag.sort == false, "sort cycles back to bag order")

-- Verkaufen: ohne Haendler nur Hinweis
local wndSell = W:FindChild("BtnSellJunk")
B:OnSellJunkClick(wndSell, wndSell)
CHECK(SOLDJUNK == 0 and PRINTED[#PRINTED] == L.needVendor, "no sale without vendor")
FIRE("InvokeVendorWindow")
B:OnSellJunkClick(wndSell, wndSell)
CHECK(SOLDJUNK == 1, "SellJunkToVendor called at vendor")
CHECK(wndSell.bg == "ffff6b5a", "sell button active at vendor")
FIRE("CloseVendorWindow")
CHECK(wndSell.bg == "ff2a2020", "sell button dim after vendor closes")

-- Loesch-Kombi: ohne Tasten fangen die Felder nichts ab
local hit5 = cell5:FindChild("Hit")
CHECK(hit5.styles.IgnoreMouse == true, "cells ignore mouse without combo")
KEYS.ctrl, KEYS.alt = true, true
TICK()
CHECK(hit5.styles.IgnoreMouse == false, "cells catch clicks while Ctrl+Alt held")
CHECK(B.tCells[20]:FindChild("Hit").styles.IgnoreMouse == true, "empty cells never catch clicks")
CHECK(W:FindChild("SearchInfo").text == L.comboHint, "combo hint shown")
B:OnCellClick(hit5, hit5, GameLib.CodeEnumInputMouse.Left)
CHECK(not B.wndDelete:IsShown(), "left click does nothing")
B:OnCellClick(hit5, hit5, GameLib.CodeEnumInputMouse.Right)
local item5 = INVENTORY[5].itemInBag
CHECK(B.wndDelete:IsShown(), "combo + right-click opens destroy button")
local btn = B.wndDelete:FindChild("DeleteBtn")
CHECK(btn.action[1] == 7 and btn.action[2] == item5.id, "destroy button armed with DeleteItem + inventory id")
local dl, dt = B.wndDelete:Rect()
local bl, bt, br, bb = btn:Rect()
CHECK(math.abs((bl + br) / 2 - 600) <= 1 and math.abs((bt + bb) / 2 - 400) <= 1, string.format("destroy button under the mouse (%d,%d)", (bl + br) / 2, (bt + bb) / 2))
B:OnDeleteCancel()
KEYS.ctrl, KEYS.alt = false, false
TICK()
CHECK(hit5.styles.IgnoreMouse == true, "cells release mouse after keys up")
-- andere Kombi
B.tSettings.strCombo = "ctrl+shift"
KEYS.ctrl, KEYS.alt = true, true
TICK()
CHECK(hit5.styles.IgnoreMouse == true, "Ctrl+Alt does nothing when combo is Ctrl+Shift")
KEYS.alt, KEYS.shift = false, true
TICK()
CHECK(hit5.styles.IgnoreMouse == false, "Ctrl+Shift works when chosen")
KEYS.ctrl, KEYS.shift = false, false
TICK()
B.tSettings.strCombo = "ctrl+alt"

-- Ziehen in die Welt: Nachfrage wie bei Carbine
B:OnBagDragDropCancel(nil, nil, "DDBagItem", 4, Apollo.DragDropCancelReason.ClickedOnWorld)
CHECK(B.wndDelete:IsShown() and btn.action[2] == 4, "drag to world asks to destroy")
B:OnDeleteConfirm()
CHECK(not B.wndDelete:IsShown(), "dialog closes after destroy")

-- Optionen
local opt = B.wndOptions
B:OnOptionsClick(W:FindChild("BtnOptions"), W:FindChild("BtnOptions"))
CHECK(opt:IsShown(), "options open")
CHECK(opt:FindChild("OptCombo").text:find("Strg%+Alt") ~= nil, "combo option text: " .. opt:FindChild("OptCombo").text)
B:OnOptionClick(opt:FindChild("OptBorder"), opt:FindChild("OptBorder"), 0)
CHECK(B.tSettings.nBorder == 1 and cell5:FindChild("EdgeL").ao[3] == 1, "frame width cycles to 1")
B:OnOptionClick(opt:FindChild("OptBorder"), opt:FindChild("OptBorder"), 1)
CHECK(B.tSettings.nBorder == 3 and cell5:FindChild("EdgeL").ao[3] == 3, "frame width back to 3")
B:OnOptionClick(opt:FindChild("OptSize"), opt:FindChild("OptSize"), 0)
CHECK(B.tSettings.nSquare == 44 and B.wndBag.square == 44, "slot size 44")
B:OnOptionClick(opt:FindChild("OptCombo"), opt:FindChild("OptCombo"), 1)
CHECK(B.tSettings.strCombo == "off", "combo cycles back to off")
B:OnOptionClick(opt:FindChild("OptCombo"), opt:FindChild("OptCombo"), 0)
B:OnOptionsClick(W:FindChild("BtnOptions"), W:FindChild("BtnOptions"))

-- Scrollen: die Ebene haengt im Raster, Hoehe = alle Zeilen
CHECK(B.wndCells.ao[2] == 0 and B.wndCells.ao[4] == B.nRowsHeight, "overlay spans all rows")

-- Stapel teilen
FIRE("GenericEvent_SplitItemStack", INVENTORY[9].itemInBag)
local sv = B.wndSplit:FindChild("SplitValue")
CHECK(B.wndSplit:IsShown() and sv.min == 1 and sv.max == 39 and sv.value == 20, "split dialog")
B:OnSplitConfirm(B.wndSplit:FindChild("SplitOk"), B.wndSplit:FindChild("SplitOk"))
CHECK(SPLIT and SPLIT[1] == INVENTORY[9].itemInBag and SPLIT[2] == 20, "StartSplitStack called")

-- Inventar aendert sich: Neuaufbau ueber Timer
table.insert(INVENTORY, { itemInBag = ITEM("Shiny Gem", { q = 6, fam = 4, catName = "Gem", price = 900 }), nBagSlot = 20 })
FIRE("UpdateInventory")
TICK()
CHECK(B.tCells[21]:FindChild("EdgeT").bg == "ffff9a1f", "new orange item framed after update")

-- Verwerten: Liste, Klick, Sperre gegen Doppelklick, Schluessel, Ereignisse, Sprachen
do
  local SALVAGE = GameLib.CodeEnumConfirmButtonType.SalvageItem
  local wndBtn, S = W:FindChild("BtnSalvage"), B.wndSalvage
  local list = S:FindChild("List")
  CHECK(wndBtn.text == "Verwerten" and wndBtn.tooltip == L.salvageTip, "salvage button labelled")
  local l1, t1, r1, b1 = wndBtn:Rect()
  local l2, t2 = W:FindChild("BtnSellJunk"):Rect()
  local _, _, r0 = W:FindChild("JunkText"):Rect()
  CHECK(r0 <= l1 and r1 <= l2 and t1 == t2, "salvage button fits between junk text and sell button")
  CHECK(wndBtn.bg == "ff1d2422", "salvage button dim without salvageable items")
  B:OnSalvageClick(wndBtn, wndBtn)
  CHECK(S:IsShown() and #list.children == 0 and S:FindChild("Empty").shown, "empty list says so")

  local nBase = #INVENTORY
  local function add(name, t) table.insert(INVENTORY, { itemInBag = ITEM(name, t), nBagSlot = 30 + #INVENTORY }); return INVENTORY[#INVENTORY].itemInBag end
  local itBlue = add("Worn Greaves", { q = 4, salvage = true })
  local itStack = add("Cloth Scraps", { q = 2, salvage = true, count = 3 })
  add("Loot Bag", { q = 3, salvage = true, autosalvage = true })
  local itKey = add("Sealed Cache", { q = 5, salvage = true, key = true })
  FIRE("UpdateInventory")
  TICK()
  CHECK(wndBtn.bg == "ff1f4a3c", "salvage button bright with salvageable items")
  CHECK(#list.children == 3 and S:FindChild("Title").text == "Verwerten (3)", "three rows, loot bag left out: " .. #list.children)
  CHECK(not S:FindChild("Empty").shown, "empty text hidden")
  local r = list.children
  CHECK(r[1]:FindChild("Name").text == "Cloth Scraps" and r[2]:FindChild("Name").text == "Worn Greaves" and r[3]:FindChild("Name").text == "Sealed Cache", "worst quality first")
  CHECK(r[2]:FindChild("Name").textcolor == "ff2f8bff" and r[1]:FindChild("Count").text == "×3" and r[2]:FindChild("Count").text == "", "quality color and count")
  CHECK(r[2]:FindChild("Icon").sprite == itBlue.icon, "row icon")
  CHECK(r[2].ao[2] == 34, "rows stacked")

  -- Klick: SalvageItem mit Inventar-ID; Zeile gesperrt, bis der Server antwortet
  local btnBlue = r[2]:FindChild("RowBtn")
  CHECK(btnBlue:CLICK(), "row click goes through")
  CHECK(#REQUESTED == 1 and REQUESTED[1][1] == SALVAGE and REQUESTED[1][2] == itBlue.id, "row click requests SalvageItem with the inventory id")
  CHECK(not btnBlue:CLICK() and #REQUESTED == 1, "double click does nothing")
  for i, s in ipairs(INVENTORY) do if s.itemInBag == itBlue then table.remove(INVENTORY, i) break end end
  B.timerSalvage:Stop()
  FIRE("UpdateInventory")
  TICK()
  CHECK(#list.children == 2 and list.children[2]:FindChild("Name").text == "Sealed Cache", "salvaged item leaves the list")
  local keep = list.children[1]
  FIRE("UpdateInventory")
  TICK()
  CHECK(list.children[1] == keep, "unchanged list is not rebuilt")
  keep:FindChild("RowBtn"):CLICK()
  CHECK(REQUESTED[2][2] == itStack.id, "stack row salvages the stack item")
  TICK()
  CHECK(list.children[1]:FindChild("RowBtn").enabled ~= false, "row usable again when the server does nothing")

  -- Schluessel: Zeile selbst nicht scharf, Rueckfrage mit Knopf unter der Maus
  local rowKey, K = list.children[2], B.wndSalvageKey
  local hit = rowKey:FindChild("KeyHit")
  CHECK(hit.shown and rowKey:FindChild("RowBtn").action == nil and rowKey:FindChild("Count").text == "Schlüssel", "key row is not armed")
  CHECK(not list.children[1]:FindChild("KeyHit").shown, "normal row has no key catcher")
  B:OnSalvageKeyClick(hit, hit, GameLib.CodeEnumInputMouse.Right)
  CHECK(not K:IsShown(), "right click on key row does nothing")
  B:OnSalvageKeyClick(hit, hit, GameLib.CodeEnumInputMouse.Left)
  local kb = K:FindChild("SalvageBtn")
  CHECK(K:IsShown() and K:FindChild("Text").text:find("Schlüssel: 2") ~= nil, "key question shows the key count")
  local x1, y1, x2, y2 = kb:Rect()
  CHECK(math.abs((x1 + x2) / 2 - 600) <= 1 and math.abs((y1 + y2) / 2 - 400) <= 1, "key button under the mouse")
  CHECK(kb:CLICK() and REQUESTED[3][1] == SALVAGE and REQUESTED[3][2] == itKey.id and not K:IsShown(), "key button requests SalvageItem")
  SALVAGEKEYS = 0
  FIRE("SalvageKeyRequiresConfirm", itKey)
  CHECK(K:IsShown() and not kb.shown and not kb:CLICK(), "no key: no salvage button")
  B:OnSalvageKeyCancel(K, K)
  SALVAGEKEYS = 1
  FIRE("SalvageKeyRequiresConfirm", itKey)
  CHECK(K:IsShown() and kb.shown and kb.action[2] == itKey.id, "client event opens the key question")

  -- Sprachwechsel bei offenem Fenster
  for strLang, tWant in pairs({ en = { "Salvage", "Key" }, fr = { "Recycler", "Clé" }, de = { "Verwerten", "Schlüssel" } }) do
    B:SetLanguage(strLang)
    CHECK(wndBtn.text == tWant[1] and S:FindChild("Title").text == tWant[1] .. " (2)", strLang .. ": button and title")
    CHECK(S:FindChild("Hint").text == B.L.salvageHint and S:FindChild("Empty").text == B.L.salvageNone, strLang .. ": hint and empty text")
    CHECK(kb.text == tWant[1] and list.children[2]:FindChild("Count").text == tWant[2], strLang .. ": key texts")
  end
  B:SetLanguage("auto")

  -- Oeffnen: Knopf schaltet um, Ereignis und Befehle oeffnen, auch ohne Taschenfenster
  B:OnSalvageClick(wndBtn, wndBtn)
  CHECK(not S:IsShown(), "button closes again")
  FIRE("RequestSalvageAll")
  CHECK(S:IsShown() and #list.children == 2, "RequestSalvageAll opens the window")
  W:Close()
  CHECK(not S:IsShown(), "closes with the bags")
  for _, strCmd in ipairs({ "salvage", "verwerten", "recycler" }) do
    SLASH.nb[2][SLASH.nb[1]](SLASH.nb[2], "nb", strCmd)
    CHECK(S:IsShown() and not W:IsShown(), "/nb " .. strCmd)
    if strCmd ~= "recycler" then S:Close() end
  end
  while #INVENTORY > nBase do table.remove(INVENTORY) end
  FIRE("UpdateInventory")
  TICK()
  CHECK(#list.children == 0 and S:FindChild("Empty").shown, "list follows bag changes while the bags are closed")
  S:Close()
  B:Open()
end

-- Speichern / Laden
local tSave = B:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(tSave.nBorder == 3 and tSave.nSquare == 44 and tSave.strCombo == "ctrl+alt", "settings saved")
B.tSettings.nBorder = 1
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tSave)
CHECK(B.tSettings.nBorder == 3, "settings restored")
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { nBorder = 9, strCombo = "evil" })
CHECK(B.tSettings.nBorder == 3 and B.tSettings.strCombo == "ctrl+alt", "bad saved values ignored")

-- Sprachen: Erkennung, Schluesselgleichheit en/de/fr, Umschalten per Befehl und Optionsknopf
do
  local tS = B:GetStrings()
  CHECK(tS.en and tS.de and tS.fr, "string tables en/de/fr present")
  local function walk(tEn, tOther, strPath, strLang)
    for k, v in pairs(tEn) do
      local o = tOther[k]
      local strKey = strPath .. "." .. tostring(k)
      CHECK(o ~= nil, strLang .. " has key " .. strKey)
      if type(v) == "table" then
        if type(o) == "table" then walk(v, o, strKey, strLang) else CHECK(false, strLang .. " table " .. strKey) end
      elseif type(v) == "string" and type(o) == "string" then
        local _, nEn = v:gsub("%%[ds]", "")
        local _, nOt = o:gsub("%%[ds]", "")
        CHECK(nEn == nOt, strLang .. " placeholders " .. strKey)
      end
    end
    for k in pairs(tOther) do CHECK(tEn[k] ~= nil, strLang .. " extra key " .. strPath .. "." .. tostring(k)) end
  end
  walk(tS.en, tS.de, "L", "de")
  walk(tS.en, tS.fr, "L", "fr")
  CHECK(#tS.fr.coins == 4, "fr coins")
  local function fresh(nId)
    LANGID = nId
    local o = getmetatable(B).__index:new()
    o:ApplyLanguageSetting()
    return o
  end
  CHECK(fresh(3).strLang == "fr", "languageId 3 -> fr")
  CHECK(fresh(1).strLang == "en", "languageId 1 -> en")
  CHECK(fresh(2).strLang == "de", "languageId 2 -> de")
  LANGID = 2
end
local function slash(str) SLASH.nb[2][SLASH.nb[1]](SLASH.nb[2], "nb", str) end
slash("lang")
CHECK(PRINTED[#PRINTED - 1]:find("Sprache") ~= nil, "/nb lang shows current language")
slash("lang fr")
CHECK(B.strLangSetting == "fr" and B.strLang == "fr" and B.L.title == "Sacs", "/nb lang fr")
CHECK(B.wndMain:FindChild("Title").text == "Sacs" and B.wndMain:FindChild("BagLabel").text == "Sacs", "window relabelled at once")
CHECK(B.wndMain:FindChild("FreeText").text:find("Libres") ~= nil, "free slots text French: " .. B.wndMain:FindChild("FreeText").text)
CHECK(B.wndMain:FindChild("BtnSellJunk").text == "Vendre la camelote" and B.wndMain:FindChild("BtnSort").text == "Ordre des sacs", "buttons French")
CHECK(B.wndOptions:FindChild("OptLang").text:find("Français") ~= nil, "options language row shows French")
CHECK(B.wndDelete:FindChild("DeleteBtn").text == "Détruire", "delete dialog French")
local tSaveFr = B:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
CHECK(tSaveFr.strLang == "fr", "language saved")
local wndOL = B.wndOptions:FindChild("OptLang")
B:OnOptionClick(wndOL, wndOL, 0)
CHECK(B.strLangSetting == "auto" and B.strLang == "de" and B.L.title == "Taschen", "options button: fr -> auto (client German)")
CHECK(wndOL.text:find("Auto") ~= nil and B.wndMain:FindChild("Title").text == "Taschen", "German unchanged after cycling")
B:OnOptionClick(wndOL, wndOL, GameLib.CodeEnumInputMouse.Right)
CHECK(B.strLangSetting == "fr", "right click goes back")
slash("lang en")
CHECK(B.strLang == "en" and B.wndMain:FindChild("Title").text == "Bags" and B.wndMain:FindChild("FreeText").text:find("Free") ~= nil, "/nb lang en")
slash("lang xx")
CHECK(B.strLangSetting == "en" and PRINTED[#PRINTED]:find("/nb lang") ~= nil, "unknown language rejected")
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { nBorder = 3 })
CHECK(B.strLangSetting == "en", "old save without language keeps the setting")
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tSaveFr)
CHECK(B.strLangSetting == "fr" and B.strLang == "fr" and B.wndMain:FindChild("Title").text == "Sacs", "restore language")
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, { strLang = "xx" })
CHECK(B.strLangSetting == "fr", "invalid saved language ignored")
LANGID = 3
slash("lang auto")
CHECK(B.strLang == "fr", "auto with French client")
LANGID = 2
slash("lang auto")
CHECK(B.strLang == "de" and B.wndMain:FindChild("Title").text == "Taschen" and B.wndMain:FindChild("FreeText").text:find("Frei") ~= nil, "back to German")
B.tSettings.nBorder, B.tSettings.nSquare = 3, 44
B:RefreshAll()

-- Schliessen
B.tSettings.nBorder, B.tSettings.nSquare = 3, 40
B:RefreshAll()
FIRE("ToggleInventory")
CHECK(not W:IsShown() and B.wndBag.seen, "closes and marks items seen")

-- Vorschau mit Haendler offen und Ctrl+Alt gedrueckt
FIRE("InvokeVendorWindow")
KEYS.ctrl, KEYS.alt = true, true
TICK()
B:OnCellClick(hit5, hit5, GameLib.CodeEnumInputMouse.Right)
local p3 = SNAPSHOT(W, 840)
local dl2, dt2 = B.wndDelete:Rect()
B.wndDelete.ap = { 0, 0, 0, 0 }; B.wndDelete.ao = { 840 + 60, 300, 840 + 300, 374 }
local out = {}
p3 = p3 .. "\n" .. SNAPSHOT_RAW(B.wndDelete)
table.insert(tPanels, p3)
PREVIEW_HTML = PREVIEW(tPanels)
