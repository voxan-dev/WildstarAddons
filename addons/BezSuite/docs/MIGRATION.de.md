# Einzel-Addons in die BezSuite umziehen

Stand: 0.2.0. Umgezogen sind BezItemAdd (Modul `ItemAdd`) und BezGroupDots (Modul `GroupDots`, Brücke BezGroupDots 2.0.0).

## Was der Client zulässt

| Ort | Gruppieren möglich? | Warum |
|---|---|---|
| Addons-Fenster (Esc → Addons) | **Nein** | Gehört zum geschützten Addon `ProtectedAddons/Options`, lässt sich nicht ersetzen. Die Funktionen dahinter (`GetAddons`, `SetAddonLoadCondition`) gibt es im normalen Addon-Umfeld nicht (fehlen im `_G`-Abzug und in der API-16-Referenz). Die toc kennt kein Feld zum Ausblenden. Ein Eintrag je toc.xml. |
| Knopf unter Esc → Konfigurieren | Ja, durch Bündeln | Ein Knopf je `Apollo.RegisterAddon(self, true, ...)`. Die Suite meldet sich einmal an. |
| Interface-Menü (unten links) | **Ja** | Normales Addon `InterfaceMenuList`. Die Suite hängt sich per `Apollo.GetAddon` an `FullListRedraw()` und fasst Einträge mit gleichem Präfix zu einem Gruppeneintrag zusammen. Geht nicht, wenn ein anderes Addon das Menü ersetzt (ForgeUI, CandyUI). |
| Launcher | Schon vorhanden | Ein Manifest-Eintrag darf mehrere Ordner haben (`folders`), so sind ForgeUI und CandyUI schon je ein Eintrag. |

Deshalb: Eigene Addons werden Module **einer** toc (Lösung 1). Für fremde Suiten bleibt nur das Gruppieren im Interface-Menü (Lösung 4, eingebaut in die Suite).

## Welche Addons in die Suite gehören

| Addon | Empfehlung | Was beim Umzug zu tun ist |
|---|---|---|
| BezItemAdd | **erledigt** (`ItemAdd`) | Speicherformat gleich geblieben, keine Umwandlung nötig. |
| BezMeter | Suite | Zwei Fenster und Timer in `OnEnable` anlegen. Charakter-Speicher (Fensterlage) bleibt gleich. `/bm`. |
| BezCombatLog | Suite | Konto-Speicher (Log). `/bcl`. Größe der Speicherdaten prüfen (alles landet in einer Datei der Suite). |
| BezOptions | Suite | Liest nur Carbine-Addons aus (`GetAddon("Interface")`, `"Nameplates"`), keine Haken. `/bo`. |
| BezGroupDots | **erledigt** (`GroupDots`) | Haken an der Minikarte werden in `OnEnable` gesetzt und in `OnDisable` gelöst (nur wenn noch unser Haken obenauf liegt). Speicherformat gleich, Brücke 2.0.0 im Ordner `addons/BezGroupDots`. |
| BezWho, BezVendorSearch | Suite | Wie GroupDots: was am Händlerfenster hängt, in `OnDisable` abbauen. |
| BezLogger | **vorerst einzeln** | Datacube (`#/logs`) liest die Speicherdatei des Addons. In der Suite heißt sie `BezSuite_0_Acct.xml` und enthält auch die Daten der anderen Module. Erst den Parser in `web/src/lib/wslog.js` so anpassen, dass er nur Zeilen unter `tModules.Logger` nimmt, dann umziehen. |
| BezCatalog | einzeln | GPL-3.0 (Grundlage von Zhevron), die Suite ist MIT. Dazu 5 MB Bilder. |
| BezLFG, EldanArchive | einzeln | Eigene Repos bzw. große Datenmengen; eigenständige Funktionen. |

Bis alles umgezogen ist, fasst die Menü-Gruppe „Bez“ die noch einzelnen Bez-Addons im Interface-Menü zusammen.

## Ein Addon zum Modul machen

Vorlage: `docs/ModuleTemplate.lua`, echtes Beispiel: `Modules/ItemAdd.lua` (Kopfkommentar listet jede Änderung gegenüber BezItemAdd).

1. Lua nach `Modules/<Name>.lua`, XML nach `Modules/<Name>.xml`, beides in `toc.xml` eintragen.
2. Klasse und `Apollo.RegisterAddon` ersetzen durch `local M = BezSuite:NewModule("<Name>", { ... })`.
3. Alles aus `OnLoad`/`OnDocLoaded`, was Events, Timer oder Fenster anlegt, nach `M:OnEnable()`. Dabei die Hilfen nehmen: `self:RegisterEvent`, `self:CreateTimer`, `self:LoadForm`. Die räumt der Kern beim Ausschalten ab.
4. Haken in fremde Addons (wie bei BezGroupDots) in `OnEnable` setzen und in `OnDisable` lösen.
5. Slash-Befehle in `arSlash`, Menüeintrag in `tMenu`.
6. `strLegacyAddon = "<alter toc-Name>"` setzen: Solange das alte Addon noch installiert ist, bleibt das Modul aus und der Chat sagt, was zu tun ist. So laufen nie zwei Meter gleichzeitig.
7. Formularnamen eindeutig machen (alle Module teilen sich nichts, aber gleiche Namen erschweren die Fehlersuche).
8. Smoke-Test: `python3 tools/smoke_test.py`, Szenario für das neue Modul in `tools/smoke_play.lua` ergänzen.

## Gespeicherte Einstellungen

Der Client legt Speicherdaten nach dem toc-Namen ab (`AddonSaveData\<Konto>\BezMeter_0_Acct.xml` usw.). Ein Addon kommt nur an seine eigene Datei. Die Suite kann die Datei von BezMeter also nicht selbst lesen. Zwei Wege:

**A. Brücken-Version (eingebaut und getestet).** Die letzte Version des alten Addons wird eine Brücke: gleicher toc-Name, kein Fenster, nur `OnRestore`, das die alten Daten an die Suite weiterreicht. Nach einem Einloggen sind die Einstellungen in der Suite, und der Ordner kann weg.

```lua
-- BezMeter/BezMeter.lua als Brücke (toc bleibt Name="BezMeter", Version z. B. 1.1.0)
local Bridge = { bBezSuiteBridge = true }      -- die Suite erkennt daran: kein echtes Altaddon
function Bridge:OnLoad() end
function Bridge:OnSave(eLevel) return self.tKeep and self.tKeep[eLevel] end   -- nichts verlieren, falls die Suite fehlt
function Bridge:OnRestore(eLevel, tData)
	self.tKeep = self.tKeep or {}
	self.tKeep[eLevel] = tData
	local suite = Apollo.GetAddon("BezSuite")
	if suite and suite.ImportLegacy then suite:ImportLegacy("BezMeter", eLevel, tData) end
end
Apollo.RegisterAddon(Bridge, false, "", {})
```

Regeln im Kern: Hat die Suite für das Modul schon eigene Daten, gewinnen diese (nichts wird doppelt übernommen). Hatte das alte Addon ein anderes Format, wandelt `M:ImportLegacy(eLevel, tAlt)` um. Die Reihenfolge, in der der Client `OnRestore` von Brücke und Suite aufruft, ist egal (beide Fälle im Smoke-Test).

**B. Umwandlung im Launcher (später, optional).** Der Launcher hat Dateizugriff und könnte beim Installieren der Suite die alten Speicherdateien in `BezSuite_0_*.xml` einbauen. Spart den Zwischenschritt, braucht aber einen Leser/Schreiber für das Speicherformat des Clients im Launcher. Erst sinnvoll, wenn mehrere Addons umziehen.

## Launcher und Manifest

`manifest.json` im Root und `addons/manifest.json` müssen gleich bleiben.

1. **Jetzt:** Eintrag `BezSuite` (Ordner `BezSuite`). Alte Einträge bleiben, solange sie keine Brücke sind.
2. **Umzug eines Addons:** Modul in die Suite, Suite-Version erhöhen. Den alten Eintrag auf die Brücken-Version heben, Beschreibung „In BezSuite aufgegangen, nach einmal Einloggen entfernbar“.
3. **Eine Version später:** alten Eintrag aus dem Manifest nehmen. Der Launcher löscht heute keine Ordner von selbst. Vorschlag für den Nexus Launcher: Manifest-Feld `"replaces": ["BezItemAdd", "BezMeter"]` am Suite-Eintrag, der Launcher bietet dann an, diese Ordner zu entfernen. Bis dahin sagt die Suite im Chat, welcher Ordner weg kann.

Die Speicherdateien der alten Addons bleiben liegen. Sie stören nicht, der Client lädt sie nur für ein Addon dieses Namens.

## Grenzen

- Ein ausgeschaltetes Modul ist geladen, aber ruhig: kein Event, kein Timer, kein Fenster. Es kostet nur den Speicher seines Codes (wenige KB).
- Wer die ganze Suite nicht will, schaltet sie im Addons-Fenster aus (ein Eintrag).
- Gruppieren im Interface-Menü greift nicht bei Addons, die das Menü ersetzen. Dann zeigt die Suite nur ihren eigenen Eintrag, und die Optionen sagen das.
- Im Spiel noch ungetestet (nur Smoke-Test mit nachgebauter API). Die Ladereihenfolge des Hakens ist gegen die Original-Lua des Interface-Menüs aus Client 16042 geprüft.
