# NexGroupDots

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

> **Ab 2.0.0 Teil von [NexSuite](../../NexSuite/docs/README.de.md)** (Modul „Gruppenpunkte“, `/nexdots` wie bisher).
> Diese Version zeichnet nichts mehr: Sie reicht nur deine gespeicherten Einstellungen an NexSuite weiter.
> NexSuite installieren, einmal einloggen, dann den Ordner `NexGroupDots` löschen.
> Die Beschreibung unten gilt für das Modul.

Zeigt Gruppen- und Raidmitglieder auf der **Minimap** als Punkte in ihrer Klassenfarbe statt als Smiley-Icons. Für den finalen WildStar-Client (API 16), z. B. auf Bezgelor.

![Vorschau (Deutsch)](preview.de.png)

*Das Bild ist aus den Farben und dem Layout des Addons gezeichnet: Minimap und Punkte sind eine Illustration, der Hinweis darunter ist der Text des Addons.*

| Klasse | Farbe | Hex |
|---|---|---|
| Krieger | Pink | FF4FA3 |
| Techniker | Orange | FF8A00 |
| Esper | Blau | 2F7BFF |
| Sanitäter | Türkis | 2EE6D6 |
| Meuchler | Lila | A64DFF |
| Arkanschütze | Weiß | FFFFFF |

Rot, Gelb und Grün sind absichtlich nicht dabei, weil die Minimap damit feindliche, neutrale und freundliche NPCs zeigt. Eigene Farben stellst du im Fenster `/nexdots` mit einem freien Farbwähler ein (oder per `/nexdots color <Klasse> <RRGGBB>`); sie werden gespeichert.

## Installation

Über NexSuite (Ordner `NexSuite` nach `%APPDATA%\NCSOFT\WildStar\Addons\`). Diese Brücken-Version nur so lange behalten, bis du einmal eingeloggt warst.

## Befehle

- `/nexdots` oder der Eintrag "NexGroupDots" im Interface-Menü öffnet das Einstellungsfenster: an/aus, Größe, Klasse anklicken und Farbe im Farbwähler oder als Hex-Wert wählen, "Standardfarbe" setzt zurück
- `/nexdots status` zeigt Status und Hilfe
- `/nexdots on` / `/nexdots off` schaltet zwischen Punkten und den normalen Icons um
- `/nexdots small` / `medium` / `normal` ändert die Punktgröße (Standard: `small`; `normal` skaliert mit dem Zoom und wird sehr groß)
- `/nexdots refresh` zeichnet die Gruppe neu
- `/nexdots colors` zeigt die aktuellen Farben
- `/nexdots color <Klasse> <RRGGBB>` setzt eine eigene Farbe, `/nexdots color <Klasse> reset` stellt den Standard wieder her. Klassen: `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (oder `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`)

## Wie es funktioniert

Das Addon ersetzt die Minimap nicht. Es hängt sich an zwei Funktionen des Carbine-Addons `MiniMap` (`DrawGroupMember` und `HandleUnitCreated`) und tauscht nur für den Moment des Zeichnens das Gruppenmitglied-Icon gegen einen eingefärbten Punkt. Tooltips, Namen, Filter und Randpfeile bleiben original; der Randpfeil bekommt ebenfalls die Klassenfarbe. Die Punkte werden über Questgebieten und anderen Overlays gezeichnet. Ersetzt ein anderes Addon die Minimap, wirkt NexGroupDots dort nicht.

## Sprache

Das Modul gibt es auf Deutsch, Englisch und Französisch und nutzt die **Spracheinstellung der NexSuite** (Standard: Sprache des Clients). Umschalten mit `/ns lang auto|de|en|fr` oder dem Knopf „Sprache“ im NexSuite-Optionsfenster (`/ns`). Auch die Hinweise dieser Brücken-Version erscheinen in dieser Sprache. Klassennamen für `/nexdots color` gehen auf Englisch, Deutsch und Französisch (`guerrier`, `ingenieur`, `toubib`, `rodeur`, `arcanero`).
