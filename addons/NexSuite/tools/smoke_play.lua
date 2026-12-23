-- Szenarien fuer tools/smoke_test.py. SCENARIO sagt, welches laeuft.
local ACC, CHAR = GameLib.CodeEnumAddonSaveLevel.Account, GameLib.CodeEnumAddonSaveLevel.Character

-- Client-Start nachspielen: OnLoad aller Addons in Ladereihenfolge, dann die XML-Rueckrufe
local function Startup()
  for _, t in ipairs(LOADORDER) do
    CURRENT_ROOT = t.root
    if t.addon.OnLoad then t.addon:OnLoad() end
  end
  FLUSHDOCS()
end

local function Restore(addon, eLevel, tData)
  if addon.OnRestore then addon:OnRestore(eLevel, tData) end
end

local function ListNames()
  local iml = Apollo.GetAddon("InterfaceMenuList")
  local ar = {}
  for _, w in ipairs(iml.wndList:FindChild("FullListScroll"):GetChildren()) do table.insert(ar, w:GetName()) end
  return ar
end
local function Has(ar, s) for _, x in ipairs(ar) do if x == s then return true end end return false end

local function AddMenuEntry(strText, strEvent)
  FIRE("InterfaceMenuList_NewAddOn", strText, { strEvent, "", "" })
end

local Suite = Apollo.GetAddon("NexSuite")
CHECK(Suite == NexSuite, "Kern ist als ein Addon angemeldet")
local nRegistered = 0
for _, t in ipairs(LOADORDER) do if t.root == "NexSuite" then nRegistered = nRegistered + 1 end end
CHECK(nRegistered == 1, "nur EIN Apollo.RegisterAddon fuer die ganze Suite (Module zaehlen nicht)")
CHECK(LOADORDER[#LOADORDER].bConfigure == true, "Knopf unter Esc -> Konfigurieren")
local Mod = NexSuite.tModules.ItemAdd
CHECK(Mod ~= nil, "Modul ItemAdd angemeldet")

-----------------------------------------------------------------------------------------------
if SCENARIO == "main" then
  Startup()
  CHECK(NexSuite.bReady, "Suite bereit nach dem Laden der XML")
  CHECK(Mod.bEnabled, "ItemAdd ist per Vorgabe an")
  CHECK(NexSuite.imlHooked ~= nil, "Haken im Interface-Menue sitzt")
  local iml = Apollo.GetAddon("InterfaceMenuList")
  CHECK(iml.tMenuData["NexSuite"] ~= nil, "Suite hat einen Eintrag im Interface-Menue")
  CHECK(iml.tMenuData["Items holen"] == nil, "Module haben KEINEN eigenen Eintrag im Interface-Menue")

  -- andere Addons melden sich an
  local nMeter = 0
  NEXMETER = { OnToggle = function() nMeter = nMeter + 1 end }
  Apollo.RegisterEventHandler("NexMeter_Toggle", "OnToggle", NEXMETER)
  AddMenuEntry("NexMeter", "NexMeter_Toggle")
  AddMenuEntry("NexLFG", "NexLFG_Toggle")
  AddMenuEntry("NexWho", "NexWho_Toggle")
  AddMenuEntry("Catalog", "Catalog_Toggle")
  AddMenuEntry("ForgeUI Options", "ForgeUI_Toggle")   -- nur einer: keine Gruppe
  local ar = ListNames()
  CHECK(Has(ar, "Nex …"), "Gruppe 'Nex …' erscheint in der Liste")
  CHECK(not Has(ar, "NexMeter") and not Has(ar, "NexLFG") and not Has(ar, "NexWho"), "Nex-Eintraege stecken in der Gruppe")
  CHECK(Has(ar, "NexSuite"), "eigener Suite-Eintrag bleibt sichtbar")
  CHECK(Has(ar, "Catalog") and Has(ar, "ForgeUI Options"), "andere Eintraege bleiben sichtbar")
  CHECK(not Has(ar, "ForgeUI …"), "Gruppe mit nur einem Eintrag wird nicht gebildet")
  CHECK(iml.tMenuData["NexMeter"] ~= nil, "tMenuData behaelt die Eintraege (Anpinnen geht weiter)")

  -- Gruppe oeffnen und Eintrag waehlen
  FIRE(iml.tMenuData["Nex …"][1])
  local wndPopup = NexSuite.wndPopup
  CHECK(wndPopup and wndPopup:IsShown(), "Gruppen-Popup offen")
  local arRows = wndPopup:FindChild("List"):GetChildren()
  CHECK(#arRows == 3, "Popup zeigt die 3 Nex-Eintraege (" .. #arRows .. ")")
  CHECK(arRows[1]:FindChild("Btn"):GetText() == "NexLFG", "sortiert: NexLFG zuerst")
  CLICK(arRows[2]:FindChild("Btn"))
  CHECK(nMeter == 1, "Klick auf NexMeter loest dessen Event aus")
  CHECK(not wndPopup:IsValid(), "Popup nach dem Klick zu")

  -- Suche im Menue findet versteckte Eintraege
  iml.wndList:FindChild("SearchEditBox"):SetText("meter")
  iml:FullListRedraw()
  CHECK(Has(ListNames(), "NexMeter"), "Suche zeigt NexMeter trotz Gruppe")
  iml.wndList:FindChild("SearchEditBox"):SetText("")
  iml:FullListRedraw()
  CHECK(not Has(ListNames(), "NexMeter"), "nach der Suche wieder gruppiert")

  -- Suite-Eintrag: Module + Optionen
  FIRE(iml.tMenuData["NexSuite"][1])
  arRows = NexSuite.wndPopup:FindChild("List"):GetChildren()
  CHECK(#arRows == 3, "Suite-Menue: ItemAdd + GroupDots + Optionen")
  CLICK(arRows[1]:FindChild("Btn"))
  CHECK(Mod.wndMain:IsShown(), "Menue oeffnet das Modulfenster")

  -- Modul arbeitet
  Mod.wndMain:FindChild("Input"):SetText("/c item add 1001 2\n/c item add 1002\n1001\n!item add 9999")
  CLICK(Mod.wndMain:FindChild("BtnRead"))
  CHECK(#Mod.tItems == 3, "drei verschiedene Items gelesen")
  CLICK(Mod.wndMain:FindChild("BtnAll"))
  TICK(); TICK(); TICK()
  CHECK(#SENT == 3 and SENT[1] == "/c item add 1001 2", "Alle holen schickt drei Befehle (" .. tostring(SENT[1]) .. ")")
  CHECK(RUNNINGTIMERS(Mod) == 0, "Warteschlange beendet, Timer steht")
  SLASHCMD("bia", "bang")
  CHECK(Mod.bBang == true, "/bia bang schaltet den Befehlsweg")

  -- Speichern
  local tAcc = Suite:OnSave(ACC)
  CHECK(tAcc.tModules.ItemAdd.bBang == true, "Moduldaten liegen unter dem Modulnamen")

  -- Ausschalten per Slash
  local wndOld = Mod.wndMain
  SLASHCMD("ns", "aus itemadd")
  CHECK(not Mod.bEnabled, "/ns aus itemadd schaltet aus")
  CHECK(not wndOld:IsValid(), "Fenster des Moduls zerstoert")
  CHECK(RUNNINGTIMERS(Mod) == 0, "Timer des Moduls gestoppt")
  SLASHCMD("bia", "")
  CHECK(string.find(LASTPRINT(), "ausgeschaltet") ~= nil, "/bia meldet: Modul aus")
  tAcc = Suite:OnSave(ACC)
  CHECK(tAcc.tEnabled.ItemAdd == false, "Aus-Zustand wird gespeichert")
  CHECK(tAcc.tModules.ItemAdd and tAcc.tModules.ItemAdd.bBang == true, "Einstellungen bleiben erhalten, obwohl das Modul aus ist")
  FIRE(iml.tMenuData["NexSuite"][1])
  CHECK(#NexSuite.wndPopup:FindChild("List"):GetChildren() == 2, "ausgeschaltetes Modul fehlt im Suite-Menue")
  NexSuite.wndPopup:Close()

  -- Optionsfenster
  SLASHCMD("ns", "")
  local wndOpt = NexSuite.wndOptions
  CHECK(wndOpt:IsShown(), "/ns oeffnet die Optionen")
  local wndRow = wndOpt:FindChild("ModuleList"):GetChildren()[1]
  CHECK(wndRow:FindChild("Check"):GetText() == "Items holen" and not wndRow:FindChild("Check"):IsChecked(), "Modulzeile: Name, Haken aus")
  CHECK(wndRow:FindChild("Status"):GetText() == "aus", "Zustand 'aus'")
  TOGGLE(wndRow:FindChild("Check"), true)
  CHECK(Mod.bEnabled and Mod.wndMain and Mod.wndMain:IsValid(), "Haken setzen schaltet das Modul wieder ein (neues Fenster)")
  CHECK(Mod.bBang == true, "Einstellung nach dem Wiedereinschalten noch da")
  CHECK(wndOpt:FindChild("MenuStatus"):GetText() == NexSuite.L.menuActive, "Optionen: Gruppieren aktiv")
  local arGroupRows = wndOpt:FindChild("GroupList"):GetChildren()
  CHECK(#arGroupRows == 3, "drei Vorgabe-Gruppen")
  CHECK(arGroupRows[1]:FindChild("Count"):GetText() == "3 Einträge", "Zaehler Nex: " .. arGroupRows[1]:FindChild("Count"):GetText())

  -- Gruppe umbenennen, Praefix aendern, Gruppieren abschalten
  TYPE(arGroupRows[1]:FindChild("Name"), "Nex-Addons")
  ar = ListNames()
  CHECK(Has(ar, "Nex-Addons …") and not Has(ar, "Nex …"), "Umbenennen ersetzt den Gruppeneintrag")
  TYPE(arGroupRows[2]:FindChild("Prefix"), "C")      -- ForgeUI-Gruppe greift jetzt auf "Catalog"... nur 1
  CHECK(Has(ListNames(), "Catalog"), "Gruppe mit einem Treffer bleibt aufgeloest")
  TOGGLE(wndOpt:FindChild("GroupCheck"), false)
  ar = ListNames()
  CHECK(Has(ar, "NexMeter") and Has(ar, "NexLFG") and not Has(ar, "Nex-Addons …"), "Gruppieren aus: alles wieder einzeln")
  TOGGLE(wndOpt:FindChild("GroupCheck"), true)
  CHECK(not Has(ListNames(), "NexMeter"), "Gruppieren an: wieder gruppiert")
  CLICK(wndOpt:FindChild("BtnResetGroups"))
  CHECK(Has(ListNames(), "Nex …"), "Vorgabe wiederhergestellt")
  CLICK(wndOpt:FindChild("BtnAddGroup"))
  CHECK(#wndOpt:FindChild("GroupList"):GetChildren() == 4, "Gruppe hinzugefuegt")
  CLICK(wndOpt:FindChild("GroupList"):GetChildren()[4]:FindChild("BtnDelete"))
  CHECK(#NexSuite:GetGroups() == 3, "Gruppe entfernt")

  -- Speichern und in eine "neue Sitzung" laden
  local tSaveAcc = Suite:OnSave(ACC)
  local tSaveChar = Suite:OnSave(CHAR)
  CHECK(tSaveAcc.tSettings.bGroupMenu == true and #tSaveAcc.tSettings.arGroups == 3, "Menue-Einstellungen gespeichert")
  CHECK(tSaveChar.tEnabled == nil, "Charakter-Ebene speichert keine Konto-Einstellungen")
  SAVED_ACC = tSaveAcc

  -- Haken faellt bei einem Fehler sauber zurueck
  local fnHide = NexSuite.MenuHideMembers
  NexSuite.MenuHideMembers = function() error("Test") end
  iml:FullListRedraw()
  NexSuite.MenuHideMembers = fnHide
  CHECK(NexSuite.imlHooked == nil and rawget(iml, "FullListRedraw") == nil, "Fehler im Haken: Original-Methode wieder aktiv")
  CHECK(NexSuite:MenuState() == "unavailable", "Optionen melden: nicht verfuegbar")

  -- Fremde Einstellungen beim Laden
  Restore(Suite, ACC, { nVersion = 1, tEnabled = { ItemAdd = false }, tModules = { ItemAdd = { bBang = false } } })
  CHECK(not Mod.bEnabled and Mod.bBang == false, "OnRestore nach dem Start schaltet aus und setzt Daten")
  Restore(Suite, ACC, { nVersion = 99 })
  CHECK(not Mod.bEnabled, "unbekannte Speicherversion wird ignoriert")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "replaced" then
  local nNew = 0
  SPY = { OnNew = function(_, strKey) if strKey == "NexSuite" then nNew = nNew + 1 end end }
  Apollo.RegisterEventHandler("InterfaceMenuList_NewAddOn", "OnNew", SPY)
  Startup()
  CHECK(NexSuite.imlHooked == nil, "kein Interface-Menue zum Umhaengen")
  CHECK(nNew >= 1, "eigener Eintrag wird trotzdem gemeldet (fuer ein Ersatz-Menue)")
  CHECK(Mod.bEnabled, "Module laufen auch ohne Interface-Menue")
  SLASHCMD("ns", "")
  CHECK(NexSuite.wndOptions:FindChild("MenuStatus"):GetText() == NexSuite.L.menuUnavailable, "Optionen erklaeren, warum nicht gruppiert wird")
  CHECK(NexSuite.wndOptions:FindChild("GroupCheck").enabled == false, "Haken 'gruppieren' gesperrt")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "legacy" then
  Startup()
  CHECK(not Mod.bEnabled, "altes NexItemAdd laeuft: Modul bleibt aus")
  CHECK(NexSuite:Status(Mod) == "legacy", "Zustand: altes Addon installiert")
  CHECK(string.find(PRINTED[1] or "", "NexItemAdd") ~= nil, "Hinweis im Chat nennt das alte Addon")
  CHECK(SLASH["bia"] ~= nil, "/bia bleibt registriert")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "bridge" then
  Startup()
  CHECK(Mod.bEnabled, "Bruecke zaehlt nicht als altes Addon: Modul an")
  -- Client ruft OnRestore: erst die Bruecke (alte Daten), dann die Suite (noch leer)
  local Bridge = Apollo.GetAddon("NexItemAdd")
  Restore(Bridge, ACC, { bBang = true })
  CHECK(Mod.bBang == true, "alte Einstellung uebernommen")
  Restore(Suite, ACC, { nVersion = 1, tEnabled = {}, tModules = {} })
  CHECK(Mod.bBang == true, "spaeteres leeres Suite-OnRestore loescht die Uebernahme nicht")
  CHECK(Suite:OnSave(ACC).tModules.ItemAdd.bBang == true, "Uebernahme landet in der Suite-Speicherdatei")
  -- umgekehrte Reihenfolge mit vorhandenen Suite-Daten: Suite gewinnt
  Restore(Suite, ACC, { nVersion = 1, tModules = { ItemAdd = { bBang = false } } })
  CHECK(NexSuite:ImportLegacy("NexItemAdd", ACC, { bBang = true }) == false and Mod.bBang == false, "vorhandene Suite-Daten gewinnen")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "late" then
  Startup()
  CHECK(NexSuite.imlHooked == nil, "Interface-Menue noch nicht geladen")
  LOAD_LATE_IML()
  local iml = Apollo.GetAddon("InterfaceMenuList")
  CURRENT_ROOT = "InterfaceMenuList"
  iml:OnLoad()
  FLUSHDOCS()        -- feuert InterfaceMenuListHasLoaded
  CHECK(NexSuite.imlHooked == iml, "Haken sitzt nach InterfaceMenuListHasLoaded")
  CHECK(iml.tMenuData["NexSuite"] ~= nil, "Suite-Eintrag nachgemeldet")
  AddMenuEntry("NexA", "A"); AddMenuEntry("NexB", "B")
  CHECK(Has(ListNames(), "Nex …") and not Has(ListNames(), "NexA"), "Gruppe auch bei spaetem Menue")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "template" then
  Startup()
  local T = NexSuite.tModules.Template
  CHECK(T and not T.bEnabled, "Vorlage geladen, per Vorgabe aus")
  SLASHCMD("ns", "an vorlage")
  CHECK(T.bEnabled and HANDLERS("TargetUnitChanged") == 1, "an: Event abonniert")
  FIRE("TargetUnitChanged", {}); FIRE("TargetUnitChanged", {})
  SLASHCMD("bstpl")
  CHECK(string.find(LASTPRINT(), "2 Ziele") ~= nil, "Vorlage zaehlt: " .. LASTPRINT())
  SLASHCMD("ns", "aus Template")
  CHECK(HANDLERS("TargetUnitChanged") == 0, "aus: Event abgemeldet")
  CHECK(NexSuite:OnSave(CHAR).tModules.Template.nCount == 2, "Zaehler gespeichert, obwohl aus")
  SLASHCMD("ns", "liste")
  CHECK(string.find(LASTPRINT(), "Template %(aus%)") ~= nil, "/ns liste: " .. LASTPRINT())

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "groupdots" or SCENARIO == "groupdots-bridge" then
  local mm = MAKE_MINIMAP()
  Startup()
  local D = NexSuite.tModules.GroupDots
  CHECK(D.bEnabled, "GroupDots an")
  CHECK(SPRITES == 1, "Sprite-Datei einmal geladen")
  CHECK(rawget(mm, "HandleUnitCreated") ~= nil and rawget(mm, "DrawGroupMember") ~= nil, "beide Haken auf der MiniMap-Instanz")
  if SCENARIO == "groupdots-bridge" then
    Restore(Apollo.GetAddon("NexGroupDots"), ACC, { nVersion = 3, bEnabled = true, strSize = "medium", tColors = { [3] = "123456" } })
    CHECK(D.tSettings.strSize == "medium" and D.tSettings.tColors[3] == "123456", "Bruecke: Groesse und Farbe uebernommen")
    CHECK(NexSuite:OnSave(ACC).tModules.GroupDots.tColors[3] == "123456", "uebernommene Farbe in der Suite gespeichert")
  else
    GROUP = { MEMBER(1), MEMBER(3) }
    mm:HandleUnitCreated(GROUP[2])
    local d = mm.drawn[#mm.drawn]
    CHECK(d.icon == "NexSuiteDots:Dot" and d.color.b == 1 and d.info.bFixedSizeSmall == true, "Esper als blauer kleiner Punkt")
    CHECK(mm.tMinimapMarkerInfo.GroupMember.strIcon == "smiley" and mm.tMinimapMarkerInfo.GroupMember.bFixedSizeLarge == true, "Marker danach zurueckgesetzt")
    SLASHCMD("nexdots", "color esper 00ff00")
    mm:HandleUnitCreated(GROUP[2])
    CHECK(mm.drawn[#mm.drawn].color.g == 1 and mm.drawn[#mm.drawn].color.b == 0, "/nexdots color wirkt")
    SLASHCMD("nexdots", "")
    CHECK(D.wndMain and D.wndMain:IsShown(), "/nexdots oeffnet das Fenster")
    CHECK(#D.wndMain:FindChild("ClassList"):GetChildren() == 6, "sechs Klassenzeilen")
    local wnd = D.wndMain
    SLASHCMD("ns", "aus gruppenpunkte")
    CHECK(not D.bEnabled, "Modul aus")
    CHECK(rawget(mm, "HandleUnitCreated") == nil and rawget(mm, "DrawGroupMember") == nil, "Haken entfernt, Original-Methoden wieder aktiv")
    CHECK(not wnd:IsValid(), "Fenster zerstoert")
    CHECK(mm.drawn[#mm.drawn].icon == "smiley", "beim Ausschalten mit normalen Icons neu gezeichnet")
    CHECK(NexSuite:OnSave(ACC).tModules.GroupDots.tColors[3] == "00FF00", "Farbe bleibt gespeichert")
    -- ein anderes Addon haengt sich NACH uns ein: beim Ausschalten bleibt die Kette, unser Teil reicht durch
    SLASHCMD("ns", "an gruppenpunkte")
    local fnOurs = rawget(mm, "HandleUnitCreated")
    mm.HandleUnitCreated = function(tSelf, ...) return fnOurs(tSelf, ...) end
    SLASHCMD("ns", "aus gruppenpunkte")
    CHECK(rawget(mm, "HandleUnitCreated") ~= nil, "fremder Haken obenauf bleibt erhalten")
    mm:HandleUnitCreated(GROUP[2])
    CHECK(mm.drawn[#mm.drawn].icon == "smiley", "unser Haken reicht im Aus-Zustand nur durch")
  end

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "lang" then
  local mm = MAKE_MINIMAP()
  Startup()
  local D = NexSuite.tModules.GroupDots
  local function KeysOf(t) local k = {}; for key, v in pairs(t) do k[key] = type(v) end; return k end
  local function Ph(str) local n = {}; for p in str:gmatch("%%[ds]") do n[#n + 1] = p end; return table.concat(n) end
  -- Schluesselgleichheit en/de/fr, auch in verschachtelten Tabellen; Platzhalter gleich
  local function Compare(strWhere, tEn, tOther, strLang)
    for key, kind in pairs(KeysOf(tEn)) do
      CHECK(type(tOther[key]) == kind, strWhere .. " " .. strLang .. " hat " .. key)
      if kind == "table" and type(tOther[key]) == "table" then
        CHECK(#tOther[key] == #tEn[key], strWhere .. " " .. strLang .. "." .. key .. " gleich lang")
      elseif kind == "string" and type(tOther[key]) == "string" then
        CHECK(Ph(tOther[key]) == Ph(tEn[key]), strWhere .. " " .. strLang .. "." .. key .. " Platzhalter")
      end
    end
    for key in pairs(KeysOf(tOther)) do CHECK(tEn[key] ~= nil, strWhere .. " " .. strLang .. " ohne ueberzaehliges " .. key) end
  end
  for strWhere, tAll in pairs({ Core = NexSuite:GetStrings(), ItemAdd = NexSuite.tModules.ItemAdd:GetStrings(), GroupDots = D:GetStrings() }) do
    for _, strLang in ipairs({ "de", "fr" }) do Compare(strWhere, tAll.en, tAll[strLang], strLang) end
  end
  for _, strName in ipairs(NexSuite.arOrder) do
    local mod = NexSuite.tModules[strName]
    for _, strField in ipairs({ "tTitle", "tDesc", "tMenu" }) do
      if mod[strField] then CHECK(mod[strField].fr ~= nil and mod[strField].de ~= nil and mod[strField].en ~= nil, strName .. "." .. strField .. " in de/en/fr") end
    end
  end

  -- Start im deutschen Client, Vorgabe auto
  CHECK(NexSuite.strLang == "de" and NexSuite.tSettings.strLangSetting == "auto", "auto folgt dem deutschen Client")
  CHECK(NexSuite.tModules.ItemAdd.L.read == "Lesen", "Modul nutzt die Suite-Sprache (de)")
  local Mod = NexSuite.tModules.ItemAdd

  -- fr wird erkannt: Konsolenvariable 3 und Rueckfall ueber CRB_Cancel
  CONSOLE_LANG = 3; NexSuite:ApplyLanguage()
  CHECK(NexSuite.strLang == "fr" and NexSuite.L.options == "Options" and Mod.L.read == "Lire", "fr ueber locale.languageId 3")
  CONSOLE_LANG, CANCEL_TEXT = nil, "Annuler"; NexSuite:ApplyLanguage()
  CHECK(NexSuite.strLang == "fr", "fr ueber CRB_Cancel")
  CONSOLE_LANG, CANCEL_TEXT = 1, "Cancel"; NexSuite:ApplyLanguage()
  CHECK(NexSuite.strLang == "en" and Mod.L.read == "Read", "en erkannt")
  CONSOLE_LANG, CANCEL_TEXT = 2, "Abbrechen"; NexSuite:ApplyLanguage()
  CHECK(NexSuite.strLang == "de", "de erkannt")

  -- Optionsfenster und Moduldialoge offen, dann umschalten
  SLASHCMD("ns", "")
  local wndOpt = NexSuite.wndOptions
  SLASHCMD("bia", "")
  SLASHCMD("nexdots", "")
  CHECK(wndOpt:FindChild("BtnLang"):GetText() == "Sprache: Auto", "Knopf zeigt: " .. wndOpt:FindChild("BtnLang"):GetText())
  SLASHCMD("ns", "lang fr")
  CHECK(NexSuite.strLang == "fr" and NexSuite.tSettings.strLangSetting == "fr", "/ns lang fr")
  CHECK(string.find(LASTPRINT(), "Langue : fr") ~= nil, "Meldung auf fr: " .. LASTPRINT())
  CHECK(wndOpt:FindChild("HeadModules"):GetText() == "Modules" and wndOpt:FindChild("BtnAddGroup"):GetText() == "Ajouter un groupe", "Optionen neu beschriftet")
  CHECK(wndOpt:FindChild("BtnLang"):GetText() == "Langue: Français", "Knopf: " .. wndOpt:FindChild("BtnLang"):GetText())
  CHECK(wndOpt:FindChild("ModuleList"):GetChildren()[1]:FindChild("Check"):GetText() == "Obtenir des objets", "Modulname in fr")
  CHECK(Mod.wndMain:FindChild("BtnRead"):GetText() == "Lire" and Mod.wndMain:FindChild("Title"):GetText() == "Obtenir des objets", "ItemAdd-Fenster neu beschriftet")
  CHECK(D.wndMain:FindChild("ResetBtn"):GetText() == "Couleur par défaut" and D.wndMain:FindChild("ClassList"):GetChildren()[4]:GetText() == "Toubib", "GroupDots-Fenster neu beschriftet")
  SLASHCMD("nexdots", "color esper zzz")
  CHECK(string.find(LASTPRINT(), "6 chiffres") ~= nil, "GroupDots-Meldung auf fr: " .. LASTPRINT())
  SLASHCMD("nexdots", "color guerrier 112233")
  CHECK(string.find(LASTPRINT(), "112233") ~= nil, "franzoesischer Klassenname")
  SLASHCMD("ns", "liste")
  CHECK(string.find(LASTPRINT(), "Modules :") ~= nil and string.find(LASTPRINT(), "actif") ~= nil, "/ns liste auf fr")
  SLASHCMD("ns", "lang")
  CHECK(string.find(LASTPRINT(), "fr") ~= nil, "/ns lang ohne Argument zeigt die Sprache")

  -- Bruecke NexGroupDots folgt der Suite-Sprache
  local Bridge = Apollo.GetAddon("NexGroupDots")
  if Bridge then
    Bridge:OnHint()
    CHECK(string.find(SYSTEMCHAT, "NexSuite") ~= nil and string.find(SYSTEMCHAT, "transmis") ~= nil, "Bruecke spricht fr: " .. tostring(SYSTEMCHAT))
  end

  -- speichern, alte Daten ohne Sprache, Wiederherstellen
  local tSave = Suite:OnSave(ACC)
  CHECK(tSave.tSettings.strLang == "fr", "Sprache wird gespeichert")
  SLASHCMD("ns", "lang en")
  CHECK(NexSuite.strLang == "en" and Mod.L.read == "Read" and wndOpt:FindChild("BtnLang"):GetText() == "Language: English", "/ns lang en")
  SLASHCMD("ns", "lang xx")
  CHECK(NexSuite.strLang == "en" and string.find(LASTPRINT(), "/ns lang") ~= nil, "unbekannte Sprache abgelehnt")
  Restore(Suite, ACC, tSave)
  CHECK(NexSuite.strLang == "fr", "Wiederherstellen setzt fr")
  Restore(Suite, ACC, { nVersion = 1, tSettings = { bGroupMenu = true } })
  CHECK(NexSuite.tSettings.strLangSetting == "fr", "alte Daten ohne Sprache lassen die Einstellung stehen")
  SLASHCMD("ns", "lang auto")
  CHECK(NexSuite.tSettings.strLangSetting == "auto" and NexSuite.strLang == "de", "auto: zurueck zur Client-Sprache")

  -- Knopf im Optionsfenster schaltet durch: auto -> de -> en -> fr -> auto
  local arSeen = {}
  for i = 1, 4 do CLICK(wndOpt:FindChild("BtnLang")); arSeen[i] = NexSuite.tSettings.strLangSetting end
  CHECK(table.concat(arSeen, ",") == "de,en,fr,auto", "Knopf schaltet durch: " .. table.concat(arSeen, ","))
end
