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

local Suite = Apollo.GetAddon("BezSuite")
CHECK(Suite == BezSuite, "Kern ist als ein Addon angemeldet")
local nRegistered = 0
for _, t in ipairs(LOADORDER) do if t.root == "BezSuite" then nRegistered = nRegistered + 1 end end
CHECK(nRegistered == 1, "nur EIN Apollo.RegisterAddon fuer die ganze Suite (Module zaehlen nicht)")
CHECK(LOADORDER[#LOADORDER].bConfigure == true, "Knopf unter Esc -> Konfigurieren")
local Mod = BezSuite.tModules.ItemAdd
CHECK(Mod ~= nil, "Modul ItemAdd angemeldet")

-----------------------------------------------------------------------------------------------
if SCENARIO == "main" then
  Startup()
  CHECK(BezSuite.bReady, "Suite bereit nach dem Laden der XML")
  CHECK(Mod.bEnabled, "ItemAdd ist per Vorgabe an")
  CHECK(BezSuite.imlHooked ~= nil, "Haken im Interface-Menue sitzt")
  local iml = Apollo.GetAddon("InterfaceMenuList")
  CHECK(iml.tMenuData["BezSuite"] ~= nil, "Suite hat einen Eintrag im Interface-Menue")
  CHECK(iml.tMenuData["Items holen"] == nil, "Module haben KEINEN eigenen Eintrag im Interface-Menue")

  -- andere Addons melden sich an
  local nMeter = 0
  BEZMETER = { OnToggle = function() nMeter = nMeter + 1 end }
  Apollo.RegisterEventHandler("BezMeter_Toggle", "OnToggle", BEZMETER)
  AddMenuEntry("BezMeter", "BezMeter_Toggle")
  AddMenuEntry("BezLFG", "BezLFG_Toggle")
  AddMenuEntry("BezWho", "BezWho_Toggle")
  AddMenuEntry("Catalog", "Catalog_Toggle")
  AddMenuEntry("ForgeUI Options", "ForgeUI_Toggle")   -- nur einer: keine Gruppe
  local ar = ListNames()
  CHECK(Has(ar, "Bez …"), "Gruppe 'Bez …' erscheint in der Liste")
  CHECK(not Has(ar, "BezMeter") and not Has(ar, "BezLFG") and not Has(ar, "BezWho"), "Bez-Eintraege stecken in der Gruppe")
  CHECK(Has(ar, "BezSuite"), "eigener Suite-Eintrag bleibt sichtbar")
  CHECK(Has(ar, "Catalog") and Has(ar, "ForgeUI Options"), "andere Eintraege bleiben sichtbar")
  CHECK(not Has(ar, "ForgeUI …"), "Gruppe mit nur einem Eintrag wird nicht gebildet")
  CHECK(iml.tMenuData["BezMeter"] ~= nil, "tMenuData behaelt die Eintraege (Anpinnen geht weiter)")

  -- Gruppe oeffnen und Eintrag waehlen
  FIRE(iml.tMenuData["Bez …"][1])
  local wndPopup = BezSuite.wndPopup
  CHECK(wndPopup and wndPopup:IsShown(), "Gruppen-Popup offen")
  local arRows = wndPopup:FindChild("List"):GetChildren()
  CHECK(#arRows == 3, "Popup zeigt die 3 Bez-Eintraege (" .. #arRows .. ")")
  CHECK(arRows[1]:FindChild("Btn"):GetText() == "BezLFG", "sortiert: BezLFG zuerst")
  CLICK(arRows[2]:FindChild("Btn"))
  CHECK(nMeter == 1, "Klick auf BezMeter loest dessen Event aus")
  CHECK(not wndPopup:IsValid(), "Popup nach dem Klick zu")

  -- Suche im Menue findet versteckte Eintraege
  iml.wndList:FindChild("SearchEditBox"):SetText("meter")
  iml:FullListRedraw()
  CHECK(Has(ListNames(), "BezMeter"), "Suche zeigt BezMeter trotz Gruppe")
  iml.wndList:FindChild("SearchEditBox"):SetText("")
  iml:FullListRedraw()
  CHECK(not Has(ListNames(), "BezMeter"), "nach der Suche wieder gruppiert")

  -- Suite-Eintrag: Module + Optionen
  FIRE(iml.tMenuData["BezSuite"][1])
  arRows = BezSuite.wndPopup:FindChild("List"):GetChildren()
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
  SLASHCMD("bs", "aus itemadd")
  CHECK(not Mod.bEnabled, "/bs aus itemadd schaltet aus")
  CHECK(not wndOld:IsValid(), "Fenster des Moduls zerstoert")
  CHECK(RUNNINGTIMERS(Mod) == 0, "Timer des Moduls gestoppt")
  SLASHCMD("bia", "")
  CHECK(string.find(LASTPRINT(), "ausgeschaltet") ~= nil, "/bia meldet: Modul aus")
  tAcc = Suite:OnSave(ACC)
  CHECK(tAcc.tEnabled.ItemAdd == false, "Aus-Zustand wird gespeichert")
  CHECK(tAcc.tModules.ItemAdd and tAcc.tModules.ItemAdd.bBang == true, "Einstellungen bleiben erhalten, obwohl das Modul aus ist")
  FIRE(iml.tMenuData["BezSuite"][1])
  CHECK(#BezSuite.wndPopup:FindChild("List"):GetChildren() == 2, "ausgeschaltetes Modul fehlt im Suite-Menue")
  BezSuite.wndPopup:Close()

  -- Optionsfenster
  SLASHCMD("bs", "")
  local wndOpt = BezSuite.wndOptions
  CHECK(wndOpt:IsShown(), "/bs oeffnet die Optionen")
  local wndRow = wndOpt:FindChild("ModuleList"):GetChildren()[1]
  CHECK(wndRow:FindChild("Check"):GetText() == "Items holen" and not wndRow:FindChild("Check"):IsChecked(), "Modulzeile: Name, Haken aus")
  CHECK(wndRow:FindChild("Status"):GetText() == "aus", "Zustand 'aus'")
  TOGGLE(wndRow:FindChild("Check"), true)
  CHECK(Mod.bEnabled and Mod.wndMain and Mod.wndMain:IsValid(), "Haken setzen schaltet das Modul wieder ein (neues Fenster)")
  CHECK(Mod.bBang == true, "Einstellung nach dem Wiedereinschalten noch da")
  CHECK(wndOpt:FindChild("MenuStatus"):GetText() == BezSuite.L.menuActive, "Optionen: Gruppieren aktiv")
  local arGroupRows = wndOpt:FindChild("GroupList"):GetChildren()
  CHECK(#arGroupRows == 3, "drei Vorgabe-Gruppen")
  CHECK(arGroupRows[1]:FindChild("Count"):GetText() == "3 Einträge", "Zaehler Bez: " .. arGroupRows[1]:FindChild("Count"):GetText())

  -- Gruppe umbenennen, Praefix aendern, Gruppieren abschalten
  TYPE(arGroupRows[1]:FindChild("Name"), "Bez-Addons")
  ar = ListNames()
  CHECK(Has(ar, "Bez-Addons …") and not Has(ar, "Bez …"), "Umbenennen ersetzt den Gruppeneintrag")
  TYPE(arGroupRows[2]:FindChild("Prefix"), "C")      -- ForgeUI-Gruppe greift jetzt auf "Catalog"... nur 1
  CHECK(Has(ListNames(), "Catalog"), "Gruppe mit einem Treffer bleibt aufgeloest")
  TOGGLE(wndOpt:FindChild("GroupCheck"), false)
  ar = ListNames()
  CHECK(Has(ar, "BezMeter") and Has(ar, "BezLFG") and not Has(ar, "Bez-Addons …"), "Gruppieren aus: alles wieder einzeln")
  TOGGLE(wndOpt:FindChild("GroupCheck"), true)
  CHECK(not Has(ListNames(), "BezMeter"), "Gruppieren an: wieder gruppiert")
  CLICK(wndOpt:FindChild("BtnResetGroups"))
  CHECK(Has(ListNames(), "Bez …"), "Vorgabe wiederhergestellt")
  CLICK(wndOpt:FindChild("BtnAddGroup"))
  CHECK(#wndOpt:FindChild("GroupList"):GetChildren() == 4, "Gruppe hinzugefuegt")
  CLICK(wndOpt:FindChild("GroupList"):GetChildren()[4]:FindChild("BtnDelete"))
  CHECK(#BezSuite:GetGroups() == 3, "Gruppe entfernt")

  -- Speichern und in eine "neue Sitzung" laden
  local tSaveAcc = Suite:OnSave(ACC)
  local tSaveChar = Suite:OnSave(CHAR)
  CHECK(tSaveAcc.tSettings.bGroupMenu == true and #tSaveAcc.tSettings.arGroups == 3, "Menue-Einstellungen gespeichert")
  CHECK(tSaveChar.tEnabled == nil, "Charakter-Ebene speichert keine Konto-Einstellungen")
  SAVED_ACC = tSaveAcc

  -- Haken faellt bei einem Fehler sauber zurueck
  local fnHide = BezSuite.MenuHideMembers
  BezSuite.MenuHideMembers = function() error("Test") end
  iml:FullListRedraw()
  BezSuite.MenuHideMembers = fnHide
  CHECK(BezSuite.imlHooked == nil and rawget(iml, "FullListRedraw") == nil, "Fehler im Haken: Original-Methode wieder aktiv")
  CHECK(BezSuite:MenuState() == "unavailable", "Optionen melden: nicht verfuegbar")

  -- Fremde Einstellungen beim Laden
  Restore(Suite, ACC, { nVersion = 1, tEnabled = { ItemAdd = false }, tModules = { ItemAdd = { bBang = false } } })
  CHECK(not Mod.bEnabled and Mod.bBang == false, "OnRestore nach dem Start schaltet aus und setzt Daten")
  Restore(Suite, ACC, { nVersion = 99 })
  CHECK(not Mod.bEnabled, "unbekannte Speicherversion wird ignoriert")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "replaced" then
  local nNew = 0
  SPY = { OnNew = function(_, strKey) if strKey == "BezSuite" then nNew = nNew + 1 end end }
  Apollo.RegisterEventHandler("InterfaceMenuList_NewAddOn", "OnNew", SPY)
  Startup()
  CHECK(BezSuite.imlHooked == nil, "kein Interface-Menue zum Umhaengen")
  CHECK(nNew >= 1, "eigener Eintrag wird trotzdem gemeldet (fuer ein Ersatz-Menue)")
  CHECK(Mod.bEnabled, "Module laufen auch ohne Interface-Menue")
  SLASHCMD("bs", "")
  CHECK(BezSuite.wndOptions:FindChild("MenuStatus"):GetText() == BezSuite.L.menuUnavailable, "Optionen erklaeren, warum nicht gruppiert wird")
  CHECK(BezSuite.wndOptions:FindChild("GroupCheck").enabled == false, "Haken 'gruppieren' gesperrt")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "legacy" then
  Startup()
  CHECK(not Mod.bEnabled, "altes BezItemAdd laeuft: Modul bleibt aus")
  CHECK(BezSuite:Status(Mod) == "legacy", "Zustand: altes Addon installiert")
  CHECK(string.find(PRINTED[1] or "", "BezItemAdd") ~= nil, "Hinweis im Chat nennt das alte Addon")
  CHECK(SLASH["bia"] ~= nil, "/bia bleibt registriert")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "bridge" then
  Startup()
  CHECK(Mod.bEnabled, "Bruecke zaehlt nicht als altes Addon: Modul an")
  -- Client ruft OnRestore: erst die Bruecke (alte Daten), dann die Suite (noch leer)
  local Bridge = Apollo.GetAddon("BezItemAdd")
  Restore(Bridge, ACC, { bBang = true })
  CHECK(Mod.bBang == true, "alte Einstellung uebernommen")
  Restore(Suite, ACC, { nVersion = 1, tEnabled = {}, tModules = {} })
  CHECK(Mod.bBang == true, "spaeteres leeres Suite-OnRestore loescht die Uebernahme nicht")
  CHECK(Suite:OnSave(ACC).tModules.ItemAdd.bBang == true, "Uebernahme landet in der Suite-Speicherdatei")
  -- umgekehrte Reihenfolge mit vorhandenen Suite-Daten: Suite gewinnt
  Restore(Suite, ACC, { nVersion = 1, tModules = { ItemAdd = { bBang = false } } })
  CHECK(BezSuite:ImportLegacy("BezItemAdd", ACC, { bBang = true }) == false and Mod.bBang == false, "vorhandene Suite-Daten gewinnen")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "late" then
  Startup()
  CHECK(BezSuite.imlHooked == nil, "Interface-Menue noch nicht geladen")
  LOAD_LATE_IML()
  local iml = Apollo.GetAddon("InterfaceMenuList")
  CURRENT_ROOT = "InterfaceMenuList"
  iml:OnLoad()
  FLUSHDOCS()        -- feuert InterfaceMenuListHasLoaded
  CHECK(BezSuite.imlHooked == iml, "Haken sitzt nach InterfaceMenuListHasLoaded")
  CHECK(iml.tMenuData["BezSuite"] ~= nil, "Suite-Eintrag nachgemeldet")
  AddMenuEntry("BezA", "A"); AddMenuEntry("BezB", "B")
  CHECK(Has(ListNames(), "Bez …") and not Has(ListNames(), "BezA"), "Gruppe auch bei spaetem Menue")

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "template" then
  Startup()
  local T = BezSuite.tModules.Template
  CHECK(T and not T.bEnabled, "Vorlage geladen, per Vorgabe aus")
  SLASHCMD("bs", "an vorlage")
  CHECK(T.bEnabled and HANDLERS("TargetUnitChanged") == 1, "an: Event abonniert")
  FIRE("TargetUnitChanged", {}); FIRE("TargetUnitChanged", {})
  SLASHCMD("bstpl")
  CHECK(string.find(LASTPRINT(), "2 Ziele") ~= nil, "Vorlage zaehlt: " .. LASTPRINT())
  SLASHCMD("bs", "aus Template")
  CHECK(HANDLERS("TargetUnitChanged") == 0, "aus: Event abgemeldet")
  CHECK(BezSuite:OnSave(CHAR).tModules.Template.nCount == 2, "Zaehler gespeichert, obwohl aus")
  SLASHCMD("bs", "liste")
  CHECK(string.find(LASTPRINT(), "Template %(aus%)") ~= nil, "/bs liste: " .. LASTPRINT())

-----------------------------------------------------------------------------------------------
elseif SCENARIO == "groupdots" or SCENARIO == "groupdots-bridge" then
  local mm = MAKE_MINIMAP()
  Startup()
  local D = BezSuite.tModules.GroupDots
  CHECK(D.bEnabled, "GroupDots an")
  CHECK(SPRITES == 1, "Sprite-Datei einmal geladen")
  CHECK(rawget(mm, "HandleUnitCreated") ~= nil and rawget(mm, "DrawGroupMember") ~= nil, "beide Haken auf der MiniMap-Instanz")
  if SCENARIO == "groupdots-bridge" then
    Restore(Apollo.GetAddon("BezGroupDots"), ACC, { nVersion = 3, bEnabled = true, strSize = "medium", tColors = { [3] = "123456" } })
    CHECK(D.tSettings.strSize == "medium" and D.tSettings.tColors[3] == "123456", "Bruecke: Groesse und Farbe uebernommen")
    CHECK(BezSuite:OnSave(ACC).tModules.GroupDots.tColors[3] == "123456", "uebernommene Farbe in der Suite gespeichert")
  else
    GROUP = { MEMBER(1), MEMBER(3) }
    mm:HandleUnitCreated(GROUP[2])
    local d = mm.drawn[#mm.drawn]
    CHECK(d.icon == "BezSuiteDots:Dot" and d.color.b == 1 and d.info.bFixedSizeSmall == true, "Esper als blauer kleiner Punkt")
    CHECK(mm.tMinimapMarkerInfo.GroupMember.strIcon == "smiley" and mm.tMinimapMarkerInfo.GroupMember.bFixedSizeLarge == true, "Marker danach zurueckgesetzt")
    SLASHCMD("bezdots", "color esper 00ff00")
    mm:HandleUnitCreated(GROUP[2])
    CHECK(mm.drawn[#mm.drawn].color.g == 1 and mm.drawn[#mm.drawn].color.b == 0, "/bezdots color wirkt")
    SLASHCMD("bezdots", "")
    CHECK(D.wndMain and D.wndMain:IsShown(), "/bezdots oeffnet das Fenster")
    CHECK(#D.wndMain:FindChild("ClassList"):GetChildren() == 6, "sechs Klassenzeilen")
    local wnd = D.wndMain
    SLASHCMD("bs", "aus gruppenpunkte")
    CHECK(not D.bEnabled, "Modul aus")
    CHECK(rawget(mm, "HandleUnitCreated") == nil and rawget(mm, "DrawGroupMember") == nil, "Haken entfernt, Original-Methoden wieder aktiv")
    CHECK(not wnd:IsValid(), "Fenster zerstoert")
    CHECK(mm.drawn[#mm.drawn].icon == "smiley", "beim Ausschalten mit normalen Icons neu gezeichnet")
    CHECK(BezSuite:OnSave(ACC).tModules.GroupDots.tColors[3] == "00FF00", "Farbe bleibt gespeichert")
    -- ein anderes Addon haengt sich NACH uns ein: beim Ausschalten bleibt die Kette, unser Teil reicht durch
    SLASHCMD("bs", "an gruppenpunkte")
    local fnOurs = rawget(mm, "HandleUnitCreated")
    mm.HandleUnitCreated = function(tSelf, ...) return fnOurs(tSelf, ...) end
    SLASHCMD("bs", "aus gruppenpunkte")
    CHECK(rawget(mm, "HandleUnitCreated") ~= nil, "fremder Haken obenauf bleibt erhalten")
    mm:HandleUnitCreated(GROUP[2])
    CHECK(mm.drawn[#mm.drawn].icon == "smiley", "unser Haken reicht im Aus-Zustand nur durch")
  end
end
