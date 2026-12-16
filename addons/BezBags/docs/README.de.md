# BezBags – flaches Taschenfenster für WildStar

[English](../README.md) · **Deutsch**

Ersatz für das Carbine-Taschenfenster für den WildStar-Client **Build 16042** (API 16) auf dem
Bezgelor-Server: ein flaches Fenster, das eingebaute Raster des Clients, deutlichere
Qualitätsrahmen, eine Suche wie BezVendorSearch, Zerstören per Tastenkombi und Müll mit einem Klick
verkaufen.

![Vorschau](preview.png)

*Vorschau aus dem Smoke-Test (`tools/smoke_test.py`), gezeichnet aus dem Fensteraufbau des Addons
mit erfundenen Gegenständen: normal, Suche nach "junk", Strg+Alt+Rechtsklick beim Händler.
Im Spiel stehen dort die echten Symbole und Client-Schriften.*

> **Im Spiel noch ungetestet.** Alles hier läuft im Smoke-Test gegen einen nachgebauten Client.
> Bitte zuerst prüfen, ob die Qualitätsrahmen genau auf den Feldern liegen (siehe *Grenzen*).

## Funktionen

- **Das eingebaute Raster** (`BagWindow`): Ziehen, Rechtsklick (benutzen/anlegen/verkaufen),
  Shift-Klick (teilen), Tooltips und die Neu-Markierung funktionieren wie gewohnt. Taschenplätze unter dem Raster.
- **Deutliche Qualitätsrahmen**: Rahmen in Qualitätsfarbe um jeden Gegenstand, 1–3 px, Standard 3 (Optionen), über den Symbolen gezeichnet.
- **Suche** wie BezVendorSearch: Name, Kategorie oder Typ; mehrere Wörter müssen alle passen;
  Esc oder × leert. Treffer rücken nach vorn, der Rest wird abgedunkelt.
- **Sortierung** (nur Anzeige): Taschen, Name, Qualität, Kategorie, Wert. Klick = nächste, Rechtsklick = vorherige.
- **Zerstören per Tastenkombi**: **Strg+Alt** (oder Strg+Shift / Alt+Shift / aus, siehe Optionen)
  halten und Rechtsklick auf einen Gegenstand. Der Knopf **Zerstören** öffnet sich direkt unter der
  Maus, ein zweiter Klick an derselben Stelle zerstört. Ziehen in die Welt fragt wie bei Carbine nach.
- **Fußzeile**: freie Plätze (rot ab 3 oder weniger), Geld, Müll mit Anzahl und Wert (Tooltip
  zeigt die Teile), **Müll verkaufen** – nur bei offenem Händlerfenster aktiv.
- Öffnet mit **B**, über das Interface-Menü, beim Händler und an der Bank. Position, Größe und
  Optionen werden je Charakter gespeichert. Sprachen: Englisch, Deutsch.

## Installation

Ordner `BezBags` nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren, sodass
`...\Addons\BezBags\toc.xml` existiert, oder über den NexusLauncher installieren.
BezBags **ersetzt** das Carbine-Addon "Inventory" (`<ReplaceAddon Name="Inventory"/>`). Für die
alten Taschen BezBags in der Addon-Liste abschalten.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/bb` oder `/bezbags` | Zeigen/verbergen (wie B) |
| `/bb optionen` | Optionen öffnen |
| `/bb reset` | Fenster auf die Standardposition |

## Grenzen

- **Echtes Umsortieren geht nicht.** `BagWindow:SwapBagItems` hat laut Client-Doku keine
  Implementierung. Sortieren ändert nur die Anzeige, wie Carbines eigene Sortieroption.
- **Zerstören braucht immer einen zweiten Klick.** Lua kann nichts löschen; das darf nur der
  geschützte Bestätigungsknopf des Clients (`ActionConfirmButton`, Typ `DeleteItem`) nach einem
  echten Mausklick.
- **Die Rahmen-Ebene ist gerechnet.** BezBags setzt Feldgröße und Felder pro Zeile am Raster und
  legt eigene Rahmen als Kind-Ebene ins Raster, damit sie über den Symbolen liegen und mitscrollen. Der Client verteilt die Felder
  gleichmäßig über die ganze Breite (im Spiel gemessen), deshalb rechnet BezBags mit Breite ÷ Felder pro Zeile. Dieselbe
  Ebene fängt den Zerstören-Klick ab, aber nur solange die Tastenkombi gedrückt ist.
- Mit "Inventory" fallen auch Carbines Fenster "Alles verwerten" und die Gegenstandsvorschau weg,
  die zu diesem Addon gehören.

## Test ohne Spiel

```
pip install lupa
python3 tools/smoke_test.py . vorschau.html
```

Lädt BezBags gegen eine nachgebaute Client-API mit erfundenen Gegenständen, klickt Suche,
Sortierung, Rahmen, Optionen, Verkaufen, Zerstören und Teilen durch (70 Prüfungen) und schreibt
eine HTML-Vorschau.
