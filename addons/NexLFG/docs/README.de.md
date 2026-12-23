# NexLFG – Gruppensuche für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Serverweites Gruppensuche-Addon für den WildStar-Client **Build 16042**, gebaut für den
Server-Emulator Bezgelor. Für Dungeon, Abenteuer oder Raid mit Rolle(n) eintragen; alle Spieler
mit dem Addon sehen den Eintrag und können dich anflüstern oder einladen.

![Zahlen im Contentfinder des Spiels](preview-finder.png)

*Im Spiel: wie viele Spieler auf einen Dungeon warten, direkt im Contentfinder, mit Rollen und Wartezeit im Tooltip.*

![Vorschau von NexLFG](preview.de.png)

*Vorschau aus Fenster-Layout und Farben des Addons mit ausgedachten Einträgen gezeichnet. Im Spiel nutzt es die Schriften, Grafiken und Item-Icons des Clients.*

![Der Reiter In der Spielsuche](preview-queue.de.png)

## Funktionen

- Inhalt wählen: Dungeons, Abenteuer, Raids, „Egal“ oder „Sonstiges“
- Rollen: Tank, Heiler, DD (mehrere möglich), Veteran, Notiz (max. 60 Zeichen)
- Reiter **In der Spielsuche**: wie viele Spieler in der Gruppensuche des Spiels warten, je Inhalt, mit
  angebotenen Rollen, noch gesuchten Rollen und längster Wartezeit. Zählt alle, mit oder ohne Addon;
  nur Zahlen, keine Namen
- Dieselben Zahlen im Contentfinder des Spiels, neben jedem Dungeon; Einzelheiten im Tooltip
- Live-Liste aller Einträge des Servers: Name, Stufe, Klasse, Rollen, Inhalt, Notiz, Alter
- Buttons **Flüstern** und **Einladen** pro Eintrag
- Filter „Nur gewählter Inhalt“, manuelles Aktualisieren
- Chat-Hinweis, wenn jemand für denselben Inhalt dazukommt (`/lfg ton an|aus`)
- Sprachen: Deutsch, Englisch, Französisch – folgt der Client-Sprache

## Installation

1. `NexLFG-<version>.zip` unter [Releases](../../../releases) laden (nicht die „Source code“-Zip).
2. Nach `%APPDATA%\NCSOFT\WildStar\Addons\` entpacken, sodass der Pfad
   `...\Addons\NexLFG\toc.xml` lautet.
3. Client starten. Steht das Addon als veraltet in der Liste: „Veraltete Addons laden“ anhaken.

## Bedienung

| Befehl | Wirkung |
|---|---|
| `/lfg` oder `/nexlfg` | Fenster öffnen/schließen (auch im Interface-Menü) |
| `/lfg aus` | Eigenen Eintrag entfernen |
| `/lfg ton an` / `aus` | Chat-Hinweise an/aus |
| `/lfg finder an` / `aus` | Zahlen im Contentfinder an/aus |
| `/lfg lang de\|en\|fr\|auto` | Sprache festlegen (pro Account gespeichert) |

Dein Eintrag wird alle 2 Minuten wiederholt und endet nach 1 Stunde automatisch. Einträge
anderer verschwinden 5,5 Minuten nach ihrer letzten Aktualisierung (z. B. nach dem Ausloggen).

## Funktionsweise

Transport ist der Custom-Chatkanal `NexLFG`; seine Zeilen werden im Chatfenster ausgeblendet.
Jeder Client sendet nur seinen **eigenen** Eintrag (Protokoll `#LFG1#`, sprachneutrale Kürzel).
Neue Clients senden eine Sync-Anfrage, Eingetragene antworten mit 1–8 s Zufallsverzögerung.
Höchstens eine Nachricht alle 2 s pro Spieler (Serverlimit: 15 Chatzeilen pro 5 s).

Die Einträge laufen nicht über ICComm, weil Bezgelor es nicht serverweit zwischen Spielern weiterleitet.

Die Zahlen **In der Spielsuche** kommen vom Server über den ICComm-Kanal `BezgelorLFG`, eine Leitung
nur zwischen diesem Client und dem Server. Das Addon fragt alle 10 Sekunden, solange sein Fenster oder der
Contentfinder offen ist, sonst nie. Wer mehrere Dungeons sucht, zählt in jeder Zeile, in der Summe einmal.
„1 Heiler/DD“ ist ein Spieler, der beides spielen würde; bei „Gesucht“ füllt jeder nur einen Platz.

## Grenzen

- Der Reiter **In der Spielsuche** braucht einen Server, der den Kanal anbietet; sonst steht dort ein Hinweis.
- Expeditionen und Schlachtfelder stehen in jeder Sprache mit ihrem englischen Namen da.
- Nur Spieler mit dem Addon sehen Einträge.
- Jeder kann mit `/join NexLFG` in den Kanal schreiben.
- Die Liste existiert nur in den Clients: Ist niemand Eingetragenes online, ist sie leer.
- Deutsche und französische Inhalts- und Klassennamen sind Annahmen, noch nicht mit dem Client
  abgeglichen. Korrekturen in `Locale.lua` willkommen.

## Übersetzungen / Mitwirken

Alle Texte stehen in `Locale.lua` (`en`, `de`, `fr`). Issues und Pull Requests willkommen.

## Lizenz

[MIT](../LICENSE). WildStar ist eine Marke von NCSOFT. Dieses Projekt steht in keiner Verbindung zu NCSOFT.
