# NexSuite

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Mehrere Werkzeuge als **ein** Addon. WildStar zeigt jeden Addon-Ordner (jede `toc.xml`) als eigenen
Eintrag im Addons-Fenster, und die meisten Addons bringen einen eigenen Eintrag im Interface-Menü mit.
Eine Suite aus kleinen Addons macht beide Listen voll. NexSuite bündelt ihre Werkzeuge stattdessen
als Module eines einzigen Addons.

![Vorschau des NexSuite-Optionsfensters (Deutsch)](preview.de.png)

*Vorschau, gezeichnet aus dem Fensteraufbau und den Farben des Addons (kein Screenshot); das Optionsfenster mit Modulliste und Sprachknopf; Stand 0.2.0, damals noch mit dem Modul Gruppenpunkte.*

## Was es gibt

- **Ein Eintrag** unter Esc → Addons und ein Knopf unter Esc → Konfigurieren.
- **Module**, die man in einem Optionsfenster (`/ns`) oder mit `/ns an|aus <Modul>` schaltet.
  Ein ausgeschaltetes Modul hat keine Events, Timer oder Fenster.
- **Ein Eintrag im Interface-Menü** „NexSuite“ mit kleinem Menü für die Module und die Optionen.
- **Gruppieren im Interface-Menü:** Einträge anderer Addons mit gleichem Präfix (Vorgabe: `Nex`,
  `ForgeUI`, `Candy`) werden zu einem Eintrag mit kleinem Menü. Die Suche im Menü findet weiterhin
  jeden Eintrag, Anpinnen geht wie vorher. Die Gruppen lassen sich in den Optionen ändern.

Module in 0.3.0:

| Modul | Früher | Befehl |
|---|---|---|
| ItemAdd | NexItemAdd 1.0.0 | `/bia`, `/itemadd` |

Die Minimap-Punkte (Modul GroupDots in 0.2.0) sind wieder ein eigenes Addon: [NexDots](../../NexDots/docs/README.de.md).
NexDots übernimmt deine alten Einstellungen aus NexSuite.

## Sprache

NexSuite und alle Module (derzeit ItemAdd) gibt es auf Deutsch, Englisch und Französisch. Standard
ist die Sprache des Spiel-Clients. Es gibt **eine** Spracheinstellung für die ganze Suite:

- der Knopf **Sprache** im Optionsfenster (`/ns`) schaltet durch: Auto → Deutsch → English → Français, oder
- `/ns lang auto|de|en|fr` im Chat; `/ns lang` ohne Argument zeigt die aktuelle Sprache.

Die Änderung wirkt sofort (Fenster werden neu beschriftet, kein `/reloadui` nötig) und wird mit den
Konto-Einstellungen gespeichert.

## Was der Client nicht zulässt

Das Addons-Fenster gehört zum geschützten Addon `ProtectedAddons/Options`. Kein Addon kann es
ersetzen oder ändern, und die Funktionen dahinter (`GetAddons`, `SetAddonLoadCondition`) gibt es für
normale Addons nicht. Dort bleibt es bei einem Eintrag je `toc.xml`; deshalb wohnen die Module in einem Addon.

Ersetzt ein anderes Addon das Interface-Menü (ForgeUI, CandyUI), geht das Gruppieren nicht. NexSuite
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

## Befehle

`/ns` Optionen · `/ns liste` · `/ns an <Modul>` · `/ns aus <Modul>` · `/ns lang [auto|de|en|fr]` · `/nexsuite` geht auch.

Im Spiel noch ungetestet.
