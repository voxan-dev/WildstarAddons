-----------------------------------------------------------------------------------------------
-- NexCoordinate, Planer: welche Zutat als naechstes? Reine Rechnung, kein Spiel-Aufruf.
--
-- Das Gitter: ein Punkt ("Cursor") startet bei (0,0). Jede Zutat verschiebt ihn um ihren
-- Vektor (x, y) plus eine Zufallsabweichung in einem Kreis mit ihrem Radius. Ziel ist, im
-- Kreis der gewuenschten Variante zu landen. Nach jeder Zutat kennt man die echte Position,
-- darum wird nach jeder Zutat neu geplant.
--
-- Vorgehen: alle Kombinationen aus bis zu 3 Zutaten durchgehen und fuer jede die
-- Trefferchance schaetzen. Die beste gewinnt, bei fast gleicher Chance die billigere.
-----------------------------------------------------------------------------------------------

local Planner = {}
_G.NexCoordinatePlanner = Planner

local knMaxDepth = 3        -- so weit wird vorausgeplant
local knTie = 0.03          -- Chancen, die naeher beieinander liegen, gelten als gleich
local knRings, knSpokes = 4, 10

local sqrt, cos, sin, exp, acos, pi = math.sqrt, math.cos, math.sin, math.exp, math.acos, math.pi

local function Dist(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return sqrt(dx * dx + dy * dy)
end

-- Stuetzstellen auf dem Einheitskreis, flaechengleich
local karPoints = {}
for i = 1, knRings do
	local r = sqrt((i - 0.5) / knRings)
	for j = 1, knSpokes do
		local a = 2 * pi * (j + (i % 2) * 0.5) / knSpokes
		karPoints[#karPoints + 1] = { r * cos(a), r * sin(a) }
	end
end

-- Gemeinsame Flaeche zweier Kreise (Radien a und b, Abstand d)
local function LensArea(a, b, d)
	if d >= a + b then return 0 end
	if d <= math.abs(a - b) then
		local m = math.min(a, b)
		return pi * m * m
	end
	local function Clamp(v) return v > 1 and 1 or (v < -1 and -1 or v) end
	local alpha = acos(Clamp((d * d + a * a - b * b) / (2 * d * a)))
	local beta = acos(Clamp((d * d + b * b - a * a) / (2 * d * b)))
	return a * a * (alpha - sin(2 * alpha) / 2) + b * b * (beta - sin(2 * beta) / 2)
end

-- Liegt der Punkt in einem Kreis, der Vorrang hat (andere Variante weiter vorn in der Tabelle)?
local function Blocked(x, y, arBlockers)
	for _, t in ipairs(arBlockers) do
		if Dist(x, y, t.x, t.y) <= t.r then return true end
	end
	return false
end

function Planner.Inside(x, y, tGoal, arBlockers)
	return Dist(x, y, tGoal.x, tGoal.y) <= tGoal.r and not Blocked(x, y, arBlockers or {})
end

-- Trefferchance, wenn die Mitte bei (mx,my) liegt.
-- nSum = Summe der Radien (weiter kann es nicht streuen), nSq = Summe der Radien-Quadrate
function Planner.Chance(mx, my, nCount, nSum, nSq, tGoal, arBlockers)
	local d = Dist(mx, my, tGoal.x, tGoal.y)
	if d > tGoal.r + nSum then return 0 end
	if nSum <= 0.05 then return Planner.Inside(mx, my, tGoal, arBlockers) and 1 or 0 end
	-- eine Zutat: gleichverteilt im Kreis, die Schnittflaeche ist exakt
	if nCount == 1 and #arBlockers == 0 then
		return LensArea(nSum, tGoal.r, d) / (pi * nSum * nSum)
	end
	-- mehrere: die Summe ist ungefaehr normalverteilt, Varianz je Achse = Summe(r^2)/4
	local nVar = nSq / 4
	local nSigma = sqrt(nVar)
	if nSigma < tGoal.r / 5 and d + 2 * nSigma <= tGoal.r and #arBlockers == 0 then return 1 end
	local nTotal = 0
	for _, p in ipairs(karPoints) do
		local x, y = tGoal.x + p[1] * tGoal.r, tGoal.y + p[2] * tGoal.r
		if #arBlockers == 0 or not Blocked(x, y, arBlockers) then
			local dx, dy = x - mx, y - my
			nTotal = nTotal + exp(-(dx * dx + dy * dy) / (2 * nVar))
		end
	end
	local nArea = pi * tGoal.r * tGoal.r
	local n = nTotal / #karPoints * nArea / (2 * pi * nVar)
	return n > 1 and 1 or n
end

-- arAdditives: { {x, y, r, nPrice, ref}, ... }
-- Ergebnis: nil (nichts hilft) oder { nChance, nPrice, nCount, tFirst }
function Planner.Best(nX, nY, tGoal, arBlockers, arAdditives, nSlots, nBudget)
	arBlockers = arBlockers or {}
	nBudget = nBudget or math.huge
	local nDepth = math.min(nSlots, knMaxDepth)
	if nDepth < 1 then return nil end

	local tBest = nil
	local arPick = {}

	local function Consider(mx, my, nCount, nSum, nSq, nPrice)
		local p = Planner.Chance(mx, my, nCount, nSum, nSq, tGoal, arBlockers)
		if p <= 0.001 then return end
		local bBetter = tBest == nil or p > tBest.nChance + knTie
		if not bBetter and p > tBest.nChance - knTie then
			bBetter = nPrice < tBest.nPrice or (nPrice == tBest.nPrice and (nCount < tBest.nCount or (nCount == tBest.nCount and p > tBest.nChance)))
		end
		if bBetter then
			-- zuerst die Zutat mit der groessten Streuung, die spaeteren korrigieren genauer
			local tFirst = arPick[1]
			for i = 2, nCount do
				if arPick[i].r > tFirst.r then tFirst = arPick[i] end
			end
			tBest = { nChance = p, nPrice = nPrice, nCount = nCount, tFirst = tFirst }
		end
	end

	local function Walk(nFrom, nCount, mx, my, nSum, nSq, nPrice)
		for i = nFrom, #arAdditives do
			local a = arAdditives[i]
			local nNewPrice = nPrice + a.nPrice
			if nNewPrice <= nBudget then
				local n, x, y = nCount + 1, mx + a.x, my + a.y
				local s, q = nSum + a.r, nSq + a.r * a.r
				arPick[n] = a
				Consider(x, y, n, s, q, nNewPrice)
				if n < nDepth then Walk(i, n, x, y, s, q, nNewPrice) end
				arPick[n] = nil
			end
		end
	end
	Walk(1, 0, nX, nY, 0, 0, 0)

	-- Mehr als 3 freie Plaetze (Talente) und noch ausser Reichweite: einfach naeher heran
	if tBest == nil and nSlots > knMaxDepth then
		local nNear = Dist(nX, nY, tGoal.x, tGoal.y)
		for _, a in ipairs(arAdditives) do
			local d = Dist(nX + a.x, nY + a.y, tGoal.x, tGoal.y)
			if a.nPrice <= nBudget and d < nNear then
				nNear = d
				tBest = { nChance = 0, nPrice = a.nPrice, nCount = 1, tFirst = a }
			end
		end
	end
	return tBest
end

return Planner
