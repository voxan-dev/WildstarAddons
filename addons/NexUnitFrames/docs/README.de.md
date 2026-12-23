# NexUnitFrames – Einheitenrahmen für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Rahmen für Spieler, Ziel und Ziel des Ziels für den WildStar-Client **Build 16042** (API 16) auf
dem Bezgelor-Server. Ersetzt das Carbine-Addon „TargetFrame“ (`<ReplaceAddon Name="TargetFrame"/>`).

![Vorschau (Deutsch)](preview.de.png)

*Das Bild ist aus den Farben und dem Layout des Addons gezeichnet, mit ausgedachten Beispielwerten; im Spiel kommen Schriften und Grafiken des Clients zum Einsatz.*

> **Im Spiel noch nicht getestet.** Alles unten läuft im Smoke-Test gegen einen nachgebauten Client.

## Funktionen

- **Jeder Buff und Debuff** auf Spieler und Ziel, in vier Reihen (Spieler-Buffs, Spieler-Debuffs,
  Ziel-Buffs, Ziel-Debuffs). Die Reihen nutzen den Buff-Container des Clients, sodass Icons,
  Stapelzahlen, Restzeit, der Rand für bannbare Effekte und die Tooltips wie in den
  Originalrahmen funktionieren. Rechtsklick auf einen eigenen Buff bricht ihn ab, wo das Spiel es erlaubt.
- **Zauberleisten mit Zaubernamen** für dich und dein Ziel, rechts mit der Restzeit in Sekunden.
  Der Name bleibt nach dem Zauberende noch eine halbe Sekunde auf einer grünen Leiste stehen, damit
  auch kurze Zauber lesbar sind.
- Die Zauberleiste des Ziels ist nach der Bedeutung des Zaubers gefärbt: orange = normaler Zauber,
  rot = Unterbrechungs-Telegraph, blau = Ausweich-Telegraph, grau = nicht unterbrechbar. Eine Plakette
  zeigt die **Unterbrechungsrüstung** (`UR 2`, `DURCH`, wenn sie weg ist, `GESPERRT` bei unendlicher
  Rüstung). Ist das Ziel **verwundbar**, wird die Leiste magenta und läuft leer.
- Leben und Schild, Ziel des Ziels (jetzt neben dem Zielrahmen), Klassenressourcen-Leiste.
- Jeder Rahmen und jede Aura-Reihe lässt sich verschieben: `/nexuf unlock`, ziehen, `/nexuf lock`.
  Solange entsperrt ist, zeigen die Aura-Reihen einen farbigen Hintergrund und ihren Namen, und die
  Zauberleisten sowie Ziel- und Ziel-des-Ziels-Rahmen zeigen ein Muster, sodass du sie platzieren
  kannst, auch wenn gerade nichts gezaubert oder anvisiert wird.
- **Größe** von 50 % bis 200 % für alle Rahmen, Zauberleisten und Aura-Reihen zusammen: Regler im
  Optionsfenster oder `/nexuf scale 120`. **Einzelne Rahmen**: Strg halten und das Mausrad über einem
  Rahmen drehen (5 % pro Schritt, zusätzlich zur Gesamtgröße). Jeder Rahmen wächst von seiner oberen
  linken Ecke aus, danach musst du ihn eventuell neu platzieren (`/nexuf unlock`).
- **Schriften**: Wähle eine beliebige Schrift des Clients für Namen (Einheiten- und Zaubernamen) und
  für Zahlen (Leben, Schild, Zauberzeit, Ressource). Die Auswahl listet jede Schrift aus
  `Apollo.GetGameFonts()`, jede Zeile in ihrer eigenen Schrift, mit Suchfeld. „Standard“ stellt die
  Originalschriften wieder her. Addons können keine eigenen Schriftdateien laden, deshalb gehen nur
  Schriften des Clients.
- Optionsfenster (`/nexuf` oder das Interface-Menü): jeden Rahmen, jede Zauberleiste und jede
  Aura-Reihe ein- oder ausschalten.
- **Sprachen**: Deutsch, Englisch und Französisch (siehe unten).

## Befehle

| Befehl | Wirkung |
|---|---|
| `/nexuf` | Optionsfenster |
| `/nexuf unlock` / `/nexuf lock` | Rahmen verschieben / fixieren |
| `/nexuf reset` | Standardpositionen und -größen |
| `/nexuf scale reset` | Größen einzelner Rahmen zurück auf 100 % |
| `/nexuf scale 120` | Größe in Prozent (50–200) |
| `/nexuf fonts` / `/nexuf fonts numbers` | Schriftauswahl für Namen / Zahlen |
| `/nexuf fonts reset` | Originalschriften |
| `/nexuf lang [auto\|de\|en\|fr]` | Sprache (ohne Argument: aktuelle Sprache anzeigen) |

Das Update von 1.1.0 verschiebt die Zauberleisten und den Ziel-des-Ziels-Rahmen einmalig an ihre
neuen Standardplätze (Größe und Position haben sich geändert); Spieler-, Ziel- und Ressourcenrahmen
behalten ihre.

## Sprache

Die Texte gibt es auf **Deutsch, Englisch und Französisch**: das Optionsfenster, die Platzhalter bei
entsperrten Rahmen, die Beschriftungen der Aura-Reihen, die Texte der Zauberleisten (verwundbar,
Plakette der Unterbrechungsrüstung) und die Namen der Klassenressourcen. Standardmäßig (`auto`) folgt
das Addon der Sprache des Spielclients (Konsolenvariable `locale.languageId`: 1 Englisch, 2 Deutsch,
3 Französisch; jede andere Sprache fällt auf Englisch zurück). Zum Überschreiben klickst du im
Optionsfenster auf den Knopf **Sprache** (wechselt auto → de → en → fr) oder tippst `/nexuf lang de`,
`/nexuf lang en`, `/nexuf lang fr` bzw. `/nexuf lang auto`. Die Änderung wirkt sofort und wird mit den
übrigen Einstellungen gespeichert (Speicherstände älterer Versionen bleiben einfach auf `auto`).
Slash-Befehle sowie Zauber- und Einheitennamen werden nicht übersetzt; Zauber- und Einheitennamen
liefert das Spiel in der Sprache des Clients.

## Smoke-Test

```
pip install lupa
python3 tools/smoke_test.py
```

Neben Zauberleisten, Aura-Reihen, Optionen und Speichern prüft er die Sprachen: Erkennung am Client,
gleiche Schlüssel und Platzhalter in en/de/fr, `/nexuf lang` und den Aufbau in jeder Sprache.
