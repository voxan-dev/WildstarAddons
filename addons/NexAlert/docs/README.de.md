# NexAlert – Taskleisten-Alarm für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Lässt das WildStar-Symbol in der Windows-Taskleiste blinken, wenn dich etwas braucht, während du
in einem anderen Fenster bist: Du wirst angegriffen, jemand flüstert dich an, du bekommst eine
Gruppeneinladung, die Gruppensuche hat einen Platz für dich oder ein Bereitschaftscheck läuft.
Ein auffälliges farbiges Banner im Spiel sagt dir, warum.
Für den WildStar-Client **Build 16042** (API 16) auf dem Bezgelor-Server.

![Vorschau von NexAlert](preview.en.png)

*Vorschau aus Farben und Layout des Addons gezeichnet, kein Spielbild.*

> **Im Spiel noch ungetestet.** Der Smoke-Test (`tools/smoke_test.py`, 154 Prüfungen) lässt das
> Addon gegen einen nachgebauten Client laufen. Ob und wie lange das Symbol blinkt, entscheiden
> Client und Windows (siehe *So funktioniert es*).

## So funktioniert es

Der Client bietet dafür genau eine Funktion: `Apollo.AlertAppWindow()`. Laut API-Doku lässt sie
das Symbol in der Taskleiste blinken, wenn das Spiel nicht den Fokus hat. Windows blinkt dann
und lässt das Symbol hervorgehoben (orange), bis du das Spiel wieder anklickst. Ist das Spiel
im Vordergrund, passiert nichts, Alarme im normalen Spiel stören also nicht.
Die Farbe des Symbols kann ein Addon nicht wählen, das ist die Hervorhebungsfarbe von Windows.

## Alarme

| Alarm | Wann | Taskleiste | Banner |
|---|---|---|---|
| Angriff | du kommst in den Kampf oder jemand anderes macht dir Schaden (höchstens alle 20 s) | an | aus |
| Flüstern | Flüstern oder Konto-Flüstern von jemand anderem | an | an |
| Gruppeneinladung | jemand lädt dich in eine Gruppe ein | an | an |
| Gruppensuche | Platz gefunden (Dungeon, Abenteuer, PvP) oder Rollencheck beginnt | an | an |
| Bereitschaftscheck | deine Gruppe startet einen Bereitschaftscheck | an | an |

Jeder Alarm lässt sich für Taskleiste und Banner einzeln schalten.
Das Banner pulsiert 8 Sekunden in der Farbe des Alarms, ein Klick schließt es.

## Befehle

- `/nalert` – Optionen (auch Esc → Addons → NexAlert → Konfigurieren)
- `/nalert test` – Testalarm nach 5 Sekunden: in ein anderes Fenster klicken und auf die Taskleiste schauen
- `/nalert an` / `/nalert aus` – alles an oder aus
- `/nalert lang [auto|de|en|fr]` – Sprache; ohne Argument wird die aktuelle angezeigt

Die Einstellungen gelten für das ganze Konto.

## Sprache

NexAlert spricht Deutsch, Englisch und Französisch. Standardmäßig (`auto`) folgt es der Client-Sprache.
Um eine Sprache festzulegen, den Knopf **Sprache** im Optionsfenster anklicken (schaltet durch: auto → Deutsch → English → Français)
oder `/nalert lang de` eingeben. Die Änderung wirkt sofort und wird für das ganze Konto gespeichert.

## Grenzen

- Unter Linux (Wine/Proton) hängt es vom Fenstermanager ab, ob der „Dringend“-Hinweis erscheint.
- Die Töne des Spiels bleiben, wie sie sind (Flüstern und Gruppensuche spielen schon einen Ton).

## Lizenz

MIT, siehe [LICENSE](../LICENSE).
