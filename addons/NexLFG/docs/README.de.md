# NexLFG – Gruppensuche für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Serverweites Gruppensuche-Addon für den WildStar-Client **Build 16042**, gebaut für den
Server-Emulator Bezgelor. Für Dungeon, Abenteuer oder Raid mit Rolle(n) eintragen; alle Spieler
mit dem Addon sehen den Eintrag und können dich anflüstern oder einladen.

![Vorschau von NexLFG](preview.en.png)

*Vorschau aus Fenster-Layout und Farben des Addons mit ausgedachten Einträgen gezeichnet. Im Spiel nutzt es die Schriften, Grafiken und Item-Icons des Clients.*

## Funktionen

- Inhalt wählen: Dungeons, Abenteuer, Raids, „Egal“ oder „Sonstiges“
- Rollen: Tank, Heiler, DD (mehrere möglich), Veteran, Notiz (max. 60 Zeichen)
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
| `/lfg lang de\|en\|fr\|auto` | Sprache festlegen (pro Account gespeichert) |

Dein Eintrag wird alle 2 Minuten wiederholt und endet nach 1 Stunde automatisch. Einträge
anderer verschwinden 5,5 Minuten nach ihrer letzten Aktualisierung (z. B. nach dem Ausloggen).

## Funktionsweise

Transport ist der Custom-Chatkanal `NexLFG`; seine Zeilen werden im Chatfenster ausgeblendet.
Jeder Client sendet nur seinen **eigenen** Eintrag (Protokoll `#LFG1#`, sprachneutrale Kürzel).
Neue Clients senden eine Sync-Anfrage, Eingetragene antworten mit 1–8 s Zufallsverzögerung.
Höchstens eine Nachricht alle 2 s pro Spieler (Serverlimit: 15 Chatzeilen pro 5 s).

Warum kein ICComm: Bezgelor öffnet nur den ICComm-Kanal `BezgelorFieldKit` und leitet ICComm
nicht zwischen Spielern weiter.

## Grenzen

- Nur Spieler mit dem Addon sehen Einträge.
- Jeder kann mit `/join NexLFG` in den Kanal schreiben.
- Die Liste existiert nur in den Clients: Ist niemand Eingetragenes online, ist sie leer.
- Deutsche und französische Inhalts- und Klassennamen sind Annahmen, noch nicht mit dem Client
  abgeglichen. Korrekturen in `Locale.lua` willkommen.

## Übersetzungen / Mitwirken

Alle Texte stehen in `Locale.lua` (`en`, `de`, `fr`). Issues und Pull Requests willkommen.

## Lizenz

[MIT](../LICENSE). WildStar ist eine Marke von NCSOFT. Dieses Projekt steht in keiner Verbindung zu NCSOFT.
