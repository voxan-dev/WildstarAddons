-----------------------------------------------------------------------------------------------
-- NexPlates: zeichnet eine Plakette aus einem Zustand.
-- Diese Datei kennt keine Spieleinheiten. Sie bekommt eine Tabelle s (Name, Leben, Zauber,
-- Debuffs, ...) und das Profil cfg. Dadurch zeichnet dieselbe Funktion die echten Plaketten
-- und die Vorschau im Optionsfenster.
--
-- Fensteraufrufe sind im Client teuer, deshalb merkt sich jede Plakette den letzten Wert
-- (p.cache) und ruft das Fenster nur bei einer Änderung auf.
-----------------------------------------------------------------------------------------------

NexPlatesDraw = {}
local Draw = NexPlatesDraw

-- Fläche einer Plakette. Der Lebensbalken endet immer bei knBase, alles andere hängt daran.
Draw.knWidth, Draw.knHeight, Draw.knBase = 440, 230, 180
local knCenter = Draw.knWidth / 2
local knBase = Draw.knBase
local knMaxSegments = 12
local kstrFill = "BasicSprites:WhiteFill"
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local ktParts = { "Hit", "Name", "Guild", "Edge", "Back", "Ghost", "Fill", "Shield", "Absorb", "HealthText",
	"Threat", "Marker", "Quest", "ArmorBack", "CastEdge", "CastBack", "CastFill", "CastName", "CastTime",
	"MarkL", "MarkLT", "MarkLB", "MarkR", "MarkRT", "MarkRB", "Auras", "More" }

-- ---- Fenster nur bei Änderung anfassen ----------------------------------------------------
local function Show(p, name, b)
	b = b and true or false
	local c = p.cache.show
	if c[name] ~= b then c[name] = b; p.w[name]:Show(b, true) end
end

local function Text(p, name, str)
	local c = p.cache.text
	if c[name] ~= str then c[name] = str; p.w[name]:SetText(str) end
end

local function Color(p, name, str)
	local c = p.cache.color
	if c[name] ~= str then c[name] = str; p.w[name]:SetBGColor(str) end
end

local function TextColor(p, name, str)
	local c = p.cache.tcolor
	if c[name] ~= str then c[name] = str; p.w[name]:SetTextColor(str) end
end

local function Font(p, name, str)
	local c = p.cache.font
	if c[name] ~= str then c[name] = str; p.w[name]:SetFont(str) end
end

local function Sprite(p, name, str)
	local c = p.cache.sprite
	if c[name] ~= str then c[name] = str; p.w[name]:SetSprite(str) end
end

local function Rect(p, name, l, t, r, b)
	l, t, r, b = floor(l + 0.5), floor(t + 0.5), floor(r + 0.5), floor(b + 0.5)
	local c = p.cache.rect[name]
	if c then
		if c[1] == l and c[2] == t and c[3] == r and c[4] == b then return end
		c[1], c[2], c[3], c[4] = l, t, r, b
	else
		p.cache.rect[name] = { l, t, r, b }
	end
	p.w[name]:SetAnchorOffsets(l, t, r, b)
end

local function NewCache()
	return { show = {}, text = {}, color = {}, tcolor = {}, font = {}, sprite = {}, rect = {} }
end

-- ---- Texte --------------------------------------------------------------------------------
function Draw.ShortNumber(n)
	n = n or 0
	if n >= 1e6 then return string.format("%.1fm", n / 1e6) end
	if n >= 1e4 then return string.format("%.1fk", n / 1e3) end
	return string.format("%d", n)
end

function Draw.AuraTime(n)
	if not n or n <= 0 then return "" end           -- 0 = unbegrenzt
	if n >= 3600 then return string.format("%dh", n / 3600) end
	if n >= 60 then return string.format("%dm", n / 60) end
	if n < 5 then return string.format("%.1f", n) end
	return string.format("%d", n)
end

local function HealthText(cfg, s)
	local str = cfg.strHealthText
	if str == "none" then return "" end
	-- Aufrunden: ein Gegner mit einem Rest Leben steht nie auf 0 %.
	local strPct = string.format("%d%%", s.hp > 0 and max(1, ceil(s.hp / s.hpMax * 100 - 0.0001)) or 0)
	if str == "percent" then return strPct end
	if str == "value" then return Draw.ShortNumber(s.hp) end
	return Draw.ShortNumber(s.hp) .. "  " .. strPct
end

-- ---- Aufbau -------------------------------------------------------------------------------
-- Lädt den Inhalt in ein Elternfenster (Plakette in der Welt oder Vorschaurahmen).
function Draw.Build(xmlDoc, wndParent, tOwner)
	local body = Apollo.LoadForm(xmlDoc, "NexP_Body", wndParent, tOwner)
	local p = { wnd = wndParent, body = body, w = {}, auras = {}, cache = NewCache(), nAuras = 0 }
	for _, name in ipairs(ktParts) do p.w[name] = body:FindChild(name) end
	for i = 1, knMaxSegments do p.w["Seg" .. i] = body:FindChild("Seg" .. i) end
	p.xmlDoc, p.tOwner = xmlDoc, tOwner
	return p
end

-- Vor der Wiederverwendung für eine andere Einheit: Verläufe vergessen, Cache behalten.
function Draw.Reset(p)
	p.ghost, p.strLayout = nil, nil
end

-- Größe der ganzen Plakette. SetScale wächst von der linken oberen Ecke, deshalb wird das
-- Fenster so verschoben, dass der Punkt über dem Kopf (0/0) stehen bleibt.
function Draw.SetScale(p, nScale, nOffsetY)
	if p.nScale == nScale and p.nOffsetY == nOffsetY then return end
	p.nScale, p.nOffsetY = nScale, nOffsetY
	local W, H = Draw.knWidth, Draw.knHeight
	local l, t = -W / 2, -(knBase - 4)
	local dx, dy = W * (1 - nScale) / 2, -t * (1 - nScale) + nOffsetY
	p.wnd:SetScale(nScale)
	p.wnd:SetAnchorOffsets(floor(l + dx + 0.5), floor(t + dy + 0.5), floor(l + dx + 0.5) + W, floor(t + dy + 0.5) + H)
end

-- Rechnet alle festen Positionen aus. Läuft nur, wenn sich am Aufbau etwas ändert.
local function Layout(p, cfg, s, bBar, bArmor, bGuild)
	local W, H = cfg.nWidth, cfg.nHeight
	local x1, x2 = knCenter - W / 2, knCenter + W / 2
	local y2 = knBase
	local y1 = y2 - (bBar and H or 0)
	local L = { x1 = x1, x2 = x2, y1 = y1, y2 = y2, W = W, H = H }
	p.L = L

	Rect(p, "Hit", x1, y1 - 16, x2, y2 + 2)
	Rect(p, "Edge", x1 - 1, y1 - 1, x2 + 1, y2 + 1)
	Rect(p, "Back", x1, y1, x2, y2)
	Rect(p, "HealthText", x1 + 3, y1 - 3, x2 - 3, y2 + 3)
	Rect(p, "Threat", x2 + 10, y1 - 4, x2 + 70, y2 + 4)

	-- Zielklammern links und rechts vom Balken
	local my1, my2 = y1 - 4, y2 + 4
	Rect(p, "MarkL", x1 - 7, my1, x1 - 5, my2); Rect(p, "MarkR", x2 + 5, my1, x2 + 7, my2)
	Rect(p, "MarkLT", x1 - 7, my1, x1 - 1, my1 + 2); Rect(p, "MarkRT", x2 + 1, my1, x2 + 7, my1 + 2)
	Rect(p, "MarkLB", x1 - 7, my2 - 2, x1 - 1, my2); Rect(p, "MarkRB", x2 + 1, my2 - 2, x2 + 7, my2)

	-- nach unten: Panzerband, Zauberleiste
	local y = y2 + 2
	if bArmor then
		L.yArmor1, L.yArmor2 = y, y + cfg.nArmorHeight
		Rect(p, "ArmorBack", x1 - 1, y, x2 + 1, L.yArmor2)
		y = L.yArmor2 + 1
	end
	L.yCast1, L.yCast2 = y + 1, y + 1 + cfg.nCastHeight
	Rect(p, "CastEdge", x1 - 1, y, x2 + 1, L.yCast2 + 1)
	Rect(p, "CastBack", x1, L.yCast1, x2, L.yCast2)
	Rect(p, "CastName", x1 + 4, L.yCast1 - 3, x2 - 34, L.yCast2 + 3)
	Rect(p, "CastTime", x2 - 34, L.yCast1 - 3, x2 - 3, L.yCast2 + 3)

	-- nach oben: Gilde, Name, Auren
	y = y1 - 2
	L.bInside = bBar and cfg.strNamePos == "inside"
	if bGuild then
		Rect(p, "Guild", 0, y - 14, Draw.knWidth, y)
		y = y - 13
	end
	if L.bInside then
		Rect(p, "Name", x1 + 4, y1 - 3, x2 - (cfg.strHealthText == "none" and 4 or (cfg.strHealthText == "both" and 84 or 44)), y2 + 3)
	elseif cfg.strNamePos ~= "off" or not bBar then
		Rect(p, "Name", 0, y - 17, Draw.knWidth, y)
		y = y - 17
	end
	p.w.Name:SetTextFlags("DT_CENTER", not L.bInside)
	p.w.HealthText:SetTextFlags("DT_CENTER", not L.bInside)
	p.w.HealthText:SetTextFlags("DT_RIGHT", L.bInside)
	L.yFree = y - 2       -- hier beginnt der freie Platz über dem Namen
	L.yAura = L.yFree
end

-- Raid-Markierung und Questsymbole. Neben dem Balken: Symbole direkt links davon, die Markierung
-- noch weiter links. Ohne Balken: beide mittig über dem Namen, Debuffs rücken dann nach oben.
local function PlaceIcons(p, s, bBar, bMarker, bQuest)
	local L = p.L
	local nMarker, nQuest = bMarker and 26 or 0, bQuest and s.nQuest or 0
	local nGap = (bMarker and bQuest) and 4 or 0
	local xr, ym = L.x1 - 10, (L.y1 + L.y2) / 2
	L.yAura = L.yFree
	if not bBar then
		xr, ym = knCenter + (nMarker + nGap + nQuest) / 2, L.yFree - 13
		if nMarker + nQuest > 0 then L.yAura = L.yFree - 28 end
	end
	if bQuest then Rect(p, "Quest", xr - nQuest, ym - 11, xr, ym + 11) end
	xr = xr - nQuest - nGap
	if bMarker then Rect(p, "Marker", xr - nMarker, ym - 13, xr, ym + 13) end
end

-- ---- Debuffs und Buffs --------------------------------------------------------------------
local function AuraWindow(p, i)
	local a = p.auras[i]
	if not a then
		local wnd = Apollo.LoadForm(p.xmlDoc, "NexP_Aura", p.w.Auras, p.tOwner)
		a = { w = { Main = wnd, Icon = wnd:FindChild("Icon"), Time = wnd:FindChild("Time"), Count = wnd:FindChild("Count") }, cache = NewCache() }
		p.auras[i] = a
	end
	return a
end

local function DrawAuras(p, cfg, s)
	local tAuras, L = s.auras or {}, p.L
	local S, nGap = cfg.nAuraSize, 2
	-- Was in Breite und Höhe der Plakette passt. Der Rest steht als "+3" dahinter.
	local nPerRow = min(cfg.nAuraPerRow, floor((Draw.knWidth - 40) / (S + nGap)))
	local nRows = max(1, floor((L.yAura - 2) / (S + nGap)))
	local nTotal = #tAuras
	local n = min(nTotal, cfg.nAuraMax, nPerRow * nRows)
	for i = 1, n do
		local t, a = tAuras[i], AuraWindow(p, i)
		local nRow = floor((i - 1) / nPerRow)
		local nInRow = min(nPerRow, n - nRow * nPerRow)
		local nCol = (i - 1) % nPerRow
		local x = knCenter - (nInRow * (S + nGap) - nGap) / 2 + nCol * (S + nGap)
		local yb = L.yAura - nRow * (S + nGap)
		Rect(a, "Main", x, yb - S, x + S, yb)
		-- Rahmen: eigene hell, bannbare violett, Buffs gold, der Rest dunkel
		Color(a, "Main", t.bBuff and "FFE8B84A" or (t.bDispel and "FFB07CFF") or (t.bMine and "FFF1FBFF") or "FF2A333B")
		Sprite(a, "Icon", t.strIcon)
		Font(a, "Time", cfg.strNumberFont)
		Font(a, "Count", cfg.strNumberFont)
		Text(a, "Time", cfg.bAuraTime and Draw.AuraTime(t.nTime) or "")
		TextColor(a, "Time", (t.nTime or 0) > 0 and t.nTime < 5 and "FFFFC02E" or "FFFFFFFF")
		Text(a, "Count", (t.nCount or 1) > 1 and tostring(t.nCount) or "")
		Show(a, "Main", true)
	end
	for i = n + 1, p.nAuras do Show(p.auras[i], "Main", false) end
	p.nAuras = n
	Show(p, "More", nTotal > n and n > 0)
	if nTotal > n and n > 0 then
		local nLast = floor((n - 1) / nPerRow)
		local nInRow = n - nLast * nPerRow
		local x = knCenter + (nInRow * (S + nGap)) / 2 + 2
		local yb = L.yAura - nLast * (S + nGap)
		Font(p, "More", cfg.strNumberFont)
		Text(p, "More", "+" .. (nTotal - n))
		Rect(p, "More", x, yb - S, x + 30, yb)
	end
end

-- ---- Panzerband (Interrupt Armor) ---------------------------------------------------------
-- Ein Segment je Unterbrechung, die noch nötig ist. Gebrochene Segmente bleiben dunkel stehen,
-- Immunität (-1) ist ein durchgehender grauer Streifen.
local function DrawArmor(p, cfg, s, bArmor)
	Show(p, "ArmorBack", bArmor)
	local nShown = 0
	if bArmor then
		local L = p.L
		local y1, y2 = L.yArmor1 + 1, L.yArmor2 - 1
		Color(p, "ArmorBack", cfg.cBack)
		if s.iaMax == -1 then
			nShown = 1
			Rect(p, "Seg1", L.x1, y1, L.x2, y2)
			Color(p, "Seg1", cfg.cLocked)
		else
			local nMax = max(s.iaMax, s.ia)
			if nMax > knMaxSegments then
				nShown = s.ia > 0 and 1 or 0
				Rect(p, "Seg1", L.x1, y1, L.x1 + L.W * s.ia / nMax, y2)
				Color(p, "Seg1", cfg.cArmor)
			else
				nShown = nMax
				local nSeg = (L.W + 2) / nMax
				for i = 1, nMax do
					local x = L.x1 + (i - 1) * nSeg
					Rect(p, "Seg" .. i, x, y1, x + nSeg - 2, y2)
					Color(p, "Seg" .. i, i <= s.ia and cfg.cArmor or "FF39444E")
				end
			end
		end
	end
	for i = 1, knMaxSegments do Show(p, "Seg" .. i, i <= nShown) end
end

-- Zeigt das Profil den Balken für diesen Zustand?
local function WantsBar(cfg, s)
	if s.strMode ~= "full" or s.bDead or (s.hpMax or 0) <= 0 then return false end
	if s.bTarget or s.cast ~= nil or cfg.strBarWhen == "always" then return true end
	if cfg.strBarWhen == "damaged" then return s.bCombat or s.hp < s.hpMax or (s.sh or 0) < (s.shMax or 0) end
	return false
end

-- ---- langsamer Teil (zehnmal je Sekunde) --------------------------------------------------
function Draw.Slow(p, cfg, s)
	local bBar = WantsBar(cfg, s)
	s.bBar = bBar
	local bHasArmor = bBar and (s.iaMax or 0) ~= 0
	local bArmor = bHasArmor and (cfg.strArmor == "always" or (cfg.strArmor == "cast" and s.cast ~= nil))
	local strGuild = cfg.bGuild and s.strGuild or nil
	local bGuild = strGuild ~= nil and strGuild ~= ""
	local strLayout = table.concat({ p.nConfig or 0, bBar and 1 or 0, bArmor and 1 or 0, bGuild and 1 or 0 }, "/")
	if p.strLayout ~= strLayout then
		p.strLayout = strLayout
		Layout(p, cfg, s, bBar, bArmor, bGuild)
	end

	-- Name
	local bName = not bBar or cfg.strNamePos ~= "off"
	Show(p, "Name", bName)
	if bName then
		Font(p, "Name", cfg.strNameFont)
		Text(p, "Name", cfg.bLevel and s.nLevel and (s.strName .. "  " .. s.nLevel) or s.strName)
		TextColor(p, "Name", p.L.bInside and "FFFFFFFF" or s.strNameColor)
	end
	Show(p, "Guild", bGuild)
	if bGuild then Text(p, "Guild", "<" .. strGuild .. ">"); TextColor(p, "Guild", s.strNameColor) end

	-- Balken
	for _, name in ipairs({ "Edge", "Back", "Fill", "HealthText" }) do Show(p, name, bBar) end
	if bBar then
		Color(p, "Edge", s.strEdgeColor or "FF05080B")
		Color(p, "Back", cfg.cBack)
		Color(p, "Fill", s.strBarColor)
		Color(p, "Shield", cfg.cShield)
		Color(p, "Absorb", cfg.cAbsorb)
		Font(p, "HealthText", cfg.strNumberFont)
	else
		for _, name in ipairs({ "Ghost", "Shield", "Absorb", "CastEdge", "CastBack", "CastFill", "CastName", "CastTime" }) do Show(p, name, false) end
	end
	DrawArmor(p, cfg, s, bArmor)

	-- Bedrohung in Prozent
	local bPct = bBar and cfg.bThreatPct and s.nThreat ~= nil
	Show(p, "Threat", bPct)
	if bPct then
		Font(p, "Threat", cfg.strNumberFont)
		Text(p, "Threat", string.format("%d%%", s.nThreat))
		TextColor(p, "Threat", s.strThreatColor or "FFFFFFFF")
	end

	-- Ziel, Markierung, Quest
	local bMark = cfg.bTargetMark and s.bTarget and bBar
	for _, name in ipairs({ "MarkL", "MarkLT", "MarkLB", "MarkR", "MarkRT", "MarkRB" }) do
		Show(p, name, bMark)
		if bMark then Color(p, name, cfg.cTarget) end
	end
	local bMarker = cfg.bRaidMarker and s.strMarker ~= nil
	local bQuest = cfg.bQuestIcons and (s.nQuest or 0) > 0
	Show(p, "Marker", bMarker)
	if bMarker then Sprite(p, "Marker", s.strMarker) end
	Show(p, "Quest", bQuest)
	PlaceIcons(p, s, bBar, bMarker, bQuest)

	-- Auren nur an vollen Plaketten
	Show(p, "Auras", s.strMode == "full")
	if s.strMode == "full" then DrawAuras(p, cfg, s) else Show(p, "More", false) end
end

-- ---- schneller Teil (jedes Bild) ----------------------------------------------------------
function Draw.Fast(p, cfg, s, nDelta)
	if not p.L then return end
	local L = p.L
	if s.bBar and s.hpMax > 0 then
		local nPart = max(0, min(1, s.hp / s.hpMax))
		local x = L.x1 + L.W * nPart
		Rect(p, "Fill", L.x1, L.y1, x, L.y2)
		Text(p, "HealthText", HealthText(cfg, s))
		-- Nachlaufende Spur: zeigt, was der letzte Treffer gekostet hat.
		local g = p.ghost or nPart
		if g > nPart then g = max(nPart, g - max(0.25, (g - nPart) * 3) * (nDelta or 0)) else g = nPart end
		p.ghost = g
		local bGhost = cfg.bGhost and g > nPart
		Show(p, "Ghost", bGhost)
		if bGhost then Rect(p, "Ghost", x, L.y1, L.x1 + L.W * g, L.y2) end
		-- Schild als schmale Kante oben, Absorb unten im Balken
		local nEdge = max(2, floor(L.H * 0.22))
		local bShield = cfg.bShield and (s.shMax or 0) > 0 and s.sh > 0
		Show(p, "Shield", bShield)
		if bShield then Rect(p, "Shield", L.x1, L.y1, L.x1 + L.W * min(1, s.sh / s.shMax), L.y1 + nEdge) end
		local bAbsorb = cfg.bShield and (s.abMax or 0) > 0 and s.ab > 0
		Show(p, "Absorb", bAbsorb)
		if bAbsorb then Rect(p, "Absorb", L.x1, L.y2 - nEdge, L.x1 + L.W * min(1, s.ab / s.abMax), L.y2) end
	end

	local c = s.strMode == "full" and s.bBar and cfg.bCast and s.cast or nil
	for _, name in ipairs({ "CastEdge", "CastBack", "CastFill" }) do Show(p, name, c ~= nil) end
	Show(p, "CastName", c ~= nil and cfg.bCastName)
	Show(p, "CastTime", c ~= nil and cfg.bCastTime)
	if c then
		local nPart = max(0, min(1, c.nElapsed / c.nDuration))
		if c.bDrain then nPart = 1 - nPart end
		Rect(p, "CastFill", L.x1, L.yCast1, L.x1 + L.W * nPart, L.yCast2)
		Color(p, "CastBack", cfg.cBack)
		Color(p, "CastFill", cfg[c.strColor])
		if cfg.bCastName then Font(p, "CastName", cfg.strNumberFont); Text(p, "CastName", c.strName) end
		if cfg.bCastTime then
			Font(p, "CastTime", cfg.strNumberFont)
			Text(p, "CastTime", string.format("%.1f", max(0, c.nDuration - c.nElapsed) / 1000))
		end
	end
end

-- Klickfläche: nur wenn gewünscht, sonst gehen Klicks durch die Plakette in die Welt.
function Draw.SetClickable(p, b)
	if p.bClickable ~= b then p.bClickable = b; p.w.Hit:SetStyle("IgnoreMouse", not b) end
end
