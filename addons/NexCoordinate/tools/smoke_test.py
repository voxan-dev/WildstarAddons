#!/usr/bin/env python3
"""Test ohne Spiel: python3 tools/smoke_test.py (braucht: pip install lupa)."""
import os
import sys
import xml.dom.minidom

from lupa.lua51 import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lua = LuaRuntime(unpack_returned_tuples=True)


def load(name):
    with open(os.path.join(ROOT, name), encoding="utf-8") as f:
        lua.execute(f.read())


xml.dom.minidom.parse(os.path.join(ROOT, "NexCoordinate.xml"))
xml.dom.minidom.parse(os.path.join(ROOT, "toc.xml"))
load("tools/mock.lua")
load("Planner.lua")
load("NexCoordinate.lua")
load("Views.lua")

lua.execute(r"""
math.randomseed(1)
ADDON:OnLoad()
DOC.obj[DOC.fn](DOC.obj)
local a = ADDON
local function Run(limit)
	for i = 1, limit or 20000 do
		if not a.strState then return end
		a:OnTick()
	end
	error("laeuft endlos, Zustand " .. tostring(a.strState))
end
local function Queue(goal, n)
	a.arQueue = { { nBaseId = 10, nGoalId = goal, strName = "x", nLeft = n, nTries = 0, nHits = 0 } }
end
local function Count(id) local n = 0 for _, v in ipairs(CRAFTS) do if v == id then n = n + 1 end end return n end

-- Sprachen: gleiche Schluessel wird ueber L() geprueft
for _, l in ipairs({ "de", "en", "fr" }) do
	a:SetLanguage(l)
	for _, k in ipairs({ "add", "start", "stop", "noStart", "help", "hit", "miss" }) do assert(a:L(k) ~= k, k) end
end

a:Open()
assert(#a:GetRecipes(2) == 3, "Grundrezept und zwei Varianten")

-- 100 Treffer auf jede Variante, nur Treffer zaehlen
for _, goal in ipairs({ 11, 12 }) do
	CRAFTS = {}
	Queue(goal, 100)
	a:Start()
	Run(100000)
	assert(Count(goal) == 100, "Treffer: " .. Count(goal))
	print(string.format("Variante %d: 100 Treffer bei %d Versuchen", goal, #CRAFTS))
	assert(#CRAFTS < 200, "Trefferquote zu schlecht")
	assert(#a.arQueue == 0)
end

-- Grundrezept: keine Zutaten
CRAFTS, ADDED = {}, 0
Queue(10, 3) a:Start() Run()
assert(Count(10) == 3 and ADDED == 0)

-- kein Geld: keine Zutat, trotzdem fertigstellen
CRAFTS, ADDED, MONEY = {}, 0, 0
a.bHitsOnly = false
Queue(11, 2) a:Start() Run()
assert(ADDED == 0 and #CRAFTS == 2 and MONEY == 0)
MONEY = 100000000

-- nicht an der Werkbank
STATION = false
Queue(11, 1) a:Start() Run()
assert(a.strStatus == a:L("station")) STATION = true

-- fremde Herstellung offen
CURRENT = { nSchematicId = 99 }
a:Start() Run()
assert(a.strStatus == a:L("other")) CURRENT = nil

-- Server startet nicht: nach Zeit aufgeben
local craft = CraftingLib.CraftItem
CraftingLib.CraftItem = function() end
a:Start() Run(200)
assert(a.strStatus == a:L("noStart")) CraftingLib.CraftItem = craft

-- Fenster zu haelt an, Start macht mit der offenen Herstellung weiter
CRAFTS = {}
a:Start() a:OnTick() a:OnTick()
a.wnd:Close()
assert(a.strState == nil and CURRENT ~= nil)
a:Start() Run()
assert(#CRAFTS == 1 and CURRENT == nil)

-- speichern und laden
Queue(12, 5)
local saved = a:OnSave(2)
a.arQueue = {}
a:OnRestore(2, saved)
assert(a.arQueue[1].nGoalId == 12 and a.arQueue[1].nLeft == 5)

-- Knoepfe
a.tSelected = a:GetRecipes(2)[2]
a:OnCount({ GetName = function() return "Plus10" end })
a:OnAdd()
assert(a.arQueue[2].nLeft == 11)
a:OnQueueUp({ GetData = function() return 2 end })
assert(a.arQueue[1].nLeft == 11)
a:OnQueueRemove({ GetData = function() return 1 end })
assert(#a.arQueue == 1)
-- Knopf in den Standardfenstern: einmal je Fenster, waehlt das Rezept vor
WINDOWS.TradeskillContainerForm = Apollo.LoadForm(nil, "Carbine")
local right = Apollo.LoadForm(nil, "Carbine")
right:SetData({ nSchematicId = 10 })
ADDONS.TradeskillSchematics = { wndMain = { IsValid = function() return true end, FindChild = function() return right end } }
a:Embed()
local btn = WINDOWS.TradeskillContainerForm.children.NexCoordinateButton
a:Embed()
assert(btn and WINDOWS.TradeskillContainerForm.children.NexCoordinateButton == btn)
a.wnd:Close() a.tSelected = nil
a:OnEmbedButton(btn:FindChild("Open"))
assert(a.wnd:IsShown() and a.tSelected.nGoalId == 10)
-- Leiste im Rezeptfenster: Variante waehlen, Anzahl, in die Warteschlange
local preview = Apollo.LoadForm(nil, "Carbine")
ADDONS.TradeskillSchematics.wndMain.FindChild = function(_, n) if n == "RightSide" then return right end return preview end
a.arQueue, a.nCount = {}, 1
a:Embed()
assert(preview.children.NexCoordinateBar and #a.tBar.arChoices == 3)
a:OnBarVariant() a:OnBarCount({ GetName = function() return "Plus" end }) a:OnBarAdd()
assert(a.arQueue[1].nGoalId == 11 and a.arQueue[1].nLeft == 2)
assert(a:GetChance(a.arQueue[1]) > 0.5 and a:GetCanMake(a.arQueue[1]) == 5)
local mats = a:GetMaterials()
assert(mats[1].nNeed == 4 and mats[1].nExpect >= 4)
a:OnMaterials() a:OnResults()
a.arResults = {}
a:Start() Run()
assert(#a.arResults >= 2 and a.arResults[1].bHit and #a.arResults[1].arAdds > 0)
a:OnResults() a:OnResults() a:OnListClear()
assert(#a.arResults == 0)
right:SetData({ nSchematicId = 999 })
a:Embed()
assert(preview.children.NexCoordinateBar == nil)
a:OnLang() a:OnCatalyst() a:OnHitsCheck({ IsChecked = function() return true end })
""")
print("smoke test ok")
