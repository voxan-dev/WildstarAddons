# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder] [preview.html]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads NexMeter against mocked Apollo/window APIs, plays a short group fight (damage, pet,
# heals, damage taken, threat list), checks the numbers and, if asked, writes an HTML preview
# of both windows as the mock drew them.
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..')
preview = sys.argv[2] if len(sys.argv) > 2 else None
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)

def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0', 'bg': el.get('BGColor', ''), 'textcolor': el.get('TextColor', ''), 'sprite': el.get('Sprite', ''),
            'ap': [float(el.get(k, 0)) for k in ('LAnchorPoint', 'TAnchorPoint', 'RAnchorPoint', 'BAnchorPoint')],
            'ao': [int(float(el.get(k, 0))) for k in ('LAnchorOffset', 'TAnchorOffset', 'RAnchorOffset', 'BAnchorOffset')],
            'children': [conv(c) for c in el if c.tag == 'Control']}

forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'NexMeter.xml')).getroot()}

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

lua.globals().FORMS = tolua(forms)
lua.globals().XML_HANDLERS = tolua(sorted({e.get('Function') for e in ET.parse(os.path.join(root, 'NexMeter.xml')).iter('Event')}))
lua.execute(open(os.path.join(os.path.dirname(__file__), 'smoke_mock.lua'), encoding='utf-8').read())
lua.execute(open(os.path.join(root, 'NexMeter.lua'), encoding='utf-8').read())
lua.execute(open(os.path.join(os.path.dirname(__file__), 'smoke_play.lua'), encoding='utf-8').read())
errors = lua.globals().ERRORS
print('errors:', errors)
if preview:
    with open(preview, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_HTML)
    print('preview:', preview)
    graphic = preview.replace('.html', '-grafik.html')
    with open(graphic, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_RACE)
    print('preview:', graphic)
    menu = preview.replace('.html', '-menu.html')
    with open(menu, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_MENU)
    print('preview:', menu)
    pick = preview.replace('.html', '-auswahl.html')
    with open(pick, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_PICK)
    print('preview:', pick)
sys.exit(1 if errors else 0)
