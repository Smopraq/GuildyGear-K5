# Draws the few grey textures that give the window its depth (addon/GuildyGear-K5/Media), and the same as PNG for the previews in tests.
import json, math, os, struct, subprocess, tempfile
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'addon', 'GuildyGear-K5', 'Media')
PNG = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tests', 'data', 'media')

def save(name, width, height, pixel):  # pixel(x, y) from 0 to 1, y downwards, gives (grey, alpha) from 0 to 1
    image = Image.new('RGBA', (width, height))
    for y in range(height):
        for x in range(width):
            grey, alpha = pixel(x / (width - 1), y / (height - 1))
            grey = round(grey * 255)
            image.putpixel((x, y), (grey, grey, grey, round(max(0, min(1, alpha)) * 255)))
    write(name, image)

def write(name, image):
    width, height = image.size
    os.makedirs(PNG, exist_ok=True)
    image.save(os.path.join(PNG, name + '.png'))
    data = bytearray(struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8))
    for y in reversed(range(height)):  # the game reads 32 bit, uncompressed, from the bottom up
        for x in range(width):
            r, g, b, a = image.getpixel((x, y))
            data += bytes((b, g, r, a))
    with open(os.path.join(OUT, name + '.tga'), 'wb') as f:
        f.write(data)

def out(x, y, half, radius):  # how far a point (0 to 1) is outside a rounded square around the middle
    dx, dy = abs(x - 0.5) - (half - radius), abs(y - 0.5) - (half - radius)
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - radius

def soft(x, y):  # a blurred square: a quarter of the picture on each side is the blur
    t = max(0, min(1, (out(x, y, 0.25, 0.09) + 0.09) / 0.34))
    return 1, (1 - t) ** 2 * (1 + 2 * t) ** 0.5

def edge(x, y):  # a line of one pixel around it, light from above
    ring = max(0, 1 - abs(out(x, y, 0.5, 0.125) * 32 + 0.5))
    return 1, ring * (0.3 if y < 0.12 else 0.11 if y < 0.8 else 0.05)

os.makedirs(OUT, exist_ok=True)
os.makedirs(PNG, exist_ok=True)
save('Round', 16, 16, lambda x, y: (1, 0.5 - out(x, y, 0.5, 0.25) * 16))  # corners of a quarter
save('Icon', 64, 64, lambda x, y: (1, 0.5 - out(x, y, 0.5, 0.08) * 64))   # the shape of an icon
save('Edge', 32, 32, edge)
save('Soft', 64, 64, soft)

# The small line pictures of the options and the title bar, 8 on a row of 32 by 32 each: Lucide, lucide.dev, ISC licence (Media/Lucide.txt).
glyphs = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'glyphs.json')))
with tempfile.TemporaryDirectory() as folder:
    page = ''.join('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" style="position:absolute;left:%dpx;top:%dpx;width:28px;height:28px;color:#fff">%s</svg>'
        % (i % 8 * 32 + 2, i // 8 * 32 + 2, body) for i, body in enumerate(glyphs.values()))
    with open(folder + '/g.html', 'w') as f: f.write('<body style="margin:0">' + page)
    subprocess.run(['google-chrome', '--headless', '--no-sandbox', '--disable-gpu', '--hide-scrollbars', '--window-size=256,128', '--default-background-color=00000000',
        '--screenshot=' + folder + '/g.png', 'file://' + folder + '/g.html'], check=True, stderr=subprocess.DEVNULL)
    alpha = Image.open(folder + '/g.png').convert('RGBA').getchannel('A')
white = Image.new('RGBA', alpha.size, (255, 255, 255, 0))
white.putalpha(alpha)
write('Glyphs', white)
