# NexAdmin – GM-Werkzeugkasten für WildStar auf Bezgelor

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Ein Fenster für die Befehle, die ein GM auf dem Bezgelor-Server ständig tippt (Client **Build
16042**, API 16): God Mode, Schaden aufs Ziel in vier Stufen, Schnellbefehle, gemerkte
Teleport-Ziele, gespeicherte Positionen (Locs) zum Kopieren und Items per ID oder eingefügten
Datacube-Befehlen.

![Vorschau von NexAdmin](preview.de.png)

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
| **Items** | Item-ID + Anzahl + **Holen!** (zeigt beim Tippen Name und Icon), oder Datacube-Befehle einfügen, **Lesen**, dann einzeln oder alle holen (NexItemAdd eingebaut) | `/c item add <ID> [Anzahl]` |
| **Befehle** | Beliebige Befehlsliste einfügen, eine Zeile pro Befehl (`#` kommentiert eine Zeile aus); **Lesen**, dann mit **Nächster ▶** einzeln durchklicken; **Zurück** geht einen Schritt zurück (zum Wiederholen), **Überspringen** rückt ohne Senden weiter, **Leeren** macht die Liste leer. Zeigt Zähler, nächsten und übernächsten Befehl | was in der Zeile steht |

Teleports, Locs, Loc-Format, Befehlsweg und Sprache werden je Konto gespeichert.

## Minibar

Damit das große Fenster nicht offen bleiben muss: im Fensterkopf auf **Minibar** klicken oder
`/nza bar` tippen. Eine schmale Leiste mit **MENÜ** (großes Fenster), **GOD**, **1 % / 10 % / 40 % /
100 %**, **Beleben**, **Stopp** (Ziel unterbrechen), **Beute!** (Ziel mit Beute töten), **+ Loc** und
**▶** (nächste Zeile der Befehlsliste, mit Zähler). Verschieben an **NEX**; Position und Sichtbarkeit
werden pro Konto gespeichert. Die Rückmeldung zu einem Klick steht kurz unter der Leiste.

## Befehle

- `/nexadmin` oder `/nza` – Fenster auf/zu (auch im Interface-Menü)
- `/nza bar` – Minibar ein/aus
- `/nza loc` – Loc merken, ohne das Fenster zu öffnen
- `/nza god` – God Mode umschalten
- `/nza bang` – Befehlsweg umschalten (siehe unten)
- `/nza lang [auto|de|en|fr]` – Sprache einstellen (ohne Argument: aktuelle Sprache anzeigen)

## Sprache

Das Fenster gibt es auf **Deutsch, Englisch und Französisch**. Standardmäßig (`auto`) folgt es der
Sprache des Spielclients (Konsolenvariable `locale.languageId`: 1 Englisch, 2 Deutsch, 3
Französisch; jede andere Sprache fällt auf Englisch zurück). Zum Überschreiben klickst du im
Fensterkopf auf den Knopf **Sprache** (wechselt auto → de → en → fr) oder tippst `/nza lang de`,
`/nza lang en`, `/nza lang fr` bzw. `/nza lang auto`. Das Fenster wird sofort neu beschriftet; die
Wahl wird je Konto gespeichert (Speicherstände älterer Versionen bleiben einfach auf `auto`).
Übersetzt werden nur Beschriftungen und Erklärungen: die GM-Befehle selbst (`/c death revive`, …),
die Instanznamen und die Datacube-Itemnamen bleiben unverändert.

## Befehlsweg

Wie bei NexItemAdd gehen Befehle per `ChatSystemLib.Command("/c …")` raus, als wären sie im Chat
getippt. Kommt das auf deinem Client nicht beim Server an, schaltet der Knopf **Weg** unten (oder
`/nza bang`) auf `!…` im Sagen-Kanal um, das nimmt Bezgelor auch an.

God Mode steht als „an“, nachdem du ihn hier eingeschaltet hast; der Server beendet ihn beim
Ausloggen, nach einem Relog kann die Anzeige also falsch sein. **Status** fragt den Server.

## Smoke-Test ohne Spiel

```
pip install lupa
python3 tools/smoke_test.py
```

Lädt das Addon gegen einen nachgebauten Client, klickt alle sechs Seiten durch und prüft jeden
gesendeten Befehl, die Loc-Formate, den Zwischenablage-Text, Speichern/Laden und dass jedes
XML-Ereignis eine Funktion hat. Dazu die Sprachen: Erkennung am Client, gleiche Schlüssel und
Platzhalter in en/de/fr, der Befehl `/nza lang` und der Fensteraufbau in jeder Sprache.

## Lizenz

[MIT](../LICENSE) © voxan-dev
