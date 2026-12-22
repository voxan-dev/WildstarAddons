# AdminHelper – GM-Werkzeugkasten für WildStar auf Bezgelor

[English](../README.md) · **Deutsch**

Ein Fenster für die Befehle, die ein GM auf dem Bezgelor-Server ständig tippt (Client **Build
16042**, API 16): God Mode, Schaden aufs Ziel in vier Stufen, Schnellbefehle, gemerkte
Teleport-Ziele, gespeicherte Positionen (Locs) zum Kopieren, Items per ID oder eingefügten
Datacube-Befehlen, und Teleports in die wichtigsten Hauptstädte/Gebiete sowie in jede Expedition,
jeden Dungeon, jedes Abenteuer und jeden Raid.

Die Oberfläche richtet sich nach der Sprache deines Clients: Deutsch, Englisch oder Französisch.

![Vorschau](preview.png)

*Vorschau aus dem Fenster-Layout des Addons mit ausgedachten Einträgen. Im Spiel nutzt es die
Schriften, Grafiken und Item-Icons des Clients.*

> **Im Spiel noch nicht getestet.** Alles unten läuft im Smoke-Test gegen einen nachgebauten Client.

Der Server prüft jeden Befehl gegen die Rechte deines Kontos; ohne GM-Rechte lehnt er ab und es
passiert nichts.

## Seiten

| Seite | Was sie tut | Server-Befehl |
|---|---|---|
| **Kontrolle** | God Mode an/aus und Status | `/c death god on\|off`, `/c death status` |
| | Dein Ziel verliert 1 %, 10 %, 40 % oder 100 % seiner maximalen HP (von dir verursacht: HP-Phasen und Kill-Credit greifen) | `/c script damage <Prozent>` |
| | Schnellbefehle: Wiederbeleben, Ziel unterbrechen, Ziel töten mit Beute, Wo bin ich, Stufe 50, +1 Platin, Absitzen, Instanz verlassen, Todesregeln | `death revive`, `script interrupt`, `loot pinata kill`, `script where`, `character level 50`, `currency character add credits 1000000`, `mount dismount`, `instance leave`, `death status` |
| | Beliebiger anderer Befehl (ohne `/c`, Enter schickt ab) | – |
| **Teleports** | Aktuelle Position merken (Name optional) oder eine Zeile einfügen (`/c teleport coordinates x y z [Welt]`, die Zeile `Teleport here:` aus `/c script where` oder einfach Zahlen). Direkt umbenennen, nach oben schieben, löschen, **Hin!** springt hin | `/c teleport coordinates x y z [Welt]` |
| **Locs** | Position festhalten; vier Schreibweisen (`x y z`, `x, y, z`, `{x, y, z}`, `/c tp`-Zeile); **Kopieren** legt eine Zeile in die Zwischenablage, **Alle kopieren** alle; **→ TP** macht ein Teleport-Ziel daraus. Behält die letzten 50 | – |
| **Items** | Item-ID + Anzahl + **Holen!** (zeigt beim Tippen Name und Icon), oder Datacube-Befehle einfügen, **Lesen**, dann einzeln oder alle holen (BezItemAdd eingebaut) | `/c item add <ID> [Anzahl]` |
| **Gebiete** | Zu einem benannten Transmat-Terminal springen (jede Hauptstadt/Gebietshub), Schnellziele Thayd/Illium/Gallow/Skywatch; alle Terminals der aktuellen Welt auflisten; in jede der 25 Expeditionen/Dungeons/Abenteuer/Raids am richtigen Eingang einsteigen, normal oder Veteran | `/c teleport transmat <Name>`, `/c instance enter <WeltID> [veteran]` |

Teleports, Locs, Loc-Format und Befehlsweg werden je Konto gespeichert.

## Befehle

- `/adminhelper` oder `/ah` – Fenster auf/zu (auch im Interface-Menü)
- `/ah loc` – Loc merken, ohne das Fenster zu öffnen
- `/ah god` – God Mode umschalten
- `/ah bang` – Befehlsweg umschalten (siehe unten)

## Befehlsweg

Wie bei BezItemAdd gehen Befehle per `ChatSystemLib.Command("/c …")` raus, als wären sie im Chat
getippt. Kommt das auf deinem Client nicht beim Server an, schaltet der Knopf **Weg** unten (oder
`/ah bang`) auf `!…` im Sagen-Kanal um, das nimmt Bezgelor auch an.

God Mode steht als „an“, nachdem du ihn hier eingeschaltet hast; der Server beendet ihn beim
Ausloggen, nach einem Relog kann die Anzeige also falsch sein. **Status** fragt den Server.

## Smoke-Test ohne Spiel

```
pip install lupa
python3 tools/smoke_test.py
```

## Lizenz

[MIT](../LICENSE) © voxan-dev
