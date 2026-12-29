# NexPlates – Namensplaketten für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Namensplaketten im Stil von Plater für den WildStar-Client **Build 16042** (API 16) auf dem
Bezgelor-Server. Sie bleiben stehen, auch bei vollem Leben und ohne Ziel. Ersetzt das Carbine-Addon
„Nameplates“ (`<ReplaceAddon Name="Nameplates"/>`).

![Vorschau (Deutsch)](preview.de.png)

*Das Bild ist aus den Positionen und Farben des Addons gezeichnet, mit ausgedachten Werten und
Platzhalter-Symbolen. Im Spiel gelten die Schriften und Symbole des Clients.*

> **Noch nicht im Spiel getestet.** Die Logik läuft im Smoke-Test gegen einen nachgebauten Client.

## Funktionen

- **Lebensbalken** mit Prozent, Wert oder beidem, einer blassen Spur, die zeigt, was der letzte
  Treffer gekostet hat, und schmalen Kanten für Schild und Absorb.
- **Alle Debuffs** mit Stapeln und Restzeit. Eigene stehen vorn und haben einen hellen Rand,
  bannbare einen violetten. Was nicht passt, wird als `+N` gezählt. Wahlweise nur eigene oder auch
  Buffs.
- **Panzerband** (Interrupt Armor) unter dem Balken: ein Segment je Unterbrechung, die noch nötig
  ist. Ein durchgehend graues Band heißt immun.
- **Zauberleiste** mit Name und Sekunden. Orange = normal, Rot = unterbrechen, Blau = ausweichen,
  Grau = immun. Ist der Gegner verwundbar, wird die Leiste violett und läuft leer.
- **Bedrohung** als Farbe des Balkens oder des Rahmens: Blau = alles gut, Gelb = wird knapp,
  Orange = Gefahr. Als Tank ist die Bedeutung umgekehrt.
- **Ziel** größer und in Klammern, Raid-Markierungen, Questsymbole, Klassenfarben, Gilde.
- **Je Gruppe von Einheiten**: volle Plakette, nur Name oder aus (feindlich, neutral, Gruppe,
  befreundete Spieler, NPCs, Begleiter, du selbst). Dein aktuelles Ziel hat immer eine volle
  Plakette.
- **Optionen** (`/np`) mit Live-Vorschau, fünf Vorlagen (Klar, Kompakt, Tank, Heiler, Laut) und
  Profilen, die sich alle Charaktere teilen. Jeder Charakter merkt sich seine eigene Wahl.

## Was der Client nicht liefert

- **Bedrohung in Prozent gibt es nur für das aktuelle Ziel.** Für andere Gegner schickt der Server
  keine Liste. Sie bekommen die Farbe danach, wen sie angreifen, aber keine Zahl.
- Bedrohung erscheint in Gruppen. Wer sie allein sehen will, schaltet „Auch ohne Gruppe“ ein.
- Wen man nicht sieht (hinter einer Wand, im Boden), der hat keine Plakette, außer er ist das Ziel.
  Das ändert die Option „Verdeckt (hinter Wänden, im Boden)“.
- Die automatische Rolle nimmt deine Rolle aus der Gruppe. Stimmt sie nicht, stell sie von Hand ein.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/np` oder `/nexplates` | Optionsfenster |
| `/np profile <Name>` | Profil wechseln |
| `/np info` | Zeigt, was der Client über die Plaketten in der Nähe meldet (für Fehlermeldungen) |
| `/np reset` | Aktuelles Profil auf Standard |
| `/np lang [auto\|de\|en\|fr]` | Sprache |

Nicht zusammen mit anderen Nameplate-Addons benutzen (CandyUI_Nameplates, ForgeUI_Nameplates,
SteadyPlates), sonst stehen zwei Plaketten über jeder Einheit.

## Für Entwickler

| Datei | Inhalt |
|---|---|
| `Config.lua` | Eine Zeile je Einstellung. Optionsfenster, Standardwerte und Prüfung der Profile entstehen daraus |
| `Draw.lua` | Zeichnet eine Plakette aus einer einfachen Tabelle, für die Welt und die Vorschau |
| `NexPlates.lua` | Einheiten, Lesen des Spielzustands, Bedrohung, Profile, Befehle |
| `Options.lua` | Optionsfenster und Vorschau |
| `Locale.lua` | Texte in Englisch, Deutsch und Französisch |

```
pip install lupa
python3 tools/smoke_test.py
```
