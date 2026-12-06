# BezGroupDots

Zeigt Gruppen- und Raidmitglieder auf der **Minimap** als Punkte in ihrer Klassenfarbe statt als Smiley-Icons. Für den finalen WildStar-Client (API 16), z. B. auf Bezgelor.

| Klasse | Farbe |
|---|---|
| Krieger | Rot |
| Techniker | Orange |
| Esper | Blau |
| Sanitäter | Gelb |
| Meuchler | Lila |
| Arkanschütze | Grün |

Die Farben stehen oben in `BezGroupDots.lua` (`ktClassColors`) und lassen sich dort ändern.

## Installation

Den Ordner `BezGroupDots` nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren. Der Ordner muss genau so heißen, sonst findet das Spiel die Punkt-Grafik nicht.

## Befehle

- `/bezdots` zeigt Status und Hilfe
- `/bezdots on` / `/bezdots off` schaltet zwischen Punkten und den normalen Icons um
- `/bezdots small` / `medium` / `normal` ändert die Punktgröße (Standard: `small`; `normal` skaliert mit dem Zoom und wird sehr groß)
- `/bezdots refresh` zeichnet die Gruppe neu

## Wie es funktioniert

Das Addon ersetzt die Minimap nicht. Es hängt sich an zwei Funktionen des Carbine-Addons `MiniMap` (`DrawGroupMember` und `HandleUnitCreated`) und tauscht nur für den Moment des Zeichnens das Gruppenmitglied-Icon gegen einen eingefärbten Punkt. Tooltips, Namen, Filter und Randpfeile bleiben original; der Randpfeil bekommt ebenfalls die Klassenfarbe. Die Punkte werden über Questgebieten und anderen Overlays gezeichnet. Ersetzt ein anderes Addon die Minimap, wirkt BezGroupDots dort nicht.
