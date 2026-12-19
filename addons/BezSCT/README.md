# BezSCT 1.4.0

1. Entpacke den Ordner BezSCT nach `%APPDATA%\NCSOFT\WildStar\Addons\`. Die Datei `toc.xml` muss direkt im Ordner BezSCT liegen.
2. Öffne im Interface-Menü „Bez …“ → „BezSCT“ (ohne Gruppierung direkt „BezSCT“) oder gib `/bezsct` oder `/sct` im Chat ein. Nach einem Update lädt `/reloadui` die neue Version.
3. Ziehe die farbigen Flächen an die gewünschte Position. Mit den beiden Reitern oben wechselst du zwischen eingehenden und ausgehenden Werten.
4. Stelle Breite, Höhe und Dauer mit den Schiebereglern ein. Wähle Farben und Schrift direkt per Klick. Die Vorschau zeigt einen normalen Treffer mit Schild- und Absorptions-Chips, einen Krit, einen Mehrfachtreffer, eine kritische Heilung und einen Absorptionsschild.
5. Schließe das Fenster mit X oder Escape. WildStar speichert die Einstellungen für den Account.

Schaden am eigenen Charakter erscheint mit Minuszeichen, Heilung mit Pluszeichen. Selbstheilung erscheint nur eingehend. Eigene Begleiter zählen als ausgehende Quelle.

**Kritische Treffer** tragen ein Ausrufezeichen, stehen in eigener Farbe und größerer Schrift (Krit-Größe: Normal, Groß, Riesig, Mega), blitzen kurz auf, zittern einen Moment und haben seitliche Leisten. Sie bleiben 30 % länger stehen. Kritische Heilungen behalten die Heilfarbe, blitzen aber ebenso.

**Schild und Absorption:** Die große Zahl ist der ganze Treffer. Dahinter zeigen farbige Chips, wie viel davon der Schild (Schildfarbe) und eine Absorption (Absorptionsfarbe) abgefangen haben. Hat der Schild oder die Absorption den Treffer ganz geschluckt, steht die Zahl selbst in dieser Farbe. Schildheilungen erscheinen mit Pluszeichen in der Schildfarbe, neu gesetzte Absorptionsschilde mit Pluszeichen in der Absorptionsfarbe.

**Mehrfachtreffer und -heilungen** (Multi-Hit, Multi-Heal) erscheinen als eigene Zeile mit dem Chip „MULTI“. Transference (z. B. Nano Dart) zeigt den Schaden ausgehend und die Heilung eingehend.

Name und Symbol sind einzeln abschaltbar. Fehlen die Zauberdaten, bleibt der Wert sichtbar. Bei schnellen Trefferfolgen rücken ältere Zeilen weiter und verschwinden am Rand gegebenenfalls vor Ablauf der eingestellten Dauer.

BezSCT unterdrückt die Schadens- und Heilungszahlen von FloatText, solange das Addon geladen ist. Die Spieleinstellungen bleiben erhalten. Zum Wiederherstellen der Standardanzeige deaktiviere BezSCT und lade die Oberfläche neu.

BezSCT übernimmt die Clientsprache automatisch. Bei unbekannter Sprache verwendet es Englisch.

**English** — Open “Bez …” → “BezSCT” in the interface menu or type `/sct`. Drag the colored areas to reposition them. Choose Incoming or Outgoing to customize each area. Crits get their own color and size, flash and shake briefly. The big number is the whole hit; colored chips show the part the shield and an absorb took. Multi-Hits carry a “MULTI” chip.

**Français** — Ouvrez « Bez … » → « BezSCT » dans le menu d’interface ou tapez `/sct`. Faites glisser les zones colorées pour les déplacer. Choisissez « Reçus » ou « Infligés » pour personnaliser chaque zone. Les critiques ont leur propre couleur et taille, clignotent et tremblent brièvement. Le grand nombre est le coup entier ; des pastilles colorées montrent la part prise par le bouclier et l’absorption. Les coups multiples portent la pastille « MULTI ».

**Test ohne Spiel:** `python3 tools/smoke_test.py` (braucht `pip install lupa`) spielt Kampflog-Ereignisse gegen nachgebaute Apollo-Fenster durch.
