# NexWho – Wer ist online, für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Filterbare Liste der Online-Spieler für den WildStar-Client **Build 16042** auf dem
Server-Emulator Bezgelor. Zeigt Stufe, Klasse, Gilde, Status und aktuellen Ort.

![Vorschau von NexWho](preview.de.png)

*Vorschau aus Fenster-Layout und Farben des Addons mit ausgedachten Einträgen gezeichnet. Im Spiel nutzt es die Schriften, Grafiken und Item-Icons des Clients.*

## Funktionen

- **Server scannen**: fragt alle Online-Spieler mit mehreren `/who`-Suchen ab
- **Meine Zone**: `/who` für die aktuelle Zone · **Enter im Namensfeld**: Server nach Namen durchsuchen
- Filter: Name, Stufenbereich, Klasse (mehrere), Gildenname, „Ohne bekannte Gilde“
- Spalten: Name, Stufe, Klasse, Gilde, Status (online/abwesend/beschäftigt), Ort – Klick auf Spaltenkopf sortiert
- **Flüstern** und **Einladen** pro Spieler
- Sprachen: Deutsch, Englisch, Französisch (`/nwho lang de|en|fr|auto`)

## Installation

1. `NexWho-<version>.zip` unter [Releases](../../../releases) laden.
2. Nach `%APPDATA%\NCSOFT\WildStar\Addons\` entpacken → `...\Addons\NexWho\toc.xml`.
3. Client starten; ggf. „Veraltete Addons laden“ anhaken.

## Bedienung

| Befehl | Wirkung |
|---|---|
| `/nwho` oder `/nexwho` | Fenster öffnen/schließen (auch im Interface-Menü) |
| `/nwho scan` | Fenster öffnen und Server scannen |
| `/nwho lang de\|en\|fr\|auto` | Sprache festlegen |

## Woher die Daten kommen

`/who` liefert nur Name, Stufe, Klasse, Rasse, Pfad und Zone – **keine Gilde, keinen Status**.
NexWho füllt diese Spalten aus anderen Quellen:

| Spalte | Quelle |
|---|---|
| Stufe, Klasse, Ort | `/who` (alle Online-Spieler) |
| Gilde | Spieler mit NexWho (Kanal `NexWho`), eigene Gildenliste, Spieler in Sichtweite |
| Status | Spieler mit NexWho, empfangene Chatnachrichten |

Spieler mit NexWho erscheinen mit blauem Namen. Ohne eine dieser Quellen zeigen Gilde und
Status „–“ bzw. „Online“.

## Grenzen

- Bezgelor erlaubt 10 `/who` pro 60 s und liefert höchstens 50 Spieler pro Suche. Ein Scan
  nutzt 6 Suchen (`/who a`, `e`, `i`, `o`, `u`, `y`); NexWho wartet automatisch am Limit.
- Der Scan nimmt an, dass `/who <text>` nach Namen sucht, die den Text enthalten. Im Client noch
  ungeprüft: Findet ein Scan nur die eigene Zone, wertet der Client den Text anders aus.
- Ort = Zone aus `/who`, keine Unterzone.
- Deutsche und französische Klassennamen sind Annahmen (`Locale.lua`).

## Lizenz

[MIT](../LICENSE). WildStar ist eine Marke von NCSOFT. Dieses Projekt steht in keiner Verbindung zu NCSOFT.
