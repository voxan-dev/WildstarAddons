# NexVendorSearch – Händlersuche für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Ergänzt das Standard-Händlerfenster des WildStar-Clients **Build 16042** (Bezgelor) um ein
Suchfeld. Das Standard-Addon Vendor bleibt unverändert.

![Vorschau von NexVendorSearch](preview.de.png)

*Vorschau aus Fenster-Layout und Farben des Addons mit ausgedachten Einträgen gezeichnet. Im Spiel nutzt es die Schriften, Grafiken und Item-Icons des Clients.*

## Funktionen

- Suchfeld über dem Händlerfenster, erscheint automatisch beim Ansprechen eines Händlers
- Filtert die Händlerliste **direkt** beim Tippen: Name, Gegenstandstyp oder Kategorie
  (z. B. `trank`, `schwert`, `waffe`); mehrere Wörter müssen alle passen
- „Nur nutzbare“: blendet Gegenstände aus, deren Voraussetzungen du nicht erfüllst
- Wird die Händlerliste nicht erkannt, erscheinen die Treffer in einer eigenen Liste neben dem
  Händlerfenster mit Symbol, Qualitätsfarbe, Preis, Stapelgröße, Vorrat, Gegenstands-Tooltip und
  **Kaufen**-Button (Shift: 5-mal kaufen)
- Esc im Suchfeld oder der ✕-Button leert die Suche
- Sprachen: Deutsch, Englisch, Französisch

## Installation

1. `NexVendorSearch-<version>.zip` unter [Releases](../../../releases) laden.
2. Nach `%APPDATA%\NCSOFT\WildStar\Addons\` entpacken → `...\Addons\NexVendorSearch\toc.xml`.
3. Client starten; ggf. „Veraltete Addons laden“ anhaken.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/nvs list on` / `off` | Eigene Liste immer zeigen / nur als Rückfall |
| `/nvs lang de\|en\|fr\|auto` | Sprache festlegen |
| `/nvs debug` | Gefundene Händlerfenster auflisten (für Fehlermeldungen) |

## Funktionsweise

Die Feldnamen im Standard-`Vendor.lua` sind nicht dokumentiert, daher sucht NexVendorSearch
über Eigenschaften: Das Händlerfenster ist das größte sichtbare Hauptfenster des Vendor-Addons;
Listenzeilen sind Fenster, deren Daten ein Händlerangebot (Tabelle mit `idUnique`) oder ein Item
sind. Nicht passende Zeilen werden ausgeblendet und die Liste neu angeordnet; wieder eingeblendet
werden nur Zeilen, die NexVendorSearch selbst versteckt hat. Werden keine Zeilen erkannt, öffnet
sich beim Tippen automatisch die eigene Liste.

## Grenzen

- Im Client noch ungetestet. Greift der Direktfilter nicht, zeigt die Leiste „Händlerliste nicht
  erkannt“ und die eigene Liste übernimmt.
- Reiter Verkaufen/Rückkauf werden nur gefiltert, wenn ihre Zeilen ein Item als Daten tragen.
- Gruppiert der Händler Waren unter Überschriften, können innerhalb einer Gruppe Lücken bleiben.

## Lizenz

[MIT](../LICENSE). WildStar ist eine Marke von NCSOFT. Dieses Projekt steht in keiner Verbindung zu NCSOFT.
