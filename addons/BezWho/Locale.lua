-----------------------------------------------------------------------------------------------
-- BezWho: Texte (de, en, fr). Klassennamen wie in BezLFG (de/fr ungeprüft).
-----------------------------------------------------------------------------------------------

BezWhoLocale = {}

BezWhoLocale.tStrings = {
	en = {
		Title = "Who's online",
		MenuName = "Who's online",
		NameLabel = "Name", NameTip = "Filters the list. Enter: search the server for this name",
		LevelLabel = "Level", LevelTip = "Minimum / maximum level",
		GuildLabel = "Guild", GuildTip = "Part of the guild name (only players whose guild is known)",
		NoGuild = "Without known guild",
		Scan = "Scan server", ScanTip = "Queries all online players with several /who searches (max. 10 per minute)",
		Zone = "My zone", ZoneTip = "/who for your current zone",
		Reset = "Reset filter",
		ColName = "Name", ColLevel = "Lvl", ColClass = "Class", ColGuild = "Guild", ColStatus = "Status", ColZone = "Location",
		Whisper = "Whisper", Invite = "Invite",
		StOnline = "Online", StAway = "Away", StBusy = "Busy",
		Unknown = "–",
		Empty = "No players yet. Click \"Scan server\" or \"My zone\".",
		EmptyFiltered = "No player matches the filter.",
		Footer = "%d players known · %d shown · guild known for %d · last scan %s",
		Never = "never", AgoSec = "%d s ago", AgoMin = "%d min ago",
		StScanning = "Scan %d/%d ...",
		StScanDone = "Scan done: %d players online.",
		StScanPartial = "Scan done: %d players (some searches hit the 50-result limit).",
		StCooldown = "Server limit reached – continuing in %d s ...",
		StWaitingCooldown = "Waiting for the server limit (%d s) ...",
		StZoneDone = "Zone: %d players.",
		StSearchDone = "Search \"%s\": %d players.",
		StJobRunning = "A search is still running.",
		StInvited = "%s invited.", StInviteFailed = "Inviting %s failed.",
		TipGuildSource = "Guild from: %s",
		SrcAddon = "BezWho addon", SrcRoster = "your guild roster", SrcNearby = "nearby", SrcSelf = "you",
		TipAddon = "Uses BezWho – guild and status come from the player",
		PrLang = "Language: %s", PrLangUsage = "Usage: /bwho lang de|en|fr|auto",
		Classes = { Warrior = "Warrior", Engineer = "Engineer", Esper = "Esper", Medic = "Medic", Stalker = "Stalker", Spellslinger = "Spellslinger" },
	},
	de = {
		Title = "Wer ist online",
		MenuName = "Wer ist online",
		NameLabel = "Name", NameTip = "Filtert die Liste. Enter: Server nach diesem Namen durchsuchen",
		LevelLabel = "Stufe", LevelTip = "Mindest- / Höchststufe",
		GuildLabel = "Gilde", GuildTip = "Teil des Gildennamens (nur Spieler mit bekannter Gilde)",
		NoGuild = "Ohne bekannte Gilde",
		Scan = "Server scannen", ScanTip = "Fragt alle Online-Spieler mit mehreren /who-Suchen ab (max. 10 pro Minute)",
		Zone = "Meine Zone", ZoneTip = "/who für deine aktuelle Zone",
		Reset = "Filter zurücksetzen",
		ColName = "Name", ColLevel = "Stufe", ColClass = "Klasse", ColGuild = "Gilde", ColStatus = "Status", ColZone = "Ort",
		Whisper = "Flüstern", Invite = "Einladen",
		StOnline = "Online", StAway = "Abwesend", StBusy = "Beschäftigt",
		Unknown = "–",
		Empty = "Noch keine Spieler. „Server scannen“ oder „Meine Zone“ klicken.",
		EmptyFiltered = "Kein Spieler passt zum Filter.",
		Footer = "%d Spieler bekannt · %d angezeigt · Gilde bekannt bei %d · letzter Scan %s",
		Never = "nie", AgoSec = "vor %d s", AgoMin = "vor %d min",
		StScanning = "Scan %d/%d ...",
		StScanDone = "Scan fertig: %d Spieler online.",
		StScanPartial = "Scan fertig: %d Spieler (einige Suchen am Limit von 50 Treffern).",
		StCooldown = "Serverlimit erreicht – weiter in %d s ...",
		StWaitingCooldown = "Warte auf Serverlimit (%d s) ...",
		StZoneDone = "Zone: %d Spieler.",
		StSearchDone = "Suche „%s“: %d Spieler.",
		StJobRunning = "Es läuft noch eine Suche.",
		StInvited = "%s eingeladen.", StInviteFailed = "Einladung an %s fehlgeschlagen.",
		TipGuildSource = "Gilde aus: %s",
		SrcAddon = "BezWho-Addon", SrcRoster = "deiner Gildenliste", SrcNearby = "Sichtweite", SrcSelf = "dir",
		TipAddon = "Nutzt BezWho – Gilde und Status kommen vom Spieler selbst",
		PrLang = "Sprache: %s", PrLangUsage = "Verwendung: /bwho lang de|en|fr|auto",
		Classes = { Warrior = "Krieger", Engineer = "Techniker", Esper = "Esper", Medic = "Sanitäter", Stalker = "Meuchler", Spellslinger = "Arkanschütze" },
	},
	fr = {
		Title = "Qui est en ligne",
		MenuName = "Qui est en ligne",
		NameLabel = "Nom", NameTip = "Filtre la liste. Entrée : chercher ce nom sur le serveur",
		LevelLabel = "Niveau", LevelTip = "Niveau minimum / maximum",
		GuildLabel = "Guilde", GuildTip = "Partie du nom de guilde (seulement les joueurs dont la guilde est connue)",
		NoGuild = "Sans guilde connue",
		Scan = "Scanner le serveur", ScanTip = "Interroge tous les joueurs en ligne via plusieurs /who (10 par minute max.)",
		Zone = "Ma zone", ZoneTip = "/who pour votre zone actuelle",
		Reset = "Réinitialiser",
		ColName = "Nom", ColLevel = "Niv.", ColClass = "Classe", ColGuild = "Guilde", ColStatus = "Statut", ColZone = "Lieu",
		Whisper = "Chuchoter", Invite = "Inviter",
		StOnline = "En ligne", StAway = "Absent", StBusy = "Occupé",
		Unknown = "–",
		Empty = "Aucun joueur pour l'instant. Cliquez sur « Scanner le serveur » ou « Ma zone ».",
		EmptyFiltered = "Aucun joueur ne correspond au filtre.",
		Footer = "%d joueurs connus · %d affichés · guilde connue pour %d · dernier scan %s",
		Never = "jamais", AgoSec = "il y a %d s", AgoMin = "il y a %d min",
		StScanning = "Scan %d/%d ...",
		StScanDone = "Scan terminé : %d joueurs en ligne.",
		StScanPartial = "Scan terminé : %d joueurs (certaines recherches ont atteint la limite de 50).",
		StCooldown = "Limite du serveur atteinte – reprise dans %d s ...",
		StWaitingCooldown = "Attente de la limite du serveur (%d s) ...",
		StZoneDone = "Zone : %d joueurs.",
		StSearchDone = "Recherche « %s » : %d joueurs.",
		StJobRunning = "Une recherche est encore en cours.",
		StInvited = "%s invité.", StInviteFailed = "L'invitation de %s a échoué.",
		TipGuildSource = "Guilde issue de : %s",
		SrcAddon = "l'addon BezWho", SrcRoster = "votre liste de guilde", SrcNearby = "à proximité", SrcSelf = "vous",
		TipAddon = "Utilise BezWho – guilde et statut viennent du joueur",
		PrLang = "Langue : %s", PrLangUsage = "Utilisation : /bwho lang de|en|fr|auto",
		Classes = { Warrior = "Guerrier", Engineer = "Ingénieur", Esper = "Esper", Medic = "Toubib", Stalker = "Rôdeur", Spellslinger = "Arcanero" },
	},
}

function BezWhoLocale.Detect()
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
