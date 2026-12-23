# Eldan Archive

**Deutsch** · [English](README.en.md) · [Français](README.fr.md)

WildStar-Addon (Client 16042, API 16), das alles Wissenswerte über Nexus in einem Fenster bündelt: Gegenstände, Fähigkeiten, Kreaturen, Zonenkarten und Lore.

Das Addon nutzt ausschließlich die Original-Grafiken und -Icons des WildStar-Clients und ist auf Deutsch, Englisch und Französisch verfügbar (Sprache wird automatisch erkannt).

![Vorschau der Gegenstands-Datenbank von Eldan Archive (Deutsch)](docs/preview.de.png)

*Vorschau, gezeichnet aus dem Fensteraufbau und den Farben des Addons (kein Screenshot); die Gegenstands-Datenbank mit Beispielzeilen, die 3D-Vorschau ist eine Platzhalterfläche.*

## Funktionen

| Bereich | Inhalt |
|---|---|
| **Gegenstands-Datenbank** | Alle Gegenstände des Clients, nach Kategorie, mit Suche (Name oder ID), Qualitätsfarben, Tooltip beim Überfahren und 3D-Vorschau am eigenen Charakter. Umschalt-Klick postet einen Link in den Chat. GMs auf Bezgelor wählen eine Anzahl und holen den Gegenstand mit „Holen“ (/c item add). |
| **Kreaturen-Betrachter** | 3D-Modelle von Einheiten in der Nähe, von Kreaturen aus dem Galaktischen Archiv oder per beliebiger Kreatur-ID; aktuelles Ziel anzeigen, drehen, Verlauf. |
| **Nexus-Kartograph** | Jede Zonenkarte, zentriert und eingepasst; Sprung zur aktuellen Zone. |
| **Fähigkeiten-Datenbank** | Alle Fähigkeiten nach Klasse, mit Suche, Details (Zauberzeit, Abklingzeit, Reichweite, Kosten, Beschreibung) und Spiel-Tooltip. |
| **Nexus-Lore** | Datenwürfel, Journale und Geschichten je Zone, mit Fortschritt, Texten und Sprachwiedergabe. |

Hinweis: Lore- und Archivinhalte zeigt der Client nur so weit an, wie dein Charakter sie freigeschaltet hat.

## Installation

1. Neuestes Release unter [Releases](../../releases) herunterladen.
2. ZIP entpacken nach `%APPDATA%\NCSOFT\WildStar\Addons\` – der Ordner muss `EldanArchive` heißen.
3. Spiel starten oder `/reloadui` eingeben.

## Bedienung

- Öffnen über das Interface-Menü oder mit `/eldan` bzw. `/ea`.
- Auf der Startseite einen Bereich wählen, mit **<** zurück zur Übersicht.
- Den Datenwürfel auf der Startseite kannst du mit gedrückter linker Maustaste drehen.
- **Sprache:** Standard ist die Client-Sprache (Deutsch, Englisch, Französisch). Umschalten über den Sprach-Knopf oben im Fenster (Auto → DE → EN → FR) oder mit `/eldan lang auto|de|en|fr`. Die Wahl wird gespeichert; vollständig übernommen wird sie nach `/reloadui`.

## Dateien

| Datei | Zweck |
|---|---|
| `toc.xml` | Addon-Beschreibung |
| `Locale.lua` | Texte (de/en/fr) und Spracherkennung und -einstellung |
| `Core.lua` | Hauptfenster, Startseite, Panel-Verwaltung |
| `Explorer.lua` | Generisches Listen-/Detail-Panel und die Bereiche Fähigkeiten, Lore, Kreaturen, Karten |
| `Items.lua` | Gegenstands-Datenbank |
| `Forms.xml` | Fensterlayouts |

## Lizenz

[MIT](LICENSE) © voxan-dev

Inspiriert vom früheren Addon „Galaxy Library“; Eldan Archive ist eine eigenständige Neuentwicklung ohne dessen Code.
