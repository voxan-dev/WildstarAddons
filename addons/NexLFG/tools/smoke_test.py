# Test ohne Spiel:  python3 tools/smoke_test.py [vorschau.html] [de|en|fr] [queue|entries|finder]
# Braucht: pip install lupa  (führt das Addon in Lua 5.1 aus wie der Client)
# Lädt NexLFG gegen eine nachgebaute Client-API, spielt den Server der Spielsuche und prüft, was im
# Fenster steht. Mit einem Dateinamen schreibt es das Fenster zusätzlich als HTML-Vorschau.
import json, os, sys, xml.etree.ElementTree as ET
from html import escape
import re
import lupa.lua51 as lupa51

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PREVIEW = sys.argv[1] if len(sys.argv) > 1 else None
LANG = {'en': 1, 'de': 2, 'fr': 3}[sys.argv[2] if len(sys.argv) > 2 else 'de']
TAB = sys.argv[3] if len(sys.argv) > 3 else 'queue'
errors = 0


def check(what, got, want):
    global errors
    if got != want:
        errors += 1
        print(f'FEHLER {what}: {got!r}, erwartet {want!r}')


def read(name):
    with open(os.path.join(ROOT, name), encoding='utf-8') as f:
        return f.read()


FORMS = {f.get('Name'): f for f in ET.fromstring(read('NexLFG.xml').split('?>', 1)[1])}
KEYS = ('L', 'T', 'R', 'B')


class Win:
    """Ein Fenster des Clients: nur die Methoden, die das Addon benutzt."""

    def __init__(self, el, parent=None):
        self.el, self.parent, self.name = el, parent, el.get('Name')
        self.shown, self.text = el.get('Visible', '1') != '0', el.get('Text', '')
        self.tip, self.valid = '', True
        self.color, self.checked, self.enabled, self.data, self.aml = el.get('TextColor'), False, True, None, None
        self.ap = [float(el.get(k + 'AnchorPoint', 0)) for k in KEYS]
        self.ao = [float(el.get(k + 'AnchorOffset', 0)) for k in KEYS]
        self.kids = [Win(c, self) for c in el if c.tag == 'Control']

    def GetName(self): return self.name
    def IsValid(self): return self.valid
    def Destroy(self):
        self.valid = False
        if self.parent:
            self.parent.kids.remove(self)

    def FindChild(self, name):
        if ':' in name:
            first, rest = name.split(':', 1)
            hit = self.FindChild(first)
            return hit and hit.FindChild(rest)
        for c in self.kids:
            hit = c if c.name == name else c.FindChild(name)
            if hit:
                return hit

    def rect(self):
        l, t, r, b = self.parent.rect() if self.parent else (0, 0, 800, 900)
        x = [l + (r - l) * self.ap[0] + self.ao[0], t + (b - t) * self.ap[1] + self.ao[1],
             l + (r - l) * self.ap[2] + self.ao[2], t + (b - t) * self.ap[3] + self.ao[3]]
        return x

    def SetText(self, v): assert isinstance(v, str), (self.name, v); self.text = v
    def GetText(self): return self.text
    def SetAML(self, v): ET.fromstring('<R>' + v + '</R>'); self.aml = v
    def SetTooltip(self, v): assert isinstance(v, str), (self.name, v); self.tip = v
    def SetTextColor(self, v): self.color = v
    def SetBGColor(self, v): self.bg = v
    def SetCheck(self, v): assert isinstance(v, bool), (self.name, v); self.checked = v
    def IsChecked(self): return self.checked
    def Enable(self, v): self.enabled = v
    def Show(self, v, *_): assert isinstance(v, bool), (self.name, v); self.shown = v
    def IsShown(self): return self.shown
    def Invoke(self): self.shown = True
    def Close(self): self.shown = False
    def SetData(self, v): self.data = v
    def GetData(self): return self.data
    def GetParent(self): return self.parent
    def GetAnchorOffsets(self): return tuple(self.ao)
    def SetAnchorOffsets(self, *v): self.ao = list(v)
    def GetVScrollPos(self): return 0
    def SetVScrollPos(self, _v): pass
    def DestroyChildren(self): self.kids = []
    def GetChildren(self): return lua.table_from(self.kids)

    def ArrangeChildrenVert(self, _v):
        y = 0
        for c in self.kids:
            h = c.ao[3] - c.ao[1]
            c.ao[1], c.ao[3] = y, y + h
            y += h


lua = lupa51.LuaRuntime(unpack_returned_tuples=True)
G = lua.globals()
main = {}


def load_form(_doc, name, parent, _handler):
    w = Win(FORMS[name], parent)
    if parent:
        parent.kids.append(w)
    else:
        main['w'] = w
    return w


G.PY_LoadForm, G.LANG = load_form, LANG
lua.execute('''
function require() end
XmlDoc = { CreateFromFile = function()
  return { RegisterCallback = function(self, fn, o) DOC = { fn, o } end, IsLoaded = function() return true end }
end }
Apollo = {
  RegisterAddon = function(o) ADDON = o end, LoadForm = PY_LoadForm, -- wie im Client: unter "MatchMaker" liefert GetAddon eines der beiden anderen Objekte ohne Liste
  GetAddon = function(s) return s == "MatchMaker" and { tWndRefs = {} } or nil end,
  FindWindowByName = function(s) return BYNAME and s == "MatchMakerForm" and FINDERWND or nil end,
  RegisterSlashCommand = function(_, fn, o) assert(o[fn]) end,
  RegisterEventHandler = function(_, fn, o) assert(o[fn], fn) end,
  GetConsoleVariable = function() return LANG end,
}
ApolloTimer = { Create = function(_, _, fn, o) return {} end }
function Event_FireGenericEvent() end
function Print() end
GameLib = {
  GetPlayerUnit = function() return { GetName = function() return "Ich" end, GetLevel = function() return 50 end, GetClassId = function() return 1 end } end,
  CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
  CodeEnumAddonSaveLevel = { Account = 2, Character = 4 },
}
GroupLib = {}
CHAT = { GetName = function() return "NexLFG" end, Send = function() end }
ChatSystemLib = { GetChannels = function() return { CHAT } end, ChatChannel_System = 2, PostOnChannel = function() end }
-- Der Kanal zum Server
SENT, JOINS, READY = {}, 0, false
ICCommLib = {
  CodeEnumICCommChannelType = { Global = 1 }, CodeEnumICCommJoinResult = { BadName = 4, Join = 5 },
  JoinChannel = function(name, eType)
    assert(name == "BezgelorLFG" and eType == 1)
    JOINS = JOINS + 1
    CHANNEL = {
      IsReady = function() return READY end,
      SetJoinResultFunction = function(_, fn, o) assert(o == ADDON and o[fn]); ON_JOIN = fn end,
      SetReceivedMessageFunction = function(_, fn, o) assert(o == ADDON and o[fn]); ON_MESSAGE = fn end,
      SendMessage = function(_, s) SENT[#SENT + 1] = s; return #SENT end,
    }
    return CHANNEL
  end,
}
function BOOT() ADDON:OnLoad(); DOC[2][DOC[1]](DOC[2]) end
function TICK(n) for _ = 1, n do ADDON:OnTick() end end
function JOINED(e) ADDON[ON_JOIN](ADDON, CHANNEL, e) end
function SERVER(s) ADDON[ON_MESSAGE](ADDON, CHANNEL, s, "Bezgelor") end
''')


def boot(state='', shown=True):
    for f in ('Locale.lua', 'Json.lua', 'NexLFG.lua'):
        lua.execute(read(f))
    lua.execute('SENT, JOINS, READY = {}, 0, false')
    lua.execute('BOOT()')
    if shown:
        lua.execute('ADDON:OnToggle()')
    lua.execute(state)
    return main['w']


def row(world, name, typ, players, waited, roles=None, veteran=False, map_id=0):
    r = {'map': map_id or world, 'world': world, 'name': name, 'type': typ, 'veteran': veteran,
         'players': players, 'waited': waited}
    if roles:  # wie der Server: {'tank+dps': 1} und dazu die Summen je Rolle
        r['offers'] = roles
        for n in ('tank', 'healer', 'dps'):
            r[n] = sum(c for k, c in roles.items() if n in k.split('+'))
    return r


def reply(players, rows):
    # wie der Server: reines ASCII, alles andere als \u-Escape
    G.SERVER(json.dumps({'v': 1, 're': 1, 'ok': True, 'lines': [], 'data': {'players': players, 'maps': rows}}))


ROWS = [
    row(382, "Stormtalon's Lair", 1, 5, 400, {'dps': 4, 'tank+dps': 1}),
    row(1336, 'Ruins of Kel Voreth', 1, 6, 1260, {'tank': 2, 'healer': 1, 'dps': 3}, veteran=True),
    row(1263, 'Skullcano', 1, 2, 30, {'dps': 1, 'healer+dps': 1}),
    row(3404, 'Evil from the Éther “X” 😀', 8, 3, 95),
    row(1393, 'War of the Wilds', 12, 1, 4000, {'tank+dps': 1}),
]

w = boot()
find = lambda n: w.FindChild(n)
if LANG == 2:
    # Beitritt und erste Frage
    G.TICK(1)
    check('Beitritte', G.JOINS, 1)
    check('vor der Antwort', len(G.SENT), 0)
    check('Reiter ohne Zahlen', find('TabQueue').text, 'In der Spielsuche (–)')
    lua.execute('ADDON:OnTabQueue()')
    check('lädt', find('Empty').text, 'Frage den Server ...')
    G.JOINED(5)
    check('Frage', json.loads(G.SENT[1]), {'v': 1, 'id': 1, 'op': 'queue.status'})
    check('Frage passt ins Upload-Budget', len(G.SENT[1]) <= 96, True)

    # Zeilen: Sortierung, Namen, Rollen, Fehlendes
    reply(9, ROWS)
    check('Reiter', find('TabQueue').text, 'In der Spielsuche (9)')
    rows = find('QueueList').kids
    cell = lambda r, n: r.FindChild(n).text
    check('Zeilen', [(cell(r, 'Count'), cell(r, 'Content')) for r in rows],
          [('6', 'Kel Voreth (Veteran)'), ('5', 'Sturmkralles Hort'), ('3', 'Evil from the Éther “X” 😀'),
           ('2', 'Schädelvulkan'), ('1', 'Krieg der Wildnis (Prime)')])
    check('Fehlt', [cell(r, 'Missing') for r in rows],
          ['Alle Rollen dabei', 'Gesucht: Heiler', '', 'Gesucht: Tank, 2 DD', 'Gesucht: Heiler, 3 DD'])
    check('Wartezeit', [cell(r, 'Wait') for r in rows],
          ['längste Wartezeit 21 min', 'längste Wartezeit 6 min', 'längste Wartezeit 1 min',
           'wartet seit unter 1 min', 'längste Wartezeit 1 h 6 min'])
    # Der Client verschluckt Leerraum zwischen den Tags, also auch hier
    shown = lambda r: re.sub('<[^>]*>', '', re.sub(r'>\s+<', '><', r.FindChild('Roles').aml))
    check('Rollen', [shown(r) for r in rows if r.FindChild('Roles').aml],
          ['2 Tank · 1 Heiler · 3 DD', '4 DD · 1 Tank/DD', '1 DD · 1 Heiler/DD', '1 Tank/DD'])

    # Jeder Spieler füllt nur einen Platz
    for roles, want in (({'healer+dps': 1}, 'Gesucht: Tank, 3 DD'),
                        ({'healer+dps': 5}, 'Gesucht: Tank'),
                        ({'tank+dps': 2}, 'Gesucht: Heiler, 2 DD'),
                        ({'tank': 1, 'tank+dps': 1}, 'Gesucht: Heiler, 2 DD'),
                        ({'tank': 1, 'healer+dps': 4}, 'Alle Rollen dabei'),
                        ({'tank+healer+dps': 1}, 'Gesucht: Heiler, 3 DD'),
                        ({'tank+healer+dps': 5}, 'Alle Rollen dabei')):
        reply(1, [row(382, '', 1, sum(roles.values()), 0, roles)])
        check(f'Fehlt bei {roles}', cell(find('QueueList').kids[0], 'Missing'), want)
    reply(6, [row(382, '', 1, 6, 0, {'tank': 1, 'healer': 1, 'dps': 2, 'tank+dps': 1, 'healer+dps': 1}), ROWS[0]])
    tall = find('QueueList').kids[0]
    check('zwei Rollenzeilen', shown(tall).replace('DD1', 'DD|1'), '1 Tank · 1 Heiler · 2 DD|1 Tank/DD · 1 Heiler/DD')
    check('höhere Zeile', (tall.ao[3] - tall.ao[1], find('QueueList').kids[1].ao[1]), (76, 76))
    old = row(382, '', 1, 2, 0, {'tank': 1, 'dps': 1})
    del old['offers']
    reply(2, [old])
    check('Server ohne offers', shown(find('QueueList').kids[0]), '1 Tank · 1 DD')
    reply(9, ROWS)
    rows = find('QueueList').kids
    check('ohne Rollen', rows[2].FindChild('Roles').aml, None)
    check('kein Hinweis', find('Empty').shown, False)
    check('sichtbare Liste', (find('EntryList').shown, find('QueueList').shown), (False, True))

    # Filter auf den gewählten Inhalt (Vorgabe: Sturmkralles Hort)
    lua.execute('ADDON.bFilter = true; ADDON:RedrawLists()')
    check('Filter', [cell(r, 'Content') for r in find('QueueList').kids], ['Sturmkralles Hort'])
    lua.execute('ADDON.tMine.strContent = "GA"; ADDON:RedrawLists()')
    check('Filter leer', find('Empty').text, 'Für den gewählten Inhalt sucht gerade niemand.')
    lua.execute('ADDON.bFilter = false; ADDON.tMine.strContent = "STL"')

    # Fehler und Unsinn lassen die alten Zahlen stehen
    for bad in ('{"v":1,"re":2,"ok":false,"error":{"code":"throttled"}}', '{oops', '', '[1,2', '{"ok":true}'):
        G.SERVER(bad)
    check('nach Fehlern', find('TabQueue').text, 'In der Spielsuche (9)')

    # Takt: alle 10 s eine Frage, geschlossen keine; ohne Antwort verschwinden die Zahlen
    before = len(G.SENT)
    G.TICK(20)
    check('Fragen in 20 s', len(G.SENT) - before, 2)
    G.TICK(10)
    check('veraltet', (find('TabQueue').text, find('Empty').text),
          ('In der Spielsuche (–)', 'Der Server antwortet nicht.'))
    reply(0, [])
    check('niemand', find('Empty').text, 'Gerade ist niemand in der Spielsuche.')
    lua.execute('ADDON:OnClose()')
    before = len(G.SENT)
    G.TICK(60)
    check('Fragen bei geschlossenem Fenster', len(G.SENT) - before, 0)

    # Der alte Reiter
    lua.execute('ADDON:OnToggle(); ADDON:OnTabEntries()')
    check('Einträge', (find('TabEntries').text, find('Empty').text, find('EntryList').shown),
          ('Einträge (0)', 'Noch keine Einträge.', True))

    # Älterer Server, stummer Server, nach /reloadui, totes Kanal-Objekt, Client ohne ICComm
    w = boot('ADDON:OnTabQueue(); TICK(1); JOINED(4); TICK(60)')
    check('alter Server', (find('Empty').text, G.JOINS, len(G.SENT)),
          ('Dieser Server liefert keine Zahlen zur Spielsuche.', 1, 0))
    w = boot('ADDON:OnTabQueue(); TICK(12)')
    check('stummer Server', find('Empty').text, 'Der Server antwortet nicht.')
    G.READY = True
    G.TICK(1)
    check('antwortet doch noch', len(G.SENT), 1)
    w = boot('READY = true; TICK(2)')
    check('Kanal schon offen', len(G.SENT), 1)
    w = boot('READY = true; TICK(2); CHANNEL.SendMessage = nil; TICK(10); TICK(3)')
    check('totes Objekt', (G.JOINS, len(G.SENT)), (2, 2))
    w = boot('OLD = ICCommLib; ICCommLib = nil; ADDON:OnTabQueue(); TICK(3); ICCommLib = OLD')
    check('ohne ICComm', find('Empty').text, 'Dieser Server liefert keine Zahlen zur Spielsuche.')


# Der Contentfinder des Spiels, nachgebaut: nur Fenster, die NexLFG anfasst, mit den Maßen des Clients.
def finder(entries, announce=True):
    """entries: [(Name, Welt, Typ, Veteran, Fensterart)]; Abenteuer stecken eine Ebene tiefer."""
    def box(name, *kids, a='0 0 1 1', o='0 0 0 0', **kw):
        e = ET.Element('Control', Name=name, Class='Window', **kw)
        for k, x, y in zip(KEYS, a.split(), o.split()):
            e.set(k + 'AnchorPoint', x), e.set(k + 'AnchorOffset', y)
        e.extend(kids)
        return e

    def entry(kind):
        return box(kind, box('MatchBtn', Base='BK3:btnMetal_ExpandMenu_NoNav', Font='DefaultButton'), box('SelectMatch', a='0 .5 0 .5', o='6 -19 39 20'),
                   a='0 0 1 0', o='5 0 -5 40')

    plain = [entry(e[4]) for e in entries if e[2] != 2]
    deep = [entry(e[4]) for e in entries if e[2] == 2]
    if deep:
        plain.append(box('MatchSelectionParent', box('MatchSelection', o='0 0 -900 -900'), box('MatchEntries', *deep, o='0 35 0 0'),
                         a='0 0 1 0', o=f'0 0 0 {35 + 40 * len(deep)}'))
    tree = box('MatchMakerForm', box('TabContent', box('MatchContent', box('Controls', box('MasterList',
               box('RandomSelection', box('MatchSelection'), a='0 0 1 0', o='0 0 0 63'),
               box('MatchTypeContainer', box('ListDropdown', a='0 0 1 0', o='5 5 -5 42'), box('MatchEntries', *plain, o='0 41 0 -6'), a='0 0 1 0', o='0 0 0 330'))),
               box('MatchTypeInfo', box('TextContainer')), box('QueueBlocker', Visible='0', BGColor='UI_AlphaPercent90')),
               ), a='0 0 0 0', o='0 0 319 400')
    w = Win(tree)
    rows = []

    def walk(p, depth=0):
        for c in p.kids:
            if c.name in ('MatchSelection', 'PrimeLevelMatchSelection') and c.kids:
                rows.append(c)
            walk(c)
    walk(w)
    order = [e for e in entries if e[2] != 2] + [e for e in entries if e[2] == 2]
    for r, (name, world, typ, vet, _) in zip(rows, order):
        b = r.FindChild('MatchBtn')
        b.text = name
        b.data = lua.eval('function(n, t, v, s) return { GetInfo = function() return { nGameId = n, eMatchType = t, strName = s } end, IsVeteran = function() return v end } end')(world, typ, vet, name)
    for c in ('MasterList', 'MatchEntries'):
        w.FindChild(c).ArrangeChildrenVert(0)
    deep_box = w.FindChild('MatchSelectionParent')
    if deep_box:
        deep_box.FindChild('MatchEntries').ArrangeChildrenVert(0)
    G.FINDERWND = w
    if announce:
        lua.execute('ADDON:OnWindowManagementAdd({ wnd = FINDERWND, strName = "Content Finder" })')
    return rows


FINDER_ROWS = [("Stormtalon's Lair (20-50)", 382, 1, False, 'MatchSelection'), ('Ruins of Kel Voreth (25-50)', 1336, 1, False, 'MatchSelection'),
               ('Skullcano (35-50)', 1263, 1, False, 'MatchSelection'), ('Walatiki Temple', 797, 0, False, 'MatchSelection'),
               ('War of the Wilds', 1393, 2, True, 'MatchSelection'), ('War of the Wilds (25-50)', 1393, 2, False, 'MatchSelection')]
FINDER_BOARD = [row(382, '', 1, 3, 400, {'tank': 1, 'dps': 2}, map_id=10), row(382, '', 10, 4, 0, {'dps': 4}, veteran=True, map_id=123),
                row(1263, '', 1, 5, 30, {'tank': 1, 'healer+dps': 4}, map_id=8), row(1393, '', 2, 1, 95, {'healer+dps': 1}, map_id=55),
                row(797, '', 0, 1, 0, map_id=27), row(797, '', 0, 2, 0, map_id=28)]
if LANG == 2:
    badge = lambda r: (lambda b: b and b.text)(r.FindChild('NexLFGBadge'))
    w = boot('ADDON:OnWindowManagementAdd({ strName = "x" }); TICK(1)', shown=False)
    check('nichts offen', G.JOINS, 0)
    rows = finder(FINDER_ROWS)
    lua.execute('TICK(1); JOINED(5)')
    check('Frage nur für den Contentfinder', len(G.SENT), 1)
    reply(12, FINDER_BOARD)
    check('Contentfinder', [badge(r) for r in rows], ['3', None, '5', None, None, '1'])
    check('Tooltip', rows[0].FindChild('MatchBtn').tip,
          '3 in der Spielsuche\n1 Tank, 2 DD\nGesucht: Heiler, 1 DD\nlängste Wartezeit 6 min')
    check('Farben', [rows[i].FindChild('NexLFGBadge').color == rows[2].FindChild('NexLFGBadge').color for i in (0, 5)], [False, False])
    G.TICK(3)
    check('kein zweites Abzeichen', [len([k for k in r.FindChild('MatchBtn').kids if k.name == 'NexLFGBadge']) for r in rows], [1, 0, 1, 0, 0, 1])
    # Selbst angemeldet: die Sperrfläche bleibt, wird aber heller; die Beschreibung darunter weicht der Meldung
    blocker, about = G.FINDERWND.FindChild('QueueBlocker'), G.FINDERWND.FindChild('MatchTypeInfo:TextContainer')
    shade = lambda: (blocker.shown, blocker.bg, about.shown)
    check('nicht angemeldet', shade(), (False, 'UI_AlphaPercent90', True))
    blocker.shown = True
    G.TICK(1)
    check('angemeldet', shade(), (True, 'UI_AlphaPercent40', False))
    lua.execute('ADDON:OnSlashCommand("lfg", "finder aus")')
    check('angemeldet, ausgeschaltet', shade(), (True, 'UI_AlphaPercent90', True))
    lua.execute('ADDON:OnSlashCommand("lfg", "finder an")')
    check('wieder an', shade(), (True, 'UI_AlphaPercent40', False))
    blocker.shown = False
    G.TICK(1)
    check('abgemeldet', shade(), (False, 'UI_AlphaPercent90', True))
    reply(1, FINDER_BOARD[2:3])
    check('niemand mehr', (badge(rows[0]), rows[0].FindChild('MatchBtn').tip, badge(rows[2])), (None, '', '5'))
    lua.execute('ADDON:OnSlashCommand("lfg", "finder aus")')
    check('ausgeschaltet', [badge(r) for r in rows], [None] * 6)
    before = len(G.SENT)
    G.TICK(30)
    check('aus: keine Fragen', len(G.SENT) - before, 0)
    lua.execute('ADDON:OnSlashCommand("lfg", "finder an")')
    reply(5, FINDER_BOARD[2:3])
    # Reiter gewechselt: der Contentfinder baut die Zeilen neu, das Abzeichen kommt in der nächsten Sekunde wieder
    rows[2].FindChild('NexLFGBadge').Destroy()
    G.TICK(1)
    check('nach Neuaufbau', badge(rows[2]), '5')
    G.TICK(26)
    check('veraltet im Contentfinder', badge(rows[2]), None)
    G.FINDERWND.Destroy()
    before = len(G.SENT)
    G.TICK(30)
    check('Contentfinder zu: keine Fragen', len(G.SENT) - before, 0)
    # Prime: eigene Zeilenart, eigener Typ
    rows = finder([('Stormtalon (Prime 3)', 382, 10, True, 'PrimeLevelMatchSelection'), ('Kaputt', 1, 1, False, 'MatchSelection')])
    rows[1].FindChild('MatchBtn').data = lua.eval('{}')
    lua.execute('ADDON:UpdateFinder()')
    G.TICK(1)
    reply(12, FINDER_BOARD)
    check('Prime', badge(rows[0]), '4')
    # Ohne die Meldung findet es sein Fenster über den Namen
    G.FINDERWND.Destroy()
    rows = finder(FINDER_ROWS, announce=False)
    G.BYNAME = True
    G.TICK(1)
    check('über den Namen', badge(rows[2]), '5')
    G.FINDERWND.Destroy()
    # nGameId als Karten-ID oder etwas Unbekanntes mit passendem Namen
    rows = finder([('A', 8, 1, False, 'MatchSelection'), ('Skullcano', 99999, 1, False, 'MatchSelection'), ('B', 99999, 1, False, 'MatchSelection')])
    reply(5, [dict(FINDER_BOARD[2], name='Skullcano')])
    check('Karten-ID und Name', [badge(r) for r in rows], ['5', '5', None])
    lua.execute('Print = function(s) LINE = s end; ChatSystemLib.PostOnChannel = function(_, s) LINE = s end; ADDON:OnSlashCommand("lfg", "finder")')
    check('Zustand', 'window found' in G.LINE and 'rows 3, marked 2, id/type 8/1, error -' in G.LINE, True)
    G.FINDERWND.Destroy()
    G.BYNAME = None

# In jeder Sprache dieselben Texte
lua.execute('''
MISSING = ""
for strLang, t in pairs(NexLFGLocale.tStrings) do
  for k in pairs(NexLFGLocale.tStrings.en) do if t[k] == nil then MISSING = MISSING .. strLang .. "." .. k .. " " end end
end''')
check('fehlende Texte', G.MISSING, '')

if PREVIEW:
    w = boot('ADDON.tMine.strContent = "STL"; TICK(1); JOINED(5)')
    rows = [row(382, '', 1, 5, 400, {'dps': 4, 'tank+dps': 1}),
            row(1336, '', 1, 6, 1260, {'tank': 1, 'healer': 1, 'dps': 2, 'tank+dps': 1, 'healer+dps': 1}, veteran=True),
            row(1263, '', 1, 1, 30, {'healer+dps': 1}), row(3404, 'Evil from the Ether', 8, 3, 95),
            row(1393, '', 2, 1, 4000, {'tank': 1})]
    reply(10, rows)
    lua.execute('ADDON:OnTabQueue()' if TAB != 'entries' else 'ADDON:OnTabEntries()')
    if TAB == 'finder':
        finder(FINDER_ROWS)
        reply(12, FINDER_BOARD)
        w = G.FINDERWND
    COL = {'UI_WindowTitleYellow': '#ffd24a', 'UI_TextHoloTitle': '#9fe2ff', 'UI_TextHoloBody': '#b9ccd6'}
    out = ['<!DOCTYPE html><meta charset="utf-8"><style>body{margin:0;width:800px;height:900px;background:'
           'linear-gradient(#1c2836,#121c25);font:14px Inter,"DejaVu Sans",sans-serif;color:#fff}'
           'div{position:absolute;box-sizing:border-box;overflow:hidden;white-space:pre;display:flex;align-items:center}</style>']

    def draw(win, clip):
        if not win.shown:
            return
        l, t, r, b = win.rect()
        if clip and (t < clip[1] - 1 or b > clip[3] + 1):
            return
        e, css, txt = win.el, '', escape(win.text)
        base, font = e.get('Base', ''), e.get('Font', '')
        if e.get('Sprite', '').endswith('Framing_2'):
            css = 'border:2px solid #4fb4d8;border-radius:8px;background:#0b0f1a;'
        elif 'InsetSimple' in e.get('Sprite', '') or e.get('Class') == 'EditBox':
            css = 'border:1px solid #1f4a63;border-radius:3px;background:%s;' % ('#0e2636' if win.name.endswith('Row') else '#04080f')
        elif 'btnHolo_Check' in base:
            txt = '<b style="display:inline-block;vertical-align:-2px;width:15px;height:15px;border:1px solid #4fb4d8;border-radius:2px;margin:0 6px 0 2px;color:#7fffb9;line-height:14px;text-align:center">%s</b>' % ('✓' if win.checked else '') + txt
        elif 'ListView' in base:
            css = 'border:1px solid #4fb4d8;border-radius:3px;background:%s;' % ('#1b4a6d' if win.checked else '#0d1824')
        elif base:
            css = 'border:1px solid #4fb4d8;border-radius:4px;background:%s;' % ('#7d2229' if 'Red' in base else '#1d5f85')
        if win.aml:
            txt = re.sub(r'<T [^>]*TextColor="ff(\w+)">', r'<span style="color:#\1">', win.aml).replace('</T>', '</span>')
            txt = re.sub('</?P>', '', txt.replace('</P><P>', '<br>'))
        col = COL.get(win.color) or ('#' + win.color[2:] if re.fullmatch('[0-9a-f]{8}', win.color or '') else '#fff')
        size = 26 if 'HeaderLarge' in font else 21 if 'Header' in font else 12 if 'Small' in font else 14
        css += 'color:%s;font-size:%dpx;%s%s' % (col, size, 'font-weight:600;' if '_B' in font or 'Header' in font or 'Button' in font else '',
                                                 'justify-content:center;' if e.get('DT_CENTER') == '1' else '')
        if win.name == 'CloseBtn':
            txt, css = '✕', css + 'justify-content:center;'
        out.append(f'<div style="left:{l}px;top:{t}px;width:{r-l}px;height:{b-t}px;{css}"><span>{txt}</span></div>')
        for c in win.kids:
            draw(c, win.rect() if e.get('VScroll') == '1' else clip)

    draw(w, None)
    with open(PREVIEW, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out))

print('Fehler:', errors)
sys.exit(1 if errors else 0)
