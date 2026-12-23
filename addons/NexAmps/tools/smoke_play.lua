-- Scenarios for tools/smoke_test.py. Fixture checks only run with the made-up data set.
local A = ADDON
CHECK(A ~= nil, "addon registered")
A:OnLoad()
PENDING_DOC.obj[PENDING_DOC.fn](PENDING_DOC.obj)
-- Carbine registers after NexAmps here, so NexAmps must not rely on running second
Apollo.RegisterEventHandler("GenericEvent_OpenEldanAugmentation", "Initialize", ADDONS.AbilityAMPs)

local function panel() return A.wndMain end
local function visibleRows()
  local t = {}
  for nId, w in pairs(A.tRows) do if w.shown then table.insert(t, nId) end end
  table.sort(t)
  return t
end
local function rowsInOrder()
  local t = {}
  for nId, w in pairs(A.tRows) do if w.shown then table.insert(t, { nId, w.ao[2] }) end end
  table.sort(t, function(a, b) return a[2] < b[2] end)
  local r = {}
  for i, x in ipairs(t) do r[i] = x[1] end
  return r
end
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
local function search(s) A.wndSearch:SetText(s); A:OnSearchChanged(A.wndSearch, A.wndSearch, s) end
local function wheel() return (A:GetWheelForms()) end
local function chip(kind, key) return kind == "cat" and A.tCatChips[key] or A.tStateChips[key] end
local function click(w, eBtn) local fn = w.def.events.MouseButtonDown; w.handler[fn](w.handler, w, w, eBtn or 0) end

-- 1) /amp opens the Abilities window on the AMP tab and docks the finder
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "")
CHECK(ADDONS.Abilities.tWndRefs.wndMain ~= nil, "/amp opened the Abilities window")
CHECK(ADDONS.AbilityAMPs.tWndRefs.wndMain ~= nil, "Carbine AMP page built")
CHECK(panel() and panel():IsShown(), "finder shown")
TICK()
local l, t, r, b = panel():GetAnchorOffsets()
CHECK(l == 1208 + 6 and r - l == 380, "docked right of the Abilities window (" .. l .. "," .. r .. ")")
CHECK(t == 120 + 24 and b == 960 - 24, "docked height follows the Abilities window")
CHECK(A.bHooked, "hooked into AbilityAMPs.RedrawAll")
local nAll = #AMPS
CHECK(#visibleRows() == nAll, "all AMPs listed (" .. #visibleRows() .. "/" .. nAll .. ")")
CHECK(panel():FindChild("Hits").text == nAll .. " / " .. nAll, "hit counter")
CHECK(panel():FindChild("Points").text:find("frei") ~= nil, "points line in German")
CHECK(#A.wndMain:FindChild("HeaderBands").children == 13, "header gradient bands")

if not REAL_DATA then
  -- 2) search in names
  search("kritisch")
  local v = visibleRows()
  CHECK(#v == 3 and has(v, 101) and has(v, 102) and has(v, 103), "search 'kritisch' -> 101,102,103 (" .. table.concat(v, ",") .. ")")
  CHECK(A.tRows[101]:FindChild("Name").aml:find('<T TextColor="ff00f0ff">Kritisch</T>e Treffer', 1, true) ~= nil, "name hit highlighted")
  CHECK(A.tRows[103]:FindChild("Snippet").aml:find('<T TextColor="ffffd23f">Kritisch</T>', 1, true) ~= nil, "tooltip hit highlighted in snippet")
  local wf = wheel()
  CHECK(wf[104].opacity < 0.5 and wf[101].opacity == 1, "wheel dims non-matching AMPs")
  -- 3) several words, exclusion
  search("kritisch -blut")
  v = visibleRows()
  CHECK(#v == 2 and not has(v, 103), "'-blut' excludes Blutrausch")
  search("schaden stärken")
  v = visibleRows()
  CHECK(#v == 1 and v[1] == 103, "two words must both match (tooltip text)")
  -- 4) tooltip only, umlauts, case
  search("SCHADEN")
  v = visibleRows()
  CHECK(#v == 2 and has(v, 103) and has(v, 104), "tooltip-only search, upper case")
  search("ärger")
  v = visibleRows()
  CHECK(#v == 1 and v[1] == 402, "umlaut search matches 'ÄRGER'/'Ärger'")
  CHECK(A.tRows[402]:FindChild("Name").aml:find(">Ärger</T>", 1, true) ~= nil, "umlaut highlight keeps original case")
  -- 5) category and tier words
  search("t3")
  v = visibleRows()
  CHECK(#v == 1 and v[1] == 104, "tier word 't3'")
  search("unterstützung")
  v = visibleRows()
  CHECK(#v == 2 and has(v, 201) and has(v, 202), "category name searchable")
  search("zzzz")
  CHECK(#visibleRows() == 0 and panel():FindChild("Empty").shown, "empty message")
  CHECK(panel():FindChild("SearchGlow").bg == "ffff4a5a", "search glow turns red with no hits")

  -- 6) Enter jumps to the first hit in the wheel
  search("flinke")
  A:OnSearchReturn()
  CHECK(A.nSelectedId == 302, "Enter selects first hit")
  local wndLayer = ADDONS.AbilityAMPs.tWndRefs.wndMain:FindChild("ScrollContainer:LightBulbLayer")
  CHECK(A.wndLock and A.wndLock.parent == wndLayer, "target marker sits in the wheel's top layer, not in 'Amps'")
  local nAmpsChildren = #ADDONS.AbilityAMPs.tWndRefs.wndMain:FindChild("ScrollContainer:Amps").children
  CHECK(nAmpsChildren == nAll, "no foreign window inside Carbine's Amps container")
  CHECK(#A.wndLock.children == 8, "marker has 8 corner bars")
  local sc = ADDONS.AbilityAMPs.tWndRefs.wndMain:FindChild("ScrollContainer")
  CHECK(sc.vscroll ~= 170, "wheel scrolled to the AMP")
  local ao1 = A.wndLock.ao[1]
  for _ = 1, 6 do TICK() end
  CHECK(A.wndLock.ao[1] ~= ao1, "marker pulses")
  CHECK(A.tRows[302]:FindChild("Selected").shown, "row marked as selected")

  -- 7) filters
  search("")
  CHECK(#visibleRows() == nAll, "empty search shows all")
  CHECK(wheel()[104].opacity == 1, "no filter -> wheel not dimmed")
  click(chip("cat", 3))
  v = visibleRows()
  CHECK(#v == 4 and has(v, 101) and has(v, 104), "assault chip -> only assault")
  click(chip("cat", 2), 1)
  CHECK(#visibleRows() == 6, "right-click adds support")
  click(chip("cat", 2), 1)
  click(chip("cat", 3))
  CHECK(#visibleRows() == nAll, "clicking the only active chip clears the filter")
  click(chip("state", "pickable"))
  v = visibleRows()
  CHECK(has(v, 102) and has(v, 402) and has(v, 302) and not has(v, 104) and not has(v, 101) and not has(v, 501), "pickable filter (" .. table.concat(v, ",") .. ")")
  CHECK(A.tRows[102]:FindChild("Pick").shown and not A.tRows[104]:FindChild("Pick").shown, "pick button only on pickable rows")
  click(chip("state", "locked"))
  v = visibleRows()
  CHECK(has(v, 104) and has(v, 501) and not has(v, 102), "locked filter")
  CHECK(A.tRows[104]:FindChild("State").text == "GESPERRT", "locked badge")
  click(chip("state", "active"))
  v = visibleRows()
  CHECK(#v == 3 and has(v, 101) and has(v, 201) and has(v, 401), "active filter")
  click(chip("state", "all"))

  -- 8) star
  click(A.tRows[302]:FindChild("Fav"))
  CHECK(A.tFav[302], "starred")
  CHECK(A.tRows[302]:FindChild("Fav").text == "*", "star shown")
  CHECK(rowsInOrder()[1] == 302, "starred rows on top")
  click(chip("state", "fav"))
  v = visibleRows()
  CHECK(#v == 1 and v[1] == 302, "starred filter")
  click(chip("state", "all"))

  -- 9) pick through Carbine's own handler
  click(A.tRows[102]:FindChild("Pick"))
  CHECK(PICKED == 102 and UPDATED == 102, "pick calls AbilityAMPs:OnAmpFormBtn with the wheel button")
  CHECK(A.tById[102].strState == "pending", "picked AMP is 'pending' until saved")
  CHECK(A.tRows[102]:FindChild("State").text == "GEWÄHLT", "pending badge")
  CHECK(panel():FindChild("Points").text:find("^%d+ von 47") ~= nil, "points updated")
  -- 10) Carbine rebuilds the wheel -> finder re-applies, marker not duplicated
  search("kritisch")
  A:Select(103, true)
  ADDONS.AbilityAMPs:OnStartRedrawAll(ADDONS.Abilities.wndAmpParent)
  local wf2 = wheel()
  CHECK(wf2[104].opacity < 0.5, "dimming re-applied after Carbine redraw")
  local wndLayer2 = ADDONS.AbilityAMPs.tWndRefs.wndMain:FindChild("ScrollContainer:LightBulbLayer")
  CHECK(A.wndLock and A.wndLock.valid and A.wndLock.parent == wndLayer2 and #wndLayer2.children == 1, "marker rebuilt once in the new wheel")
  ADDONS.AbilityAMPs:RedrawAll()
  CHECK(#wndLayer2.children == 1, "redraw without new window does not stack markers")
end

-- 11) sort, dim, dock
local s0 = A.strSort
click(panel():FindChild("BtnSort"))
CHECK(A.strSort ~= s0, "sort cycles")
click(panel():FindChild("BtnSort"), 1)
CHECK(A.strSort == s0, "right-click cycles back")
for _ = 1, 5 do click(panel():FindChild("BtnSort")) end
CHECK(A.strSort == s0, "sort wraps around")
search("a")
click(panel():FindChild("BtnDim"))
CHECK(not A.bDim, "dim off")
local bAllOne = true
for _, w in pairs(wheel()) do if w.opacity ~= 1 then bAllOne = false end end
CHECK(bAllOne, "dim off -> wheel fully visible")
click(panel():FindChild("BtnDim"))
panel().ao = { 50, 50, 430, 650 }
A:OnWindowMove(panel(), panel())
CHECK(not A.bDocked and A.tPos[1] == 50, "dragging undocks")
TICK()
CHECK(panel().ao[1] == 50, "undocked window stays put")
click(panel():FindChild("BtnDock"))
CHECK(A.bDocked and panel().ao[1] == 1214, "dock button snaps back")

-- 12) save / restore
local tChar = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Character)
local tAcc = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
local B = getmetatable(A).__index:new()
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Character, tChar)
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, tAcc)
if not REAL_DATA then CHECK(B.tFav[302], "stars restored per character") end
CHECK(B.bDim == A.bDim and B.strSort == A.strSort and B.bDocked == A.bDocked, "account settings restored")
B:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strSort = "bogus", arCats = { 99, 3 }, tPos = { 1 } })
CHECK(B.strSort == "cat" and B.tCatFilter[3] and not B.tCatFilter[99] and B.tPos == nil, "bad saved values ignored")

-- 13) Esc: first clears, second closes; closing restores the wheel
search("kritisch")
A:OnSearchEscape(A.wndSearch, A.wndSearch)
CHECK(A.strQuery == "" and panel():IsShown(), "Esc clears search")
search("kritisch")
A:OnSearchEscape(A.wndSearch, A.wndSearch)
A:OnSearchEscape(A.wndSearch, A.wndSearch)
CHECK(not panel():IsShown(), "second Esc closes")
bAllOne = true
for _, w in pairs(wheel()) do if w.opacity ~= 1 then bAllOne = false end end
CHECK(bAllOne and A.wndLock == nil, "closing restores the wheel")

-- 14) /amp <words> opens and searches; AMP tab close event closes; Abilities closed -> closes
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "Erhöht")
CHECK(panel():IsShown() and A.strQuery == "Erhöht" and A.wndSearch.text == "Erhöht", "/amp <words> searches")
FIRE("GenericEvent_CloseEldanAugmentation")
CHECK(not panel():IsShown(), "AMP tab closed -> finder closes")
FIRE("GenericEvent_OpenEldanAugmentation", ADDONS.Abilities.wndAmpParent)
TICK()
CHECK(panel():IsShown(), "AMP tab opened -> finder opens (after the attach timer)")
ADDONS.AbilityAMPs.tWndRefs.wndMain:Destroy()
ADDONS.Abilities:OnClose()
TICK()
CHECK(not panel():IsShown(), "Abilities window closed -> finder closes")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "auto")
CHECK(not A.bAutoOpen and PRINTED[#PRINTED]:find("nicht mehr") ~= nil, "/amp auto switches auto-open off")
FIRE("GenericEvent_OpenEldanAugmentation", ADDONS.Abilities.wndAmpParent)
TICK()
CHECK(not panel():IsShown(), "auto-open off -> AMP tab does not open the finder")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "auto")
CHECK(A.bAutoOpen, "/amp auto switches it back on")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "hilfe")
CHECK(PRINTED[#PRINTED]:find("/amp") ~= nil, "help line")

-- 15) without Carbine AbilityAMPs (replaced by another addon): list only, no pick
local saved = ADDONS.AbilityAMPs
ADDONS.AbilityAMPs = nil
A:Open()
CHECK(panel():IsShown() and #visibleRows() > 0, "list works without AbilityAMPs")
local bPick = false
for _, w in pairs(A.tRows) do if w:FindChild("Pick").shown then bPick = true end end
CHECK(not bPick, "no pick buttons without AbilityAMPs")
A:Close()
ADDONS.AbilityAMPs = saved

-- 16) no AMP data (low level)
local savedAmps = AMPS
AMPS = {}
A:Open()
CHECK(panel():FindChild("Empty").shown and panel():FindChild("Empty").text:find("Stufe 6") ~= nil, "no-data message")
A:Close()
AMPS = savedAmps

-- 17) languages: detection, key equality en/de/fr, override command, header button
do
  local tS = A:GetStrings()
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
  for _, tCat in ipairs({ 1, 2, 3, 4, 5, 6 }) do
    local t = A:GetCategories()[tCat]
    CHECK(t.fr ~= nil and t.short.fr ~= nil and t.short.de ~= nil and t.short.en ~= nil, "category names en/de/fr " .. tCat)
  end
  local function fresh(nId)
    LANGID = nId
    local o = getmetatable(A).__index:new()
    o:ApplyLanguageSetting()
    return o
  end
  CHECK(fresh(3).strLang == "fr", "languageId 3 -> fr")
  CHECK(fresh(1).strLang == "en", "languageId 1 -> en")
  CHECK(fresh(2).strLang == "de", "languageId 2 -> de")
  LANGID = 2
end
-- override command, window rebuilt at once, header button, save/restore
panel():Show(true)
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang")
CHECK(PRINTED[#PRINTED - 1]:find("Sprache") ~= nil, "/amp lang shows current language")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang fr")
CHECK(A.strLangSetting == "fr" and A.strLang == "fr", "/amp lang fr")
CHECK(panel() and panel():IsShown() and panel():FindChild("Title").text == "RECHERCHE D'AMP", "window rebuilt in French")
CHECK(panel():FindChild("States") and A.tStateChips.fav.text == "Favoris" and A.tCatChips[3].text == "ASSA", "chips French")
CHECK(panel():FindChild("Points").text:find("libres") ~= nil, "points line French: " .. panel():FindChild("Points").text)
CHECK(panel():FindChild("BtnLang").text == "FR", "language button shows FR")
local nAnyRow
for nId, w in pairs(A.tRows) do nAnyRow = nAnyRow or nId end
CHECK(A.tById[nAnyRow].strCat ~= nil and A.tRows[nAnyRow]:FindChild("Meta").text:find("Palier") ~= nil, "row meta French (own category names)")
search("palier 1")
CHECK(#visibleRows() > 0, "French tier word 'palier 1' finds AMPs")
search("")
local tSaveFr = A:OnSave(GameLib.CodeEnumAddonSaveLevel.Account)
CHECK(tSaveFr.strLang == "fr", "language saved")
-- header button cycles fr -> auto (left click), right click goes back
click(panel():FindChild("BtnLang"))
CHECK(A.strLangSetting == "auto" and A.strLang == "de" and panel():FindChild("BtnLang").text == "AUTO", "button: fr -> auto (client German)")
click(panel():FindChild("BtnLang"), GameLib.CodeEnumInputMouse.Right)
CHECK(A.strLangSetting == "fr", "right click goes back")
click(panel():FindChild("BtnLang"))
click(panel():FindChild("BtnLang"))
CHECK(A.strLangSetting == "de" and panel():FindChild("Title").text == "AMP-FINDER" and panel():FindChild("Points").text:find("frei") ~= nil, "German unchanged")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang en")
CHECK(A.strLang == "en" and panel():FindChild("Points").text:find("free") ~= nil, "/amp lang en")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang xx")
CHECK(A.strLangSetting == "en" and PRINTED[#PRINTED]:find("/amp lang") ~= nil, "unknown language rejected")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { nVersion = 1, bDim = true })
CHECK(A.strLangSetting == "en", "old save without language keeps the setting")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, tSaveFr)
CHECK(A.strLangSetting == "fr" and A.strLang == "fr", "restore language")
A:OnRestore(GameLib.CodeEnumAddonSaveLevel.Account, { strLang = "xx" })
CHECK(A.strLangSetting == "fr", "invalid saved language ignored")
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang auto")
CHECK(A.strLangSetting == "auto" and A.strLang == "de" and A.L.title == "AMP-FINDER", "/amp lang auto follows the client")
LANGID = 3
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang auto")
CHECK(A.strLang == "fr", "auto with French client")
LANGID = 2
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "lang auto")
CHECK(A.strLang == "de", "auto with German client")

-- Preview state
SLASH.amp[2][SLASH.amp[1]](SLASH.amp[2], "amp", "")
search(REAL_DATA and "schaden" or "kritisch")
A:OnSearchReturn()
for _ = 1, 3 do TICK() end
PREVIEW_HTML = PREVIEW(panel())
