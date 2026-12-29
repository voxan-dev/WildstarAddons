# Draws the digit sprites of the "Comic" font:  python3 tools/make_digits.py Bangers-Regular.ttf
# Needs: pip install pillow. Font: Bangers (SIL Open Font License, see Digits/OFL.txt).
# White fill and black outline, so the addon can tint a glyph with any text color.
import os, sys
from PIL import Image, ImageDraw, ImageFont

HEIGHT, OUTLINE = 64, 4
GLYPHS = {**{str(i): "d%d" % i for i in range(10)},
          "-": "minus", "+": "plus", ".": "dot", ",": "comma", "k": "k", "M": "m"}

root = os.path.join(os.path.dirname(__file__), "..")
font = ImageFont.truetype(sys.argv[1], 56)
digits = font.getbbox("0123456789", stroke_width=OUTLINE)
top = (HEIGHT - (digits[3] - digits[1])) // 2 - digits[1]
sprites, widths = [], []
for char, name in GLYPHS.items():
    left, _, right, _ = font.getbbox(char, stroke_width=OUTLINE)
    width = right - left
    image = Image.new("RGBA", (width, HEIGHT), (0, 0, 0, 0))
    ImageDraw.Draw(image).text((-left, top), char, font=font, fill=(255, 255, 255, 255),
                               stroke_width=OUTLINE, stroke_fill=(0, 0, 0, 255))
    image.save(os.path.join(root, "Digits", name + ".tga"), orientation=-1)
    sprites.append(
        '    <Sprite Name="%s" Cycle="1">\n        <Frame Texture="NexSCT\\Digits\\%s.tga" x0="0" x1="0" x2="0" x3="0" x4="0" '
        'x5="%d" y0="0" y1="0" y2="0" y3="0" y4="0" y5="%d" Stretchy="1" HotspotX="0" HotspotY="0" Duration="1.000" '
        'StartColor="white" EndColor="white"/>\n    </Sprite>' % (name, name, width, HEIGHT))
    widths.append('["%s"] = {"%s", %d}' % (char, name, width))
with open(os.path.join(root, "Digits.xml"), "w", newline="\n") as f:
    f.write('<?xml version="1.0" encoding="UTF-8"?>\n<Sprites>\n' + "\n".join(sprites) + "\n</Sprites>\n")
print("local GLYPHS = {" + ", ".join(widths) + "}")
