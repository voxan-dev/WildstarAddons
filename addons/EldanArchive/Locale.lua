-----------------------------------------------------------------------------------------------
-- Eldan Archive – Lokalisierung (de / en / fr)
-- Sprache: Client (locale.languageId) oder per Einstellung auto|de|en|fr (/eldan lang ...).
-----------------------------------------------------------------------------------------------

local ktStrings = {}

ktStrings.en = {
	Lang_Button         = "Language: %s",
	Lang_Auto           = "Auto",
	Lang_Tip            = "Switch the addon language (Auto / Deutsch / English / Français). Takes full effect after /reloadui.",
	Lang_Set            = "Language set to: %s. Type /reloadui to apply it everywhere.",
	Lang_Usage          = "Usage: /eldan lang auto|de|en|fr  (current: %s)",
	Lang_Missing        = "Panel missing: %s",
	Items_All           = "All (%d)",
	Items_NoCategory    = "Uncategorized",
	Items_Scanning      = "Scanning items …",
	Items_ScanPct       = "Scanning items … %d%% (%d found)",
	Items_Level         = "Level %d",
	Items_Sheathe       = "Sheathe / draw",
	Items_ResetPreview  = "Reset preview",
	Items_Count         = "Amount",
	Items_Give          = "Get item",
	Items_GiveTip       = "Puts the item into your bags with the GM command /c item add (GM accounts on Bezgelor only).",
	Items_StepTip       = "Shift-click: steps of 10",
	Items_Given         = "Requested: %s x%d",
	Items_PickFirst     = "Pick an item first.",
	Addon_Name          = "Eldan Archive",
	EntryMenu_Sub       = "Browse every item, ability, creature, zone map and datacube of Nexus in one place.",
	Tile_ItemDB         = "All items with 3D preview, search and quality filter.",
	Tile_NPCViewer      = "3D models of nearby units, archive creatures or any ID.",
	Tile_MapViewer      = "Every zone map of Nexus at a glance.",
	Tile_AbilityDB      = "All abilities with details, search and class filter.",
	Tile_ZoneLore       = "Datacubes, journals and tales per zone.",
	-- Hauptmenü / Panels
	Panel_ItemDB        = "Item Database",
	Panel_NPCViewer     = "Creature Viewer",
	Panel_MapViewer     = "Nexus Cartographer",
	Panel_AbilityDB     = "Ability Database",
	Panel_ZoneLore      = "Nexus Lore",

	-- Gemeinsam
	Common_Categories   = "Categories",
	Common_Search       = "Search (name or ID)",
	Common_Show         = "Show",
	Common_Entries      = "%d entries",
	Common_Shown        = "%d of %d matches shown – refine your search",
	Common_NoData       = "No data found.",
	Common_Error        = "Error: %s",

	-- Ability Database
	Ability_Header      = "Classes",
	Ability_Scanning    = "Scanning abilities …",
	Ability_ScanPct     = "Scanning abilities … %d%% (%d found)",
	Ability_All         = "All (%d)",
	Ability_Class       = "Class %s",
	Ability_NoClass     = "No class (%d)",
	Ability_Gone        = "Spell no longer available.",
	Ability_SpellId     = "Spell ID",
	Ability_BaseId      = "Base ID",
	Ability_ClassLabel  = "Class",
	Ability_Tier        = "Tier",
	Ability_ReqLevel    = "Required level",
	Ability_CastTime    = "Cast time",
	Ability_Cooldown    = "Cooldown",
	Ability_Range       = "Range",
	Ability_Cast        = "Casting",
	Ability_Cost        = "Cost",
	Ability_Desc        = "Description",

	-- Nexus Lore
	Lore_Header         = "Zones",
	Lore_Zone           = "Zone",
	Lore_ZoneN          = "Zone %s",
	Lore_Datacube       = "Datacube",
	Lore_Journal        = "Journal",
	Lore_Tale           = "Tale",
	Lore_Progress       = "Progress",
	Lore_Status         = "Status",
	Lore_Complete       = "Complete",
	Lore_Incomplete     = "Incomplete",
	Lore_NotFound       = "(not found yet)",
	Lore_PlaySound      = "Play sound",
	Lore_StopSound      = "Stop sound",

	-- Creature Viewer
	Creature_Header     = "Lists",
	Creature_Nearby     = "Nearby",
	Creature_Archive    = "From Galactic Archive",
	Creature_History    = "History",
	Creature_Presets    = "Examples",
	Creature_Datacube   = "Datacube",
	Creature_RoboHead   = "Robot head",
	Creature_Title      = "Creature #%d",
	Creature_Invalid    = "Invalid creature ID",
	Creature_EmptyHint  = "Empty view = ID without model",
	Creature_IdTooltip  = "Creature ID",
	Creature_Target     = "Show target",
	Creature_TargetSel  = "Current target",
	Creature_TargetName = "Target",
	Creature_NoTarget   = "No target selected",
	Creature_OutOfRange = "Unit no longer in range",
	Creature_NearbyStat = "Nearby unit",

	-- Nexus Cartographer
	Map_Header          = "Map",
	Map_AllZones        = "All zones",
	Map_Zone            = "Zone",
	Map_ZoneId          = "Zone ID %s",
	Map_ZoneN           = "Zone %s",
	Map_Current         = "Current zone",
	Map_NoCurrent       = "Current zone could not be determined",
}

ktStrings.de = {
	Lang_Button         = "Sprache: %s",
	Lang_Auto           = "Auto",
	Lang_Tip            = "Sprache des Addons umschalten (Auto / Deutsch / English / Français). Vollständig wirksam nach /reloadui.",
	Lang_Set            = "Sprache gesetzt: %s. Mit /reloadui wird sie überall übernommen.",
	Lang_Usage          = "Verwendung: /eldan lang auto|de|en|fr  (aktuell: %s)",
	Lang_Missing        = "Panel fehlt: %s",
	Items_All           = "Alle (%d)",
	Items_NoCategory    = "Ohne Kategorie",
	Items_Scanning      = "Scanne Gegenstände …",
	Items_ScanPct       = "Scanne Gegenstände … %d%% (%d gefunden)",
	Items_Level         = "Stufe %d",
	Items_Sheathe       = "Waffen weg / ziehen",
	Items_ResetPreview  = "Vorschau zurücksetzen",
	Items_Count         = "Anzahl",
	Items_Give          = "Holen",
	Items_GiveTip       = "Legt den Gegenstand per GM-Befehl /c item add in deine Taschen (nur GM-Konten auf Bezgelor).",
	Items_StepTip       = "Umschalt-Klick: in Zehnerschritten",
	Items_Given         = "Angefordert: %s x%d",
	Items_PickFirst     = "Erst einen Gegenstand auswählen.",
	Addon_Name          = "Eldan-Archiv",
	EntryMenu_Sub       = "Alle Gegenstände, Fähigkeiten, Kreaturen, Zonenkarten und Datenwürfel von Nexus an einem Ort.",
	Tile_ItemDB         = "Alle Gegenstände mit 3D-Vorschau, Suche und Qualitätsfilter.",
	Tile_NPCViewer      = "3D-Modelle von Einheiten in der Nähe, Archiv-Kreaturen oder beliebigen IDs.",
	Tile_MapViewer      = "Jede Zonenkarte von Nexus auf einen Blick.",
	Tile_AbilityDB      = "Alle Fähigkeiten mit Details, Suche und Klassenfilter.",
	Tile_ZoneLore       = "Datenwürfel, Journale und Geschichten je Zone.",
	Panel_ItemDB        = "Gegenstands-Datenbank",
	Panel_NPCViewer     = "Kreaturen-Betrachter",
	Panel_MapViewer     = "Nexus-Kartograph",
	Panel_AbilityDB     = "Fähigkeiten-Datenbank",
	Panel_ZoneLore      = "Nexus-Lore",

	Common_Categories   = "Kategorien",
	Common_Search       = "Suche (Name oder ID)",
	Common_Show         = "Anzeigen",
	Common_Entries      = "%d Einträge",
	Common_Shown        = "%d von %d Treffern angezeigt – Suche eingrenzen",
	Common_NoData       = "Keine Daten gefunden.",
	Common_Error        = "Fehler: %s",

	Ability_Header      = "Klassen",
	Ability_Scanning    = "Scanne Fähigkeiten …",
	Ability_ScanPct     = "Scanne Fähigkeiten … %d%% (%d gefunden)",
	Ability_All         = "Alle (%d)",
	Ability_Class       = "Klasse %s",
	Ability_NoClass     = "Ohne Klasse (%d)",
	Ability_Gone        = "Spell nicht mehr abrufbar.",
	Ability_SpellId     = "Spell-ID",
	Ability_BaseId      = "Basis-ID",
	Ability_ClassLabel  = "Klasse",
	Ability_Tier        = "Stufe (Tier)",
	Ability_ReqLevel    = "Benötigte Stufe",
	Ability_CastTime    = "Zauberzeit",
	Ability_Cooldown    = "Abklingzeit",
	Ability_Range       = "Reichweite",
	Ability_Cast        = "Wirken",
	Ability_Cost        = "Kosten",
	Ability_Desc        = "Beschreibung",

	Lore_Header         = "Zonen",
	Lore_Zone           = "Zone",
	Lore_ZoneN          = "Zone %s",
	Lore_Datacube       = "Datenwürfel",
	Lore_Journal        = "Journal",
	Lore_Tale           = "Geschichte",
	Lore_Progress       = "Fortschritt",
	Lore_Status         = "Status",
	Lore_Complete       = "Vollständig",
	Lore_Incomplete     = "Unvollständig",
	Lore_NotFound       = "(noch nicht gefunden)",
	Lore_PlaySound      = "Ton abspielen",
	Lore_StopSound      = "Ton stoppen",

	Creature_Header     = "Listen",
	Creature_Nearby     = "In der Nähe",
	Creature_Archive    = "Aus Galaktischem Archiv",
	Creature_History    = "Verlauf",
	Creature_Presets    = "Beispiele",
	Creature_Datacube   = "Datenwürfel",
	Creature_RoboHead   = "Roboterkopf",
	Creature_Title      = "Kreatur #%d",
	Creature_Invalid    = "Ungültige Kreatur-ID",
	Creature_EmptyHint  = "Leeres Bild = ID ohne Modell",
	Creature_IdTooltip  = "Kreatur-ID",
	Creature_Target     = "Ziel anzeigen",
	Creature_TargetSel  = "Aktuelles Ziel",
	Creature_TargetName = "Ziel",
	Creature_NoTarget   = "Kein Ziel ausgewählt",
	Creature_OutOfRange = "Einheit nicht mehr in Reichweite",
	Creature_NearbyStat = "Einheit in der Nähe",

	Map_Header          = "Karte",
	Map_AllZones        = "Alle Zonen",
	Map_Zone            = "Zone",
	Map_ZoneId          = "Zonen-ID %s",
	Map_ZoneN           = "Zone %s",
	Map_Current         = "Aktuelle Zone",
	Map_NoCurrent       = "Aktuelle Zone nicht ermittelbar",
}

ktStrings.fr = {
	Lang_Button         = "Langue : %s",
	Lang_Auto           = "Auto",
	Lang_Tip            = "Changer la langue de l'addon (Auto / Deutsch / English / Français). Effet complet après /reloadui.",
	Lang_Set            = "Langue définie : %s. Tapez /reloadui pour l'appliquer partout.",
	Lang_Usage          = "Utilisation : /eldan lang auto|de|en|fr  (actuelle : %s)",
	Lang_Missing        = "Panneau manquant : %s",
	Items_All           = "Tous (%d)",
	Items_NoCategory    = "Sans catégorie",
	Items_Scanning      = "Analyse des objets …",
	Items_ScanPct       = "Analyse des objets … %d%% (%d trouvés)",
	Items_Level         = "Niveau %d",
	Items_Sheathe       = "Rengainer / dégainer",
	Items_ResetPreview  = "Réinitialiser l'aperçu",
	Items_Count         = "Quantité",
	Items_Give          = "Obtenir",
	Items_GiveTip       = "Place l'objet dans vos sacs avec la commande MJ /c item add (comptes MJ sur Bezgelor uniquement).",
	Items_StepTip       = "Maj-clic : par pas de 10",
	Items_Given         = "Demandé : %s x%d",
	Items_PickFirst     = "Choisissez d'abord un objet.",
	Addon_Name          = "Archives eldan",
	EntryMenu_Sub       = "Tous les objets, compétences, créatures, cartes de zone et datacubes de Nexus au même endroit.",
	Tile_ItemDB         = "Tous les objets avec aperçu 3D, recherche et filtre de qualité.",
	Tile_NPCViewer      = "Modèles 3D des unités proches, des créatures des archives ou de n'importe quel ID.",
	Tile_MapViewer      = "Toutes les cartes de zone de Nexus en un coup d'œil.",
	Tile_AbilityDB      = "Toutes les compétences avec détails, recherche et filtre de classe.",
	Tile_ZoneLore       = "Datacubes, journaux et récits par zone.",
	Panel_ItemDB        = "Base d'objets",
	Panel_NPCViewer     = "Visionneuse de créatures",
	Panel_MapViewer     = "Cartographe du Nexus",
	Panel_AbilityDB     = "Base de compétences",
	Panel_ZoneLore      = "Lore du Nexus",

	Common_Categories   = "Catégories",
	Common_Search       = "Recherche (nom ou ID)",
	Common_Show         = "Afficher",
	Common_Entries      = "%d entrées",
	Common_Shown        = "%d sur %d résultats affichés – affinez la recherche",
	Common_NoData       = "Aucune donnée trouvée.",
	Common_Error        = "Erreur : %s",

	Ability_Header      = "Classes",
	Ability_Scanning    = "Analyse des compétences …",
	Ability_ScanPct     = "Analyse des compétences … %d%% (%d trouvées)",
	Ability_All         = "Toutes (%d)",
	Ability_Class       = "Classe %s",
	Ability_NoClass     = "Sans classe (%d)",
	Ability_Gone        = "Sort plus disponible.",
	Ability_SpellId     = "ID du sort",
	Ability_BaseId      = "ID de base",
	Ability_ClassLabel  = "Classe",
	Ability_Tier        = "Palier",
	Ability_ReqLevel    = "Niveau requis",
	Ability_CastTime    = "Temps d'incantation",
	Ability_Cooldown    = "Temps de recharge",
	Ability_Range       = "Portée",
	Ability_Cast        = "Incantation",
	Ability_Cost        = "Coût",
	Ability_Desc        = "Description",

	Lore_Header         = "Zones",
	Lore_Zone           = "Zone",
	Lore_ZoneN          = "Zone %s",
	Lore_Datacube       = "Datacube",
	Lore_Journal        = "Journal",
	Lore_Tale           = "Récit",
	Lore_Progress       = "Progression",
	Lore_Status         = "Statut",
	Lore_Complete       = "Complet",
	Lore_Incomplete     = "Incomplet",
	Lore_NotFound       = "(pas encore trouvé)",
	Lore_PlaySound      = "Lire le son",
	Lore_StopSound      = "Arrêter le son",

	Creature_Header     = "Listes",
	Creature_Nearby     = "À proximité",
	Creature_Archive    = "Des Archives galactiques",
	Creature_History    = "Historique",
	Creature_Presets    = "Exemples",
	Creature_Datacube   = "Datacube",
	Creature_RoboHead   = "Tête de robot",
	Creature_Title      = "Créature n°%d",
	Creature_Invalid    = "ID de créature invalide",
	Creature_EmptyHint  = "Vue vide = ID sans modèle",
	Creature_IdTooltip  = "ID de créature",
	Creature_Target     = "Afficher la cible",
	Creature_TargetSel  = "Cible actuelle",
	Creature_TargetName = "Cible",
	Creature_NoTarget   = "Aucune cible sélectionnée",
	Creature_OutOfRange = "Unité hors de portée",
	Creature_NearbyStat = "Unité à proximité",

	Map_Header          = "Carte",
	Map_AllZones        = "Toutes les zones",
	Map_Zone            = "Zone",
	Map_ZoneId          = "ID de zone %s",
	Map_ZoneN           = "Zone %s",
	Map_Current         = "Zone actuelle",
	Map_NoCurrent       = "Zone actuelle introuvable",
}

-- Client-Sprache: Konsolenvariable locale.languageId (1 en, 2 de, 3 fr); sonst über einen
-- bekannten lokalisierten Client-String raten; sonst Englisch.
local function DetectLanguage()
	local bOk, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = bOk and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 3 then return "fr" elseif nId == 1 then return "en" end
	local bOk2, strCancel = pcall(Apollo.GetString, 1)
	if bOk2 and type(strCancel) == "string" then
		if strCancel == "Abbrechen" then return "de" end
		if strCancel == "Annuler" then return "fr" end
	end
	local bOk3, strCancel2 = pcall(Apollo.GetString, "CRB_Cancel")
	if bOk3 and type(strCancel2) == "string" then
		if strCancel2 == "Abbrechen" then return "de" end
		if strCancel2 == "Annuler" then return "fr" end
	end
	return "en"
end

local strLang = DetectLanguage()
local tActive = ktStrings[strLang] or ktStrings.en

EldanArchiveLocale = {
	strLanguage = strLang,    -- aktive Sprache
	strSetting  = "auto",     -- Einstellung: "auto" | "de" | "en" | "fr"
	tOrder      = { "auto", "de", "en", "fr" },
}

function EldanArchiveLocale.Detect()
	return DetectLanguage()
end

function EldanArchiveLocale.IsValidSetting(str)
	return str == "auto" or (type(str) == "string" and ktStrings[str] ~= nil)
end

-- Einstellung setzen. bApply = true schaltet die Texte sofort um (bereits gebaute Fenster
-- behalten ihren Text bis /reloadui).
function EldanArchiveLocale.SetSetting(str, bApply)
	if not EldanArchiveLocale.IsValidSetting(str) then str = "auto" end
	EldanArchiveLocale.strSetting = str
	if bApply then
		local strNew = (str == "auto") and DetectLanguage() or str
		strLang = strNew
		tActive = ktStrings[strNew] or ktStrings.en
		EldanArchiveLocale.strLanguage = strNew
	end
end

-- Nächste Einstellung im Kreis auto → de → en → fr → auto
function EldanArchiveLocale.NextSetting()
	local tOrder = EldanArchiveLocale.tOrder
	for nIndex, str in ipairs(tOrder) do
		if str == EldanArchiveLocale.strSetting then
			return tOrder[(nIndex % #tOrder) + 1]
		end
	end
	return tOrder[1]
end

-- Text in einer bestimmten Sprache (für den Hinweis nach dem Umschalten)
function EldanArchiveLocale.LIn(strWhich, strKey, ...)
	local tT = ktStrings[strWhich] or tActive
	local str = tT[strKey] or ktStrings.en[strKey] or strKey
	if select("#", ...) > 0 then
		local bOk, strOut = pcall(string.format, str, ...)
		if bOk then return strOut end
	end
	return str
end

-- Text holen; fehlt der Schlüssel, Englisch, sonst der Schlüssel selbst.
-- Zusätzliche Argumente werden per string.format eingesetzt.
function EldanArchiveLocale.L(strKey, ...)
	local str = tActive[strKey] or ktStrings.en[strKey] or strKey
	if select("#", ...) > 0 then
		local bOk, strOut = pcall(string.format, str, ...)
		if bOk then return strOut end
	end
	return str
end

-- Fenster rekursiv durchgehen: Texte der Form "L:Schlüssel" ersetzen
function EldanArchiveLocale.LocalizeWindow(wnd)
	if not wnd then return end
	local bOk, strText = pcall(wnd.GetText, wnd)
	if bOk and type(strText) == "string" and string.sub(strText, 1, 2) == "L:" then
		wnd:SetText(EldanArchiveLocale.L(string.sub(strText, 3)))
	end
	local bOkChildren, tChildren = pcall(wnd.GetChildren, wnd)
	if bOkChildren and type(tChildren) == "table" then
		for _, wndChild in ipairs(tChildren) do
			EldanArchiveLocale.LocalizeWindow(wndChild)
		end
	end
end
