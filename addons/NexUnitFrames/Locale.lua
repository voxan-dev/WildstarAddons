-----------------------------------------------------------------------------------------------
-- NexUnitFrames: Texte (en, de, fr). Slash-Befehle wie "/nexuf scale 120" bleiben in allen
-- Sprachen unverändert, übersetzt werden nur Beschriftungen und Erklärungen.
-- Die Ressourcennamen der Klassen und die französischen Texte sind nicht im Spiel geprüft.
-----------------------------------------------------------------------------------------------

NexUnitFramesLocale = {}

NexUnitFramesLocale.tStrings = {
	en = {
		-- Platzhalter-Rahmen, solange die Rahmen entsperrt sind
		PhTarget = "TARGET", PhToT = "TARGET OF TARGET",
		PhPlayerCast = "PLAYER CAST BAR", PhTargetCast = "TARGET CAST BAR",
		DragMe = "%s  -  drag me",
		WheelSize = "Ctrl + mouse wheel: size",
		WheelShort = "Ctrl+wheel",
		-- Rahmen und Zauberleisten
		UnitFallback = "Unit",
		Shield = "Shield  %d / %d",
		Vulnerable = "VULNERABLE",
		Casting = "Casting",
		Locked = "LOCKED", Break = "BREAK", IA = "IA %d",
		-- Klassenressourcen
		ResWarrior = "KINETIC ENERGY", ResEngineer = "VOLATILITY", ResEsper = "PSI POINTS",
		ResMedic = "ACTUATORS", ResStalker = "SUIT POWER", ResSpellslinger = "SPELL POWER",
		Focus = "FOCUS",
		-- Aura-Reihen (nur bei entsperrten Rahmen sichtbar)
		LblPlayerDebuffs = "DEBUFFS", LblPlayerBuffs = "BUFFS  (right-click cancels)",
		LblTargetDebuffs = "TARGET DEBUFFS", LblTargetBuffs = "TARGET BUFFS",
		-- Optionsfenster
		PlayerCheck = "Player frame", TargetCheck = "Target frame", ToTCheck = "Target of target",
		PlayerAurasCheck = "Player buffs and debuffs", TargetAurasCheck = "Target buffs and debuffs",
		PlayerCastCheck = "Player cast bar", TargetCastCheck = "Target cast bar", ResourceCheck = "Class resource bar",
		Scale = "Scale %d%%",
		NameFont = "Name font: %s", NumberFont = "Number font: %s", FontDefault = "Default",
		FramesUnlocked = "Frames unlocked", FramesLocked = "Frames locked",
		HelpWheel = "Ctrl + mouse wheel on a frame: its size",
		LangLabel = "Language: %s", LangAuto = "auto",
		-- Schriftauswahl
		PickerName = "Name font", PickerNumber = "Number font",
		PickerSearch = "Search fonts...",
		PickerDefault = "Default (original fonts)",
		FontCount = "%d fonts",
		-- Chat-Meldungen
		PrLocked = "Frames locked.",
		PrUnlocked = "Frames unlocked. Drag the frames to reposition them.",
		PrScalesReset = "Sizes of single frames reset.",
		PrScale = "Scale %d%%.",
		PrScaleUsage = "Usage: /nexuf scale 50-200 (percent)",
		PrFontsReset = "Fonts reset to the originals.",
		PrReset = "Frame positions and sizes reset.",
		PrLang = "Language: %s", PrLangUsage = "Usage: /nexuf lang auto|de|en|fr",
	},
	de = {
		PhTarget = "ZIEL", PhToT = "ZIEL DES ZIELS",
		PhPlayerCast = "ZAUBERLEISTE DES SPIELERS", PhTargetCast = "ZAUBERLEISTE DES ZIELS",
		DragMe = "%s  -  zum Verschieben ziehen",
		WheelSize = "Strg + Mausrad: Größe",
		WheelShort = "Strg+Rad",
		UnitFallback = "Einheit",
		Shield = "Schild  %d / %d",
		Vulnerable = "VERWUNDBAR",
		Casting = "Zaubert",
		Locked = "GESPERRT", Break = "DURCH", IA = "UR %d",
		ResWarrior = "KINETISCHE ENERGIE", ResEngineer = "VOLATILITÄT", ResEsper = "PSI-PUNKTE",
		ResMedic = "AKTUATOREN", ResStalker = "ANZUGENERGIE", ResSpellslinger = "ZAUBERKRAFT",
		Focus = "FOKUS",
		LblPlayerDebuffs = "DEBUFFS", LblPlayerBuffs = "BUFFS  (Rechtsklick bricht ab)",
		LblTargetDebuffs = "ZIEL-DEBUFFS", LblTargetBuffs = "ZIEL-BUFFS",
		PlayerCheck = "Spielerrahmen", TargetCheck = "Zielrahmen", ToTCheck = "Ziel des Ziels",
		PlayerAurasCheck = "Buffs und Debuffs des Spielers", TargetAurasCheck = "Buffs und Debuffs des Ziels",
		PlayerCastCheck = "Zauberleiste des Spielers", TargetCastCheck = "Zauberleiste des Ziels", ResourceCheck = "Klassenressourcen-Leiste",
		Scale = "Größe %d%%",
		NameFont = "Namensschrift: %s", NumberFont = "Zahlenschrift: %s", FontDefault = "Standard",
		FramesUnlocked = "Rahmen entsperrt", FramesLocked = "Rahmen gesperrt",
		HelpWheel = "Strg + Mausrad auf einem Rahmen: dessen Größe",
		LangLabel = "Sprache: %s", LangAuto = "auto",
		PickerName = "Namensschrift", PickerNumber = "Zahlenschrift",
		PickerSearch = "Schriften suchen...",
		PickerDefault = "Standard (Originalschriften)",
		FontCount = "%d Schriften",
		PrLocked = "Rahmen gesperrt.",
		PrUnlocked = "Rahmen entsperrt. Zieh die Rahmen an ihren Platz.",
		PrScalesReset = "Größen der einzelnen Rahmen zurückgesetzt.",
		PrScale = "Größe %d%%.",
		PrScaleUsage = "Verwendung: /nexuf scale 50-200 (Prozent)",
		PrFontsReset = "Schriften auf die Originale zurückgesetzt.",
		PrReset = "Positionen und Größen der Rahmen zurückgesetzt.",
		PrLang = "Sprache: %s", PrLangUsage = "Verwendung: /nexuf lang auto|de|en|fr",
	},
	fr = {
		PhTarget = "CIBLE", PhToT = "CIBLE DE LA CIBLE",
		PhPlayerCast = "BARRE D'INCANTATION DU JOUEUR", PhTargetCast = "BARRE D'INCANTATION DE LA CIBLE",
		DragMe = "%s  -  faites-moi glisser",
		WheelSize = "Ctrl + molette : taille",
		WheelShort = "Ctrl+molette",
		UnitFallback = "Unité",
		Shield = "Bouclier  %d / %d",
		Vulnerable = "VULNÉRABLE",
		Casting = "Incantation",
		Locked = "VERROUILLÉE", Break = "BRISÉE", IA = "AI %d",
		ResWarrior = "ÉNERGIE CINÉTIQUE", ResEngineer = "VOLATILITÉ", ResEsper = "POINTS DE PSI",
		ResMedic = "ACTIVATEURS", ResStalker = "ÉNERGIE DE COMBINAISON", ResSpellslinger = "PUISSANCE DES SORTS",
		Focus = "FOCUS",
		LblPlayerDebuffs = "DEBUFFS", LblPlayerBuffs = "BUFFS  (clic droit pour annuler)",
		LblTargetDebuffs = "DEBUFFS DE LA CIBLE", LblTargetBuffs = "BUFFS DE LA CIBLE",
		PlayerCheck = "Cadre du joueur", TargetCheck = "Cadre de la cible", ToTCheck = "Cible de la cible",
		PlayerAurasCheck = "Buffs et debuffs du joueur", TargetAurasCheck = "Buffs et debuffs de la cible",
		PlayerCastCheck = "Barre d'incantation du joueur", TargetCastCheck = "Barre d'incantation de la cible", ResourceCheck = "Barre de ressource de classe",
		Scale = "Échelle %d%%",
		NameFont = "Police des noms : %s", NumberFont = "Police des nombres : %s", FontDefault = "Par défaut",
		FramesUnlocked = "Cadres déverrouillés", FramesLocked = "Cadres verrouillés",
		HelpWheel = "Ctrl + molette sur un cadre : sa taille",
		LangLabel = "Langue : %s", LangAuto = "auto",
		PickerName = "Police des noms", PickerNumber = "Police des nombres",
		PickerSearch = "Rechercher une police...",
		PickerDefault = "Par défaut (polices d'origine)",
		FontCount = "%d polices",
		PrLocked = "Cadres verrouillés.",
		PrUnlocked = "Cadres déverrouillés. Faites-les glisser pour les repositionner.",
		PrScalesReset = "Tailles des cadres individuels réinitialisées.",
		PrScale = "Échelle %d%%.",
		PrScaleUsage = "Utilisation : /nexuf scale 50-200 (pourcentage)",
		PrFontsReset = "Polices d'origine rétablies.",
		PrReset = "Positions et tailles des cadres réinitialisées.",
		PrLang = "Langue : %s", PrLangUsage = "Utilisation : /nexuf lang auto|de|en|fr",
	},
}

-- Sprache des Clients: Konsolenvariable locale.languageId (1 en, 2 de, 3 fr), sonst am Text.
function NexUnitFramesLocale.Detect()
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
