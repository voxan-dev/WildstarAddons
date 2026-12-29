# Draws the glyph sprites of the "Comic" font:  python3 tools/make_glyphs.py Bangers-Regular.ttf
# Needs: pip install pillow. Font: Bangers (SIL Open Font License, see Glyphs/OFL.txt).
# White fill and black outline, so the addon can tint a glyph with any text color.
# Writes Glyphs/*.tga, Glyphs.xml (sprites) and Glyphs.lua (character widths).
import os, sys
from PIL import Image, ImageDraw, ImageFont

# A line is LINE pixels high; accents and descenders reach ABOVE and BELOW it.
LINE, ABOVE, BELOW, OUTLINE = 64, 16, 2, 4
CHARS = [chr(i) for i in range(33, 127)] + list("ÀÁÂÄÇÈÉÊËÍÎÏÑÓÔÖÚÙÛÜàáâäçèéêëíîïñóôöúùûüÿßŒœ×’")

root = os.path.join(os.path.dirname(__file__), "..")
font = ImageFont.truetype(sys.argv[1], 56)
digits = font.getbbox("0123456789", stroke_width=OUTLINE)
top = ABOVE + (LINE - (digits[3] - digits[1])) // 2 - digits[1]
height = ABOVE + LINE + BELOW
sprites, widths = [], []
for char in CHARS:
    name = "u%04x" % ord(char)
    left, up, right, down = font.getbbox(char, stroke_width=OUTLINE)
    assert top + up >= 0 and top + down <= height, "glyph %r does not fit" % char
    width = right - left
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    ImageDraw.Draw(image).text((-left, top), char, font=font, fill=(255, 255, 255, 255),
                               stroke_width=OUTLINE, stroke_fill=(0, 0, 0, 255))
    image.save(os.path.join(root, "Glyphs", name + ".tga"), orientation=-1)
    sprites.append(
        '    <Sprite Name="%s" Cycle="1">\n        <Frame Texture="NexSCT\\Glyphs\\%s.tga" x0="0" x1="0" x2="0" x3="0" x4="0" '
        'x5="%d" y0="0" y1="0" y2="0" y3="0" y4="0" y5="%d" Stretchy="1" HotspotX="0" HotspotY="0" Duration="1.000" '
        'StartColor="white" EndColor="white"/>\n    </Sprite>' % (name, name, width, height))
    widths.append('[%d] = %d' % (ord(char), width))
with open(os.path.join(root, "Glyphs.xml"), "w", newline="\n") as f:
    f.write('<?xml version="1.0" encoding="UTF-8"?>\n<Sprites>\n' + "\n".join(sprites) + "\n</Sprites>\n")
rows = [", ".join(widths[i:i + 10]) for i in range(0, len(widths), 10)]
with open(os.path.join(root, "Glyphs.lua"), "w", newline="\n") as f:
    f.write("-- Made by tools/make_glyphs.py: code point = sprite width at a line height of %d.\n" % LINE)
    f.write("NexSCT_Glyphs = {line = %d, above = %d, height = %d, space = %d, widths = {\n    "
            % (LINE, ABOVE, height, round(font.getlength(" "))))
    f.write(",\n    ".join(rows) + ",\n}}\n")
