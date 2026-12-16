# BezSuite

Mehrere Werkzeuge als **ein** Addon. WildStar zeigt jeden Addon-Ordner (jede `toc.xml`) als eigenen
Eintrag im Addons-Fenster, und die meisten Addons bringen einen eigenen Eintrag im Interface-Menü mit.
Eine Suite aus kleinen Addons macht beide Listen voll. BezSuite bündelt ihre Werkzeuge stattdessen
als Module eines einzigen Addons.

## Was es gibt

- **Ein Eintrag** unter Esc → Addons und ein Knopf unter Esc → Konfigurieren.
- **Module**, die man in einem Optionsfenster (`/bs`) oder mit `/bs an|aus <Modul>` schaltet.
  Ein ausgeschaltetes Modul hat keine Events, Timer oder Fenster.
- **Ein Eintrag im Interface-Menü** „BezSuite“ mit kleinem Menü für die Module und die Optionen.
- **Gruppieren im Interface-Menü:** Einträge anderer Addons mit gleichem Präfix (Vorgabe: `Bez`,
  `ForgeUI`, `Candy`) werden zu einem Eintrag mit kleinem Menü. Die Suche im Menü findet weiterhin
  jeden Eintrag, Anpinnen geht wie vorher. Die Gruppen lassen sich in den Optionen ändern.

Module in 0.2.0:

| Modul | Früher | Befehl |
|---|---|---|
| ItemAdd | BezItemAdd 1.0.0 | `/bia`, `/itemadd` |
| GroupDots (Gruppenpunkte) | BezGroupDots 1.3.1 | `/bezdots` |

## Umstieg von BezGroupDots

BezGroupDots auf 2.0.0 aktualisieren (zeichnet nichts mehr) und BezSuite installieren. Nach einmal
Einloggen sind Größe und Farben in der Suite; dann den Ordner `BezGroupDots` löschen. Bis dahin erinnert
der Chat daran.

## Was der Client nicht zulässt

Das Addons-Fenster gehört zum geschützten Addon `ProtectedAddons/Options`. Kein Addon kann es
ersetzen oder ändern, und die Funktionen dahinter (`GetAddons`, `SetAddonLoadCondition`) gibt es für
normale Addons nicht. Dort bleibt es bei einem Eintrag je `toc.xml`; deshalb wohnen die Module in einem Addon.

Ersetzt ein anderes Addon das Interface-Menü (ForgeUI, CandyUI), geht das Gruppieren nicht. BezSuite
behält dann ihren einen Eintrag und sagt das in den Optionen.

## Aufbau

| Datei | Inhalt |
|---|---|
| `Core.lua` | Kern: Module anmelden, ein-/ausschalten, Speichern je Ebene, Slash-Befehle, Übernahme alter Einstellungen |
| `Menu.lua` | Popup-Menü und der Haken ins Interface-Menü (`FullListRedraw`) |
| `Options.lua` | Optionsfenster |
| `Modules/*.lua` | die Module |
| `docs/ModuleTemplate.lua` | Vorlage mit Vergleich Einzel-Addon ↔ Modul |
| `docs/MIGRATION.de.md` | welche Addons umziehen und wie, Speicherdaten, Launcher |
| `tools/` | Smoke-Test ohne Spiel |

Im Spiel noch ungetestet.
