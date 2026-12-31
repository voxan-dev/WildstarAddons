# NexDots

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Zeigt andere Spieler auf der **Minimap** in ihrer Klassenfarbe statt als Icons. Für den finalen WildStar-Client (API 16), z. B. auf Bezgelor. Früher `NexGroupDots`, dann ein Modul der NexSuite; seit 3.0.0 wieder ein eigenes Addon.

![Vorschau](preview.en.png)

*Illustration aus den Farben und Formen des Addons, kein Screenshot.*

| Wer | Symbol |
|---|---|
| Gruppe und Raid, auch dein Team in Schlachtfeldern und Arenen | Punkt |
| Freunde und Account-Freunde außerhalb der Gruppe | Punkt |
| Gegnerische Spieler (PvP) | Raute |

Umgefärbt werden nur Spieler, die die Minimap ohnehin markiert. NexDots fügt niemanden hinzu: Wem der Client keinen Marker gibt, der bleibt auf der Karte unsichtbar.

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

Den Ordner `NexDots` nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren.

**Umstieg von NexGroupDots oder NexSuite 0.2.0:** Den Ordner `NexGroupDots` löschen und NexSuite auf 0.3.0 oder neuer aktualisieren (oder entfernen). Solange NexSuite installiert ist, übernimmt NexDots beim ersten Einloggen deine alte Größe und deine Farben.

## Befehle

- `/nexdots` oder der Eintrag "NexDots" im Interface-Menü öffnet das Einstellungsfenster: an/aus, Freunde, Gegner, Größe, Sprache, Klasse anklicken und Farbe im Farbwähler oder als Hex-Wert wählen, "Standardfarbe" setzt zurück
- `/nexdots status` zeigt Status und Hilfe
- `/nexdots on` / `/nexdots off` schaltet zwischen Punkten und den normalen Icons um
- `/nexdots friends` / `/nexdots enemies` schaltet Punkte für Freunde / Rauten für Gegner um
- `/nexdots small` / `medium` / `normal` ändert die Punktgröße (Standard: `small`; `normal` skaliert mit dem Zoom und wird sehr groß)
- `/nexdots refresh` zeichnet alle Spieler neu
- `/nexdots colors` zeigt die aktuellen Farben
- `/nexdots color <Klasse> <RRGGBB>` setzt eine eigene Farbe, `/nexdots color <Klasse> reset` stellt den Standard wieder her. Klassen: `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (oder `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`)
- `/nexdots lang auto|de|en|fr` stellt die Sprache ein
- `/nexdots target` zeigt, was der Client über den Spieler im Ziel meldet (Freund, Gruppe, Marker); hilfreich, wenn jemand das falsche Icon hat
- `/nexdots minimap <AddonName>` hängt sich an ein Minimap-Addon mit unbekanntem Namen

## Wie es funktioniert

Das Addon ersetzt die Minimap nicht. Es hängt sich an zwei Funktionen des Minimap-Addons (`DrawGroupMember` und `HandleUnitCreated`) und tauscht nur für den Moment des Zeichnens die Icons der Marker `GroupMember`, `Friend` und `Hostile`. Tooltips, Namen, Filter und Randpfeile bleiben original. Feindliche NPCs behalten ihre roten Punkte, Rivalen ihr Icon. Läuft mit Carbines Minimap, ForgeUI, CandyUI (zeigt Gruppenmitglieder nur in Sichtweite) und GuardMiniMap.

**GuardMiniMap:** wird von selbst erkannt. Ist dort die Option für gegnerische Spieler an, werden angreifbare Spieler zu Rauten in Klassenfarbe; neutrale Spieler behalten das gelbe Symbol. GuardMiniMap zeichnet Gruppenmitglieder in Sichtweite doppelt; mit NexDots ist es ein Punkt pro Spieler.

`python3 tools/smoke_test.py` prüft das Addon ohne Spiel gegen den Zeichen-Code von ForgeUI und CandyUI. GuardMiniMap liegt nicht in diesem Repository; mit dem Pfad zu seiner `GuardMiniMap.lua` als Zusatz wird auch dagegen geprüft.

## Sprache

Deutsch, Englisch und Französisch. Standard ist die Sprache des Clients; umschalten mit dem Knopf im Fenster oder `/nexdots lang`.
