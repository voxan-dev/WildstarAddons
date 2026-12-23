# Smoke-Test ohne Spiel:  python3 tools/smoke_test.py [--iml ORDNER]
# Braucht: pip install lupa   (fuehrt die Addons in Lua 5.1 aus wie der Client)
#
# Laedt NexSuite (alle Scripts und Formulare aus der toc.xml) gegen die nachgebaute Client-API in
# smoke_mock.lua und spielt die Szenarien aus smoke_play.lua durch, jedes in einer frischen Lua-Umgebung:
#   main      Interface-Menue vorhanden: Suite-Eintrag, Gruppen, Popup, Suche, Module an/aus,
#             Speichern/Laden, Optionsfenster
#   replaced  Interface-Menue durch ein anderes Addon ersetzt: nur der eigene Eintrag
#   legacy    altes Einzel-Addon NexItemAdd noch installiert: Modul bleibt aus
#   bridge    Bruecken-Version von NexItemAdd: Einstellungen werden uebernommen
#   late      Interface-Menue laedt erst nach der Suite
#   template  docs/ModuleTemplate.lua als zusaetzliches Modul
#   groupdots Modul Gruppenpunkte an einer nachgebauten MiniMap: Punkte, Farben, Haken weg beim Ausschalten
#   groupdots-bridge  echte Bruecken-Version addons/NexGroupDots reicht Einstellungen weiter
#   lang      Sprachen: Schluesselgleichheit de/en/fr, Erkennung, /ns lang, Knopf, Module, Bruecke
# Mit --iml ORDNER wird statt des Nachbaus das echte InterfaceMenuList aus dem Client geladen
# (Ordner mit toc.xml, InterfaceMenuList.lua/.xml, selbst aus ClientData entpackt; nicht ins Repo).
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

HERE = os.path.dirname(os.path.abspath(__file__))
SUITE = os.path.dirname(HERE)
args = sys.argv[1:]
iml_dir = os.path.join(HERE, 'mock_iml')
if '--iml' in args:
    iml_dir = args[args.index('--iml') + 1]


def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0',
            'events': [{'name': e.get('Name'), 'fn': e.get('Function')} for e in el if e.tag == 'Event'],
            'children': [conv(c) for c in el if c.tag == 'Control']}


def run(scenario, with_iml=True, legacy=None, legacy_dir=None):
    lua = lupa51.LuaRuntime(unpack_returned_tuples=True)

    def tolua(v):
        if isinstance(v, dict):
            t = lua.table()
            for k, x in v.items():
                t[k] = tolua(x)
            return t
        if isinstance(v, list):
            t = lua.table()
            for i, x in enumerate(v):
                t[i + 1] = tolua(x)
            return t
        return v

    lua.execute(open(os.path.join(HERE, 'smoke_mock.lua'), encoding='utf-8').read())
    forms = {}
    G = lua.globals()

    def load_addon(root, folder):
        toc = ET.parse(os.path.join(folder, 'toc.xml')).getroot()
        for f in toc.findall('Form'):
            path = f.get('Name')
            forms[root + '|' + path] = {x.get('Name'): conv(x) for x in ET.parse(os.path.join(folder, path)).getroot() if x.tag == 'Form'}
        G.FORMS = tolua(forms)
        for s in toc.findall('Script'):
            G.CURRENT_ROOT = root
            src = open(os.path.join(folder, s.get('Name')), encoding='utf-8').read()
            lua.execute(src)

    G.FORMS = tolua({})
    if with_iml and scenario != 'late':
        load_addon('InterfaceMenuList', iml_dir)
    if legacy:
        G.CURRENT_ROOT = 'NexItemAdd'
        lua.execute(legacy)
    if legacy_dir:
        load_addon('NexGroupDots', legacy_dir)
    load_addon('NexSuite', SUITE)
    if scenario == 'template':
        G.CURRENT_ROOT = 'NexSuite'
        lua.execute(open(os.path.join(SUITE, 'docs', 'ModuleTemplate.lua'), encoding='utf-8').read())
    if scenario == 'late':
        G.LATE_IML = lua.eval('function() end')
        G.LOAD_LATE_IML = lambda: load_addon('InterfaceMenuList', iml_dir)
    G.SCENARIO = scenario
    lua.execute(open(os.path.join(HERE, 'smoke_play.lua'), encoding='utf-8').read())
    return G.ERRORS


LEGACY = '''
local Old = { strName = "NexItemAdd" }
function Old:OnLoad() end
Apollo.RegisterAddon(Old, false, "", {})
'''
BRIDGE = '''
local Bridge = { bNexSuiteBridge = true }
function Bridge:OnLoad() end
function Bridge:OnRestore(eLevel, tData)
  local suite = Apollo.GetAddon("NexSuite")
  if suite and suite.ImportLegacy then suite:ImportLegacy("NexItemAdd", eLevel, tData) end
end
Apollo.RegisterAddon(Bridge, false, "", {})
'''

total = 0
for name, kw in [('main', {}), ('replaced', {'with_iml': False}), ('legacy', {'legacy': LEGACY}),
                 ('bridge', {'legacy': BRIDGE}), ('late', {}), ('template', {}),
                 ('groupdots', {}), ('groupdots-bridge', {'legacy_dir': os.path.join(SUITE, '..', 'NexGroupDots')}),
                 ('lang', {'legacy_dir': os.path.join(SUITE, '..', 'NexGroupDots')})]:
    print('== ' + name)
    total += run(name, **kw)
print('errors:', total)
sys.exit(1 if total else 0)
