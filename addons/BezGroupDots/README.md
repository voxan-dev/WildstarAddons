# BezGroupDots

> **Ab 2.0.0 Teil von [BezSuite](../BezSuite/README.md)** (Modul „Gruppenpunkte“, `/bezdots` wie bisher).
> Diese Version zeichnet nichts mehr: Sie reicht nur deine gespeicherten Einstellungen an BezSuite weiter.
> BezSuite installieren, einmal einloggen, dann den Ordner `BezGroupDots` löschen.
> Die Beschreibung unten gilt für das Modul.

Zeigt Gruppen- und Raidmitglieder auf der **Minimap** als Punkte in ihrer Klassenfarbe statt als Smiley-Icons. Für den finalen WildStar-Client (API 16), z. B. auf Bezgelor.

| Klasse | Farbe | Hex |
|---|---|---|
| Krieger | Pink | FF4FA3 |
| Techniker | Orange | FF8A00 |
| Esper | Blau | 2F7BFF |
| Sanitäter | Türkis | 2EE6D6 |
| Meuchler | Lila | A64DFF |
| Arkanschütze | Weiß | FFFFFF |

Rot, Gelb und Grün sind absichtlich nicht dabei, weil die Minimap damit feindliche, neutrale und freundliche NPCs zeigt. Eigene Farben stellst du im Fenster `/bezdots` mit einem freien Farbwähler ein (oder per `/bezdots color <Klasse> <RRGGBB>`); sie werden gespeichert.

## Installation

Über BezSuite (Ordner `BezSuite` nach `%APPDATA%\NCSOFT\WildStar\Addons\`). Diese Brücken-Version nur so lange behalten, bis du einmal eingeloggt warst.

## Befehle

- `/bezdots` oder der Eintrag "BezGroupDots" im Interface-Menü öffnet das Einstellungsfenster: an/aus, Größe, Klasse anklicken und Farbe im Farbwähler oder als Hex-Wert wählen, "Standardfarbe" setzt zurück
- `/bezdots status` zeigt Status und Hilfe
- `/bezdots on` / `/bezdots off` schaltet zwischen Punkten und den normalen Icons um
- `/bezdots small` / `medium` / `normal` ändert die Punktgröße (Standard: `small`; `normal` skaliert mit dem Zoom und wird sehr groß)
- `/bezdots refresh` zeichnet die Gruppe neu
- `/bezdots colors` zeigt die aktuellen Farben
- `/bezdots color <Klasse> <RRGGBB>` setzt eine eigene Farbe, `/bezdots color <Klasse> reset` stellt den Standard wieder her. Klassen: `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (oder `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`)

## Wie es funktioniert

Das Addon ersetzt die Minimap nicht. Es hängt sich an zwei Funktionen des Carbine-Addons `MiniMap` (`DrawGroupMember` und `HandleUnitCreated`) und tauscht nur für den Moment des Zeichnens das Gruppenmitglied-Icon gegen einen eingefärbten Punkt. Tooltips, Namen, Filter und Randpfeile bleiben original; der Randpfeil bekommt ebenfalls die Klassenfarbe. Die Punkte werden über Questgebieten und anderen Overlays gezeichnet. Ersetzt ein anderes Addon die Minimap, wirkt BezGroupDots dort nicht.
