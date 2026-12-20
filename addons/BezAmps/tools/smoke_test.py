# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder] [preview.html] [las.json class-id]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads BezAmps against mocked Apollo/window APIs and a fake Carbine AMP wheel, then clicks
# through search, filters, sorting, starring, picking and docking and checks the results.
# Optional: Datacube's las.json (https://data.datacube.nexus/data/las.json) and a class id
# give real AMP names/tooltips (German) for the preview; otherwise a small made-up set is used.
import json, os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

here = os.path.dirname(os.path.abspath(__file__))
root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, '..')
preview = sys.argv[2] if len(sys.argv) > 2 else None
las = sys.argv[3] if len(sys.argv) > 3 else None
las_class = sys.argv[4] if len(sys.argv) > 4 else '7'
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)

def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0', 'bg': el.get('BGColor', ''), 'textcolor': el.get('TextColor', ''),
            'font': el.get('Font', ''), 'center': el.get('DT_CENTER', '0') == '1', 'right': el.get('DT_RIGHT', '0') == '1',
            'wordbreak': el.get('DT_WORDBREAK', '0') == '1',
            'ap': [float(el.get(k, 0)) for k in ('LAnchorPoint', 'TAnchorPoint', 'RAnchorPoint', 'BAnchorPoint')],
            'ao': [int(float(el.get(k, 0))) for k in ('LAnchorOffset', 'TAnchorOffset', 'RAnchorOffset', 'BAnchorOffset')],
            'events': {e.get('Name'): e.get('Function') for e in el if e.tag == 'Event'},
            'children': [conv(c) for c in el if c.tag == 'Control']}

forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'BezAmps.xml')).getroot()}

def tolua(v):
    if isinstance(v, dict):
        t = lua.table()
        for k, x in v.items(): t[k] = tolua(x)
        return t
    if isinstance(v, list):
        t = lua.table()
        for i, x in enumerate(v): t[i + 1] = tolua(x)
        return t
    return v

# Made-up AMPs (ids, names and texts are invented for the test)
AV_ACT, AV_INACT, AV_UNAV, AV_INACC = 2, 3, 0, 1
fixture = [
    (101, 3, 1, 1, 'Kritische Treffer I', 'Erhöht die Chance auf kritische Treffer um 1,5 %.', 0, AV_ACT, 1, 2),
    (102, 3, 1, 1, 'Kritische Treffer II', 'Erhöht die Chance auf kritische Treffer um 1,5 %.', 101, AV_INACT, 2, 2),
    (103, 3, 2, 3, 'Blutrausch', 'Nach einem Kritischen Treffer erhältst du 4 Sek. lang Stärken. Stärken: erhöht verursachten Schaden um 6 %.', 0, AV_INACT, 6, 4),
    (104, 3, 3, 6, 'Zorn der Ahnen', 'Solange dein Fokus über 50 % liegt, verursachst du 9 % mehr Schaden.', 0, AV_UNAV, 10, 6),
    (201, 2, 1, 1, 'Schildkapazität I', 'Erhöht die maximale Schildkapazität um 2 %.', 0, AV_ACT, 1, 3),
    (202, 2, 2, 3, 'Zweiter Wind', 'Unterbrechungen geben dir 3 Sek. lang Unterbrechungsrüstung.', 0, AV_INACT, 6, 5),
    (301, 1, 1, 1, 'Sprintdauer', 'Erhöht die Ausdauer beim Sprinten um 10 %.', 0, AV_INACT, 1, 4),
    (302, 1, 2, 3, 'Flinke Füße', 'Ausweichen gewährt 2 Sek. lang 20 % Bewegungsgeschwindigkeit.', 0, AV_INACT, 6, 2),
    (401, 4, 1, 1, 'Durchschlag I', 'Erhöht Durchschlagschance um 1,5 %.', 0, AV_ACT, 1, 2),
    (402, 4, 2, 3, 'Ärger überwinden', 'ÄRGER heilt dich um 3 % deiner maximalen Gesundheit.', 401, AV_INACT, 6, 4),
    (501, 5, 1, 1, 'PvP-Kraft', 'Erhöht PvP-Offensivkraft um 1 %.', 0, AV_INACC, 1, 3),
    (601, 6, 1, 1, 'PvP-Abwehr', 'Erhöht PvP-Abwehrkraft um 1 %.', 0, AV_INACC, 1, 5),
]
amps = [{'nId': i, 'nCategoryId': c, 'nCategoryTier': t, 'nPowerCost': cost, 'strTitle': n, 'strDescription': d,
         'nEldanAugmentationIdRequired': req, 'eEldanAvailability': av, 'nDisplayRow': row, 'nDisplayColumn': col,
         'bIsCached': False}
        for (i, c, t, cost, n, d, req, av, row, col) in fixture]
real = False
if las:
    data = json.load(open(las, encoding='utf-8'))
    src = data['classes'][las_class]['amps']
    amps = []
    active = set()
    for a in src:
        if a.get('unlock'):
            continue
        amps.append({'nId': a['id'], 'nCategoryId': a['cat'], 'nCategoryTier': a['tier'], 'nPowerCost': a['cost'],
                     'strTitle': a.get('nd') or a['n'], 'strDescription': (a.get('dd') or a.get('d') or '').replace('?', 'X'),
                     'nEldanAugmentationIdRequired': a.get('req') or 0, 'eEldanAvailability': AV_INACT if a['tier'] == 1 else (AV_INACT if a['cat'] <= 3 and a['tier'] == 2 else AV_UNAV),
                     'nDisplayRow': a.get('row') or 1, 'nDisplayColumn': a.get('col') or 1, 'bIsCached': False})
    # some picks so the wheel looks alive: first tier-1 chain in assault/support/utility
    for a in amps:
        if a['nCategoryTier'] == 1 and a['nCategoryId'] in (2, 3) and not a['nEldanAugmentationIdRequired'] and len(active) < 6:
            a['eEldanAvailability'] = AV_ACT; active.add(a['nId'])
    real = True

lua.globals().FORMS = tolua(forms)
lua.globals().REAL_DATA = real
lua.execute(open(os.path.join(here, 'smoke_mock.lua'), encoding='utf-8').read())
lua.globals().AMPS = tolua(amps)
lua.execute(open(os.path.join(root, 'BezAmps.lua'), encoding='utf-8').read())
lua.execute(open(os.path.join(here, 'smoke_play.lua'), encoding='utf-8').read())
errors = lua.globals().ERRORS
print('checks:', lua.globals().CHECKS, 'errors:', errors)
if preview:
    with open(preview, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_HTML)
    print('preview:', preview)
sys.exit(1 if errors else 0)
