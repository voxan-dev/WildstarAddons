# Smoke test without the game:  python3 tools/smoke_test.py [addon-folder] [preview.html]
# Needs: pip install lupa   (runs the addon in Lua 5.1 like the client)
# Loads BezBags against mocked Apollo/window APIs and a made-up inventory, clicks through
# search, sorting, tabs, filters, selling, destroying and splitting, and checks the results.
# If asked, writes an HTML preview of the window (grid and list tab) as the mock drew it.
import os, sys, xml.etree.ElementTree as ET
import lupa.lua51 as lupa51

root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..')
preview = sys.argv[2] if len(sys.argv) > 2 else None
lua = lupa51.LuaRuntime(unpack_returned_tuples=True)

def conv(el):
    return {'name': el.get('Name', ''), 'cls': el.get('Class', ''), 'text': el.get('Text', ''),
            'visible': el.get('Visible', '1') != '0', 'bg': el.get('BGColor', ''), 'textcolor': el.get('TextColor', ''),
            'font': el.get('Font', ''), 'center': el.get('DT_CENTER', '0') == '1', 'right': el.get('DT_RIGHT', '0') == '1',
            'ap': [float(el.get(k, 0)) for k in ('LAnchorPoint', 'TAnchorPoint', 'RAnchorPoint', 'BAnchorPoint')],
            'ao': [int(float(el.get(k, 0))) for k in ('LAnchorOffset', 'TAnchorOffset', 'RAnchorOffset', 'BAnchorOffset')],
            'events': {e.get('Name'): e.get('Function') for e in el if e.tag == 'Event'},
            'children': [conv(c) for c in el if c.tag == 'Control']}

forms = {f.get('Name'): conv(f) for f in ET.parse(os.path.join(root, 'BezBags.xml')).getroot()}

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

here = os.path.dirname(__file__)
lua.globals().FORMS = tolua(forms)
lua.execute(open(os.path.join(here, 'smoke_mock.lua'), encoding='utf-8').read())
lua.execute(open(os.path.join(root, 'BezBags.lua'), encoding='utf-8').read())
lua.execute(open(os.path.join(here, 'smoke_play.lua'), encoding='utf-8').read())
errors = lua.globals().ERRORS
print('checks:', lua.globals().CHECKS, 'errors:', errors)
if preview:
    with open(preview, 'w', encoding='utf-8') as f:
        f.write(lua.globals().PREVIEW_HTML)
    print('preview:', preview)
sys.exit(1 if errors else 0)
