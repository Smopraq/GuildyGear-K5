# Draws the tray icons and the program's icon: python3 tools/icons.py, in the source folder.
from PIL import Image, ImageDraw
def icon(color, size=256, mark=None):
    S = 1024
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((32, 32, S - 32, S - 32), 200, fill=(24, 27, 34, 255), outline=color, width=80)
    d.arc((250, 250, 774, 774), 0, 318, fill=color, width=125)
    d.rectangle((520, 455, 774, 570), fill=color)
    if mark: d.ellipse((610, 610, 1010, 1010), fill=mark, outline=(24, 27, 34, 255), width=40)
    return im.resize((size, size), Image.LANCZOS)
blue, green, red = (64, 160, 255, 255), (80, 210, 140, 255), (240, 80, 70, 255)
icon(blue, 32).save('scanner/icons/idle.png')
icon(blue, 32, green).save('scanner/icons/busy.png')
icon(red, 32).save('scanner/icons/error.png')
icon(blue, 256).save('scanner/icons/app.png')
