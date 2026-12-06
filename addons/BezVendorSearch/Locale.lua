-----------------------------------------------------------------------------------------------
-- BezVendorSearch: Texte (de, en, fr).
-----------------------------------------------------------------------------------------------

BezVendorSearchLocale = {}

BezVendorSearchLocale.tStrings = {
	en = {
		Title = "Vendor search",
		CountIdle = "%d items – type to filter",
		Prompt = "Search vendor ...",
		QueryTip = "Search the vendor: name, item type or category. Several words = all must match. Esc clears.",
		ClearTip = "Clear search",
		Usable = "Usable only", UsableTip = "Hide items whose requirements you don't meet",
		CountInPlace = "%d of %d items match",
		CountList = "%d matches",
		CountNoRows = "Vendor list not recognised – matches appear in a separate list",
		Header = "Matches: %s",
		HeaderAll = "Vendor items",
		Empty = "No item matches.",
		Buy = "Buy",
		BuyTip = "Buy %d. Shift: buy 5 times",
		SoldOut = "Sold out",
		Stock = "Stock: %d",
		Free = "free",
		PrLang = "Language: %s", PrLangUsage = "Usage: /bvs lang de|en|fr|auto",
		PrHelp = "/bvs lang de|en|fr|auto · /bvs list on|off (always show the list) · /bvs debug",
		PrListOn = "List always shown.", PrListOff = "List only on demand.",
	},
	de = {
		Title = "Händlersuche",
		CountIdle = "%d Waren – tippen zum Filtern",
		Prompt = "Händler durchsuchen ...",
		QueryTip = "Händler durchsuchen: Name, Gegenstandstyp oder Kategorie. Mehrere Wörter = alle müssen passen. Esc leert.",
		ClearTip = "Suche leeren",
		Usable = "Nur nutzbare", UsableTip = "Gegenstände ausblenden, deren Voraussetzungen du nicht erfüllst",
		CountInPlace = "%d von %d Waren passen",
		CountList = "%d Treffer",
		CountNoRows = "Händlerliste nicht erkannt – Treffer erscheinen in eigener Liste",
		Header = "Treffer: %s",
		HeaderAll = "Waren des Händlers",
		Empty = "Kein Gegenstand passt.",
		Buy = "Kaufen",
		BuyTip = "%d kaufen. Shift: 5-mal kaufen",
		SoldOut = "Ausverkauft",
		Stock = "Vorrat: %d",
		Free = "kostenlos",
		PrLang = "Sprache: %s", PrLangUsage = "Verwendung: /bvs lang de|en|fr|auto",
		PrHelp = "/bvs lang de|en|fr|auto · /bvs list on|off (Liste immer zeigen) · /bvs debug",
		PrListOn = "Liste wird immer gezeigt.", PrListOff = "Liste nur auf Klick.",
	},
	fr = {
		Title = "Recherche",
		CountIdle = "%d articles – tapez pour filtrer",
		Prompt = "Chercher chez le marchand ...",
		QueryTip = "Chercher chez le marchand : nom, type d'objet ou catégorie. Plusieurs mots = tous doivent correspondre. Échap efface.",
		ClearTip = "Effacer la recherche",
		Usable = "Utilisables", UsableTip = "Masquer les objets dont vous ne remplissez pas les conditions",
		CountInPlace = "%d articles sur %d correspondent",
		CountList = "%d résultats",
		CountNoRows = "Liste du marchand non reconnue – résultats dans une liste à part",
		Header = "Résultats : %s",
		HeaderAll = "Articles du marchand",
		Empty = "Aucun objet ne correspond.",
		Buy = "Acheter",
		BuyTip = "Acheter %d. Maj : acheter 5 fois",
		SoldOut = "Épuisé",
		Stock = "Stock : %d",
		Free = "gratuit",
		PrLang = "Langue : %s", PrLangUsage = "Utilisation : /bvs lang de|en|fr|auto",
		PrHelp = "/bvs lang de|en|fr|auto · /bvs list on|off (toujours afficher la liste) · /bvs debug",
		PrListOn = "Liste toujours affichée.", PrListOff = "Liste sur demande.",
	},
}

function BezVendorSearchLocale.Detect()
	local ok, nId = pcall(Apollo.GetConsoleVariable, "locale.languageId")
	nId = ok and tonumber(nId) or nil
	if nId == 2 then return "de" elseif nId == 3 then return "fr" elseif nId == 1 then return "en" end
	local ok2, strCancel = pcall(Apollo.GetString, "CRB_Cancel")
	if ok2 and type(strCancel) == "string" then
		if strCancel == "Abbrechen" then return "de" end
		if strCancel == "Annuler" then return "fr" end
	end
	return "en"
end
