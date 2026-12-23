# NexAmps – AMP-Finder für WildStar

[English](../README.md) · **Deutsch** · [Français](README.fr.md)

Eine Suchleiste, die rechts an die AMP-Seite des Fähigkeiten-Fensters andockt, für den
WildStar-Client **Build 16042** (API 16) auf dem Bezgelor-Server. Ein Wort eintippen, und jeder AMP,
dessen **Name oder Tooltip-Text** es enthält, leuchtet auf, in der Liste und im AMP-Rad.

![Vorschau (Deutsch)](preview.de.png)

*Vorschau aus dem Smoke-Test (`tools/smoke_test.py`), gezeichnet aus dem Fensteraufbau des Addons
mit erfundenen AMPs und einem nachgebauten AMP-Rad, Suche nach „kritisch“. Im Spiel stehen dort die
Client-Schriften und das echte Rad.*

> **Noch nicht im Spiel getestet.** Alles hier läuft im Smoke-Test gegen einen nachgebauten Client.

## Funktionen

- **Suche in Namen und Tooltip-Text.** Mehrere Wörter: alle müssen passen, `-wort` schließt aus,
  Groß-/Kleinschreibung und Umlaute sind egal. Kategorie und Stufe zählen mit (`angriff`, `t2`,
  `stufe 3`). Enter springt zum ersten Treffer, Esc leert (zweites Esc schließt).
- **Treffer hervorgehoben**: das Suchwort leuchtet im Namen, darunter steht eine Zeile aus dem
  Tooltip rund um die Fundstelle.
- **Filter-Chips**: die sechs AMP-Kategorien in den Farben des Rads (Klick = nur diese,
  Rechtsklick = dazu/weg) und Zustand: alle, aktiv, wählbar, gesperrt, Merkliste.
- **Das Rad folgt der Liste**: nicht passende AMPs werden abgedunkelt (abschaltbar), ein Klick auf
  einen Treffer scrollt das Rad dorthin und legt eine pulsierende Zielmarkierung darum.
- **Wählen** an wählbaren AMPs ruft den Klick-Handler des Original-Rads auf, alle Regeln und
  Meldungen bleiben also bei Carbine. Wie im Original zählt die Wahl erst nach **Speichern** im
  Fähigkeiten-Fenster; bis dahin steht „GEWÄHLT“ daran.
- **Merkliste** (Knopf `+` an jeder Zeile), je Charakter gespeichert; Gemerkte stehen immer oben.
- Sortierung nach Kategorie, Name, Kosten, Stufe oder Zustand. Punkteleiste mit freien und
  gesamten AMP-Punkten.
- Dockt am Fähigkeiten-Fenster an und wandert mit. Wegziehen = frei platzieren, **Andocken** holt es
  zurück. Sprachen: Deutsch, Englisch, Französisch (folgt der Client-Sprache, umschaltbar).

## Einbau

Den Ordner `NexAmps` nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren, sodass
`...\Addons\NexAmps\toc.xml` existiert, oder über den NexusLauncher installieren. NexAmps ersetzt
**kein** Carbine-Addon; es geht von selbst auf, sobald du den Reiter AMPs öffnest.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/amp` (auch `/amps`, `/nexamps`) | Fähigkeiten-Fenster auf dem Reiter AMPs mit dem Finder öffnen; nochmal: Finder schließen |
| `/amp <wörter>` | Öffnen und gleich suchen, z. B. `/amp krit -pvp` |
| `/amp andocken` | Wieder an das Fähigkeiten-Fenster heften |
| `/amp auto` | Automatisches Aufgehen mit dem Reiter AMPs aus- (oder wieder ein-)schalten |
| `/amp reset` | Andocken und alle Filter zurücksetzen |
| `/amp lang [auto\|de\|en\|fr]` | Sprache setzen (ohne Argument: aktuelle anzeigen) |
| `/amp hilfe` | Kurze Hilfe im Chat |

Die Sprache folgt dem Client (`auto`). Zum Ändern den Sprachknopf (**AUTO / DE / EN / FR**) in der Titelleiste des
Finders anklicken (Linksklick: nächste, Rechtsklick: vorherige) oder `/amp lang` benutzen. Das Fenster wird sofort
neu aufgebaut; die Einstellung gilt für das ganze Konto.

## Wie es funktioniert

- Die AMP-Daten kommen aus `AbilityBook.GetEldanAugmentationData(AbilityBook.GetCurrentSpec())`,
  demselben Aufruf wie im Carbine-Addon `AbilityAMPs`.
- Die Fenster des Rads liest NexAmps über `Apollo.GetAddon("AbilityAMPs")`; es hängt sich hinter
  dessen `RedrawAll`, damit Abdunkeln und Markierung nach jedem Neuaufbau wieder stimmen. Die
  Markierung liegt in der obersten Ebene des Rads, nie in dem Behälter, den Carbine durchläuft.
- Ersetzt ein anderes Addon `AbilityAMPs`, bleibt NexAmps als durchsuchbare Liste nutzbar, nur ohne
  Markierung im Rad und ohne **Wählen**.

## Smoke-Test

```
pip install lupa
python3 tools/smoke_test.py                      # 469 Prüfungen mit erfundenen AMPs
python3 tools/smoke_test.py . vorschau.html las.json 7   # optional: echte AMPs aus Datacubes las.json
```

## Lizenz

MIT, siehe [LICENSE](../LICENSE).
