# NexMeter – Schadens-, Heil- und Bedrohungsmeter für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Schlichtes, flaches Meter für den WildStar-Client **Build 16042** (API 16) auf dem
Bezgelor-Server: Balken in Klassenfarben, keine schweren Rahmen, Größe und Position frei.

![Vorschau](preview.de.png) ![Grafikansichten](preview-grafik.de.png)

*Vorschauen aus dem Smoke-Test (`tools/smoke_test.py`), gezeichnet nach dem Fensteraufbau des
Addons, mit erfundenen Namen und Zahlen; im Spiel kommen die Client-Schriften dazu.*

## Funktionen

- **Bis zu acht Fenster**, jedes kann jeden Modus zeigen:
  **Schaden, Heilung, Erlittener Schaden, Bedrohung**.
  Am Anfang sind es zwei: Fenster 1 = Meter, Fenster 2 = Bedrohung.
- **Menü** (drei Striche in der Kopfzeile): Fenster für jeden Modus anlegen, Fenster entfernen,
  Grafik oder Liste, Bedrohungsfenster nur im Kampf zeigen, ausgeblendete Fenster zurückholen,
  dieses oder alle Fenster fixieren, Bericht in den Chat, alle Kämpfe löschen.
- **Bericht**: schreibt die Top 5 jedes Fensters in Gruppe, Instanz, Gilde oder Sagen – auch die
  Fähigkeiten eines Spielers oder die Bedrohungsliste, je nachdem, was das Fenster zeigt.
- **Pfeil** links in der Kopfzeile: Modus und Kampf wählen – aktueller Kampf, **Gesamt** oder einer der
  letzten 10 Kämpfe (benannt nach dem Gegner, der den meisten Schaden bekam). Titel und Unterzeile nehmen keine Klicks an, dort lässt sich das Fenster verschieben.
- Je Zeile: Summe, pro Sekunde und Anteil an der Gruppe. Die eigene Zeile ist umrandet.
- **Klick auf eine Zeile**: Aufschlüsselung je Fähigkeit (Anteil, Krit-Quote; Tooltip mit
  Treffern, höchstem Treffer, Überheilung). Rechtsklick: zurück.
- **Grafikansichten** (Knopf in der Kopfzeile; er nennt die Ansicht, die gerade zu sehen ist):
  - **Rennen gegen den Boss** (Schaden): Die Strecke ist das Leben des Hauptgegners, jeder
    Spieler läuft auf einer Bahn; sein Punkt steht dort, wie weit er den Boss allein gebracht
    hat. Die weiße Linie zeigt, wie viel Leben schon weg ist. Unter *Gesamt* zeigt die Strecke
    stattdessen den Anteil am Gruppenschaden.
  - **Zugseil** (Standard für Bedrohung): Der Spieler mit Aggro steht fest bei 100 %, alle
    anderen als Punkte mit Initialen davor; ab 90 % beginnt die rote Zone. Die Punkte gleiten
    zur neuen Stelle statt zu springen. Dein eigener Punkt hat einen weißen Ring.
- **Bedrohung**: die Top 5 der Bedrohungsliste deines Ziels mit echten Werten vom Server
  (Event `TargetThreatListUpdated`). Prozent vom Spieler mit Aggro; ab 90 % wird dein Wert
  rot. Das Bedrohungsfenster erscheint im Kampf und verschwindet danach.
- **Lebensraub** zählt als Heilung, als eigene Zeile in den Fähigkeiten; was über volles
  Leben hinausgeht, ist Überheilung (aus deinem Leben in dem Moment berechnet).
- Begleiter zählen für ihren Besitzer. Schaden = Leben + Schild + absorbiert (ohne
  Überschaden), genau wie auf der Kampflog-Seite von datacube.nexus.
- Alle Fenster mit Position, Größe, Modus und Sperre werden je Charakter gespeichert. Sprachen: Deutsch, Englisch, Französisch – folgt der Client-Sprache, umschaltbar mit `/nm lang`.

## Installation

Ordner `NexMeter` nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren, sodass
`...\Addons\NexMeter\toc.xml` existiert, oder über den NexusLauncher installieren.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/nm` oder `/nexmeter` | Alle Fenster zeigen/verbergen (auch im Interface-Menü) |
| `/nm reset` | Alle aufgezeichneten Kämpfe löschen |
| `/nm lock` | Alle Fenster fixieren/lösen (das Schloss-Symbol fixiert nur das eigene Fenster) |
| `/nm threat` | Bedrohungsfenster zeigen/verbergen (legt eins an, wenn es keins gibt) |
| `/nm fenster [modus]` | Fenster anlegen (Standard: Schaden) |
| `/nm melden [n]` | Die Top n (Standard 5) aus Fenster 1 in den Gruppenchat |
| `/nm modus schaden\|heilung\|erlitten\|bedrohung` | Modus von Fenster 1 setzen |
| `/nm ansicht grafik\|liste` | Grafik oder Liste in Fenster 1 |
| `/nm lang [auto\|de\|en\|fr]` | Sprache anzeigen oder setzen (`auto` = Client-Sprache, je Charakter gespeichert) |

## Grenzen

- Bedrohung gibt es nur für dein **aktuelles Ziel** und nur für die **Top 5** – mehr schickt
  der Server nicht, und nur an Spieler, die den Gegner im Ziel haben.
- Gezählt werden nur du und deine Gruppe; andere Spieler in der Nähe nicht.
- Ein Kampf endet, wenn niemand aus der Gruppe mehr im Kampf ist und 2 Sekunden nichts passiert.

## Test ohne Spiel

```
pip install lupa
python3 tools/smoke_test.py . vorschau.html
```

Spielt einen kurzen Gruppenkampf (Schaden, Begleiter, Heilung, erlittener Schaden,
Bedrohungsliste) gegen eine nachgebaute Client-API, prüft Zahlen und Klicks und schreibt eine
HTML-Vorschau der Fenster.
