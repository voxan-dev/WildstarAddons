# NexSCT 1.5.0

Kampftext im Stil von MikScrollingBattleText (MSBT), mit WildStar-Holo-Optik.

1. Entpacke den Ordner NexSCT nach `%APPDATA%\NCSOFT\WildStar\Addons\`. Die Datei `toc.xml` muss direkt im Ordner NexSCT liegen.
2. Öffne im Interface-Menü „Nex …“ → „NexSCT“ oder gib `/nexsct` oder `/sct` im Chat ein. Nach einem Update lädt `/reloadui` die neue Version.
3. Oben wählst du den Bereich (Eingehend, Ausgehend, Meldungen), darunter die Seite (Bereich, Schrift, Krits, Allgemein). Ziehe die farbigen Flächen an die gewünschte Position.
4. Schließe das Fenster mit X oder Escape. WildStar speichert die Einstellungen für den Account. Einstellungen aus 1.4 werden übernommen.

## Bereiche

- **Eingehend:** Schaden und Heilung an dir (Schaden mit Minuszeichen). Selbstheilung erscheint nur hier.
- **Ausgehend:** Was du und deine Begleiter austeilen.
- **Meldungen:** Kampf an/aus, Todesstöße, wenig Leben (unter 35 %, erneut nach über 50 %), deine Unterbrechungen.

Jeder Bereich hat eigene Größe, Animation, Richtung, Ausrichtung, Dauer, Schrift und Farben.

## Animationen

- **Gerade:** steigt senkrecht.
- **Bogen:** der MSBT-Klassiker, die Zeile schwingt zur Seite aus und kommt zurück. Eingehend schwingt nach links, ausgehend nach rechts.
- **Seitlich:** jede Zeile bekommt eine eigene Reihe und wandert waagerecht.
- **Schräg:** diagonal.
- **Fest:** bleibt stehen und blendet aus, neue Zeilen schieben die alten weiter.

## Krits

Krits haben eine eigene Farbe, eine größere Schrift (Normal, Groß, Riesig, Mega), einen Blitz und Leisten links und rechts. Der Krit-Stil entscheidet, wo sie erscheinen:

- **Pow:** Der Krit erscheint fest in der Mitte des Bereichs, eine Stufe zu groß, und schnappt dann auf seine Größe.
- **Wackeln:** fest in der Mitte, der Krit zittert, bis er ausblendet.
- **Scrollen:** läuft mit den anderen Zeilen mit und zittert kurz.

## Treffer

- Die große Zahl ist der ganze Treffer. Farbige Chips zeigen den Anteil von Schild und Absorption. Hat der Schild oder die Absorption den Treffer ganz geschluckt, steht die Zahl in dieser Farbe.
- **MULTI**-Chip für Mehrfachtreffer und -heilungen. Schildheilungen in Schildfarbe, neue Absorptionsschilde als „+800“ in Absorptionsfarbe.
- Abgelenkt und Immun erscheinen im passenden Bereich.

## Allgemein

- **Zusammenfassen:** Treffer derselben Fähigkeit innerhalb von 0,4 s (AoE, schnelle Ticks) werden zu einer Zeile mit Summe und Chip „×3“.
- **Zahlen kürzen:** 12345 wird 12,3k, 2000000 wird 2M.
- **Überheilung** als blasser Chip „(80)“ hinter der Heilung.
- **Mindestwert:** kleinere Treffer werden ausgeblendet, Krits bleiben sichtbar.
- **Schadensarten:** Schaden nach Art gefärbt (physisch stahlweiß, Tech türkis, Magie violett) statt in der Bereichsfarbe.
- Jede Meldung (Kampf, Todesstöße, wenig Leben, Abgelenkt/Immun, Unterbrechungen) ist einzeln abschaltbar.

NexSCT unterdrückt die Schadens- und Heilungszahlen von FloatText, solange das Addon geladen ist. Zum Wiederherstellen der Standardanzeige deaktiviere NexSCT und lade die Oberfläche neu. NexSCT übernimmt die Clientsprache automatisch (DE, EN, FR).

**English** — MSBT-style combat text: incoming, outgoing and alert areas, each with its own animation (straight, arc, sideways, angled, static), alignment and colors. Crits flash and stick in the middle (Pow or Jiggle). Quick hits of one ability merge into one line with a “×3” chip. Short numbers, overhealing, minimum filter, damage type colors and alerts (combat, killing blows, low health, deflect/immune, interrupts) live on the General page. Open with `/sct`.

**Français** — Texte de combat façon MSBT : zones reçus, infligés et alertes, chacune avec son animation (droit, arc, latéral, oblique, fixe), son alignement et ses couleurs. Les critiques clignotent et restent au centre (Pow ou Secousse). Les coups rapides d’un même sort se regroupent avec une pastille « ×3 ». Nombres courts, soins en excès, minimum, couleurs par type de dégâts et alertes sur la page Général. Ouvrez avec `/sct`.

**Test ohne Spiel:** `python3 tools/smoke_test.py` (braucht `pip install lupa`) spielt Kampflog-Ereignisse, alle Animationen und das Optionsfenster gegen nachgebaute Apollo-Fenster durch.
