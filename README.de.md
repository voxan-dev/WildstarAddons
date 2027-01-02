# WildStarAddons

[English](README.md) · [Deutsch](README.de.md) · [Français](README.fr.md)

Kuratierte Sammlung klassischer WildStar-Addons für den
[NexusLauncher](https://github.com/voxan-dev/NexusLauncher) und den
Bezgelor-Server (Client-Build 16042).

Die Addons stammen aus einem Archiv der WildStar-Rubrik auf CurseForge.
Aufgenommen werden nur Addons, deren Lizenz die Weiterverbreitung erlaubt.

## Inhalt

| Addon | Autor | Version | Lizenz | Getestet (16042) | Beschreibung |
|---|---|---|---|---|---|
| NexDots | voxan-dev | 3.1.0 | MIT | ☐ | Gruppe, Raid, Freunde und PvP-Gegner als Punkte in Klassenfarbe auf der Minimap |
| NexAdmin | voxan-dev | 1.3.0 | MIT | ☐ | GM-Werkzeugkasten für Bezgelor: God Mode, Ziel-Schaden 1/10/40/100 %, gemerkte Teleports, Locs zum Kopieren, Items holen |
| NexBags | voxan-dev | 0.1.1 | MIT | ☐ | Flaches Taschenfenster: Suche, deutliche Qualitätsrahmen, Zerstören per Tastenkombi, Müll verkaufen |
| NexCoordinate | voxan-dev | 1.0.0 | MIT | ☐ | Koordinatenrezepte in Serie: wählt die Zutaten für die gewünschte Variante |
| NexCatalog | Zhevron, voxan-dev | 1.3.1 | GPL-3.0 | ☐ | Instanz-Journal: Beute aus Abenteuern, Dungeons und Raids, mit Wunschliste |
| NexLFG | voxan-dev | 1.3.2 | MIT | ☐ | Serverweite Gruppensuche für Dungeons, Abenteuer und Raids |
| NexMeter | voxan-dev | 1.3.0 | MIT | ☐ | Schadens-, Heil- und Bedrohungsmeter: flache Balken in Klassenfarben, Rennen gegen den Boss, Bedrohung als Zugseil |
| NexSuite | voxan-dev | 0.3.0 | MIT | ☐ | Mehrere Werkzeuge als ein Addon: Module in einem Optionsfenster ein- und ausschalten, ein Eintrag im Interface-Menü, fremde Einträge dort gruppieren |
| NexVendorSearch | voxan-dev | 1.1.0 | MIT | ☐ | Fügt dem Händlerfenster ein Suchfeld hinzu |
| NexWho | voxan-dev | 1.0.1 | MIT | ☐ | Filterbare Liste der Spieler online: Stufe, Klasse, Gilde, Status, Ort |
| EldanArchive | voxan-dev | 0.2.0 | MIT | ☐ | Gegenstände, Fähigkeiten, Kreaturen, Karten und Lore von Nexus; GMs holen Items per Klick |
| Builder | YellowKiwi | 0.4.6 | Public Domain | ☐ | Eigene LAS (Aktionsleisten-Sets) speichern und wechseln |
| CandyUI | Neil Smith | 0.7 | GPL-3.0 | ☐ | Kompletter UI-Ersatz: Einheitenrahmen, Namensplaketten, Minimap, Ressourcen und mehr |
| CarbineUIFixes | Zod Bain@Jabbit | 0.7.2 | MIT | ☐ | Sammlung von Fehlerbehebungen für die Carbine-Addons |
| CostumesExpanded | Aramunn | 15.0 | MIT | ☐ | Zeigt alle Gegenstände für Kostümplätze an |
| DiscoTelegraphs | Narthorn | 11.0 | GPL-3.0 | ☐ | Lässt Telegraphen in wechselnden Farben blinken wie eine Discokugel (/disco) |
| ForgeUI | WintyBadass | 0.5.13 | MIT | ☐ | Kompletter UI-Ersatz: Aktionsleisten, Einheitenrahmen, Namensplaketten, Inventar und mehr |
| ForgeUI_ActionSets | Veex | – | MIT | ☐ | Fähigkeiten- und Aktionsset-Verwaltung für ForgeUI |
| Killroy | Scriptorium | 1.8.4.2 | GPL-3.0 | ☐ | Chat-Verbesserungen: fraktionsübergreifende Kommunikation und besserer RP-Filter |
| PerspectivePlates | Blaaznar | 15.0.0 | LGPL-3.0 | ☐ | Verkleinert Namensplaketten mit zunehmender Entfernung |
| QuestLogImproved | Aramunn | 15.1 | MIT | ☐ | Verbesserungen am Questlog von Carbine |
| SteadyPlates | Jos_eu | 85 | GPL-3.0 | ☐ | Namensplaketten bleiben bei Sprechblasen im Kampf sichtbar, mit Markierungen für Bedrohung und Unterbrechungsrüstung |
| TapThat | Zorglub | – | GPL-3.0 | ☐ | Erledigt CSI-Ereignisse wie Schnelles Tippen, Metronom und Gedächtnis automatisch |
| Threat | Zhevron | 2.1.1 | GPL-3.0 | ☐ | Bedrohungsanzeige |
| UnitedDialogs | Jos_eu | 39 | GPL-3.0 | ☐ | Bessere Quest-Dialogblasen: Tastatursteuerung, Schrifteinstellungen, zusammenhängend angeordnet |
| YetAnotherCombatMod | Neotms | 1.2.6 | BSD-3-Clause | ☐ | Maussteuerungs-Optionen (Mouse Look) in einem Menü, dazu Zielauswahl-Einstellungen |
| tLoot | Toez & Olivar Nax | 2.4 | MIT | ☐ | Ersatz für das Würfelfenster beim Plündern |

Die vollständige, maschinenlesbare Liste steht in `manifest.json`.
Addon-Pakete mit mehreren Ordnern (CandyUI, ForgeUI) müssen komplett installiert werden.

## Installation

**NexusLauncher:** Bereich „Addons“ → Empfohlene Addons → Installieren.

**Manuell:** Alle Ordner eines Addons (siehe `folders` in `manifest.json`) aus `addons/`
nach `%APPDATA%\NCSOFT\WildStar\Addons\` kopieren, Client neu starten.

## Lizenzen und Urheberrecht

Jedes Addon bleibt Eigentum seiner Autoren und steht unter der Lizenz in seinem Ordner
bzw. der Lizenzangabe auf der CurseForge-Projektseite (`source` in `manifest.json`).
Die Addons werden unverändert gespiegelt. Ergänzt wurden nur fehlende Lizenzdateien
nach der Lizenzangabe auf CurseForge bzw. im Projekt-Repository. Eigene Änderungen am
Code werden in einer `MODIFICATIONS.md` im jeweiligen Ordner vermerkt.

Autoren, die ihr Addon hier nicht sehen möchten: bitte ein Issue eröffnen, das Addon wird entfernt.

WildStar ist eine Marke von NCSOFT. Dieses Projekt steht in keiner Verbindung zu NCSOFT,
Carbine Studios oder CurseForge.

## Beitragen

Neues Addon per Issue vorschlagen, mit CurseForge-Link und Lizenzangabe.
Addons ohne freie Lizenz werden nur verlinkt, nicht gespiegelt.
