# Makes the font of the window, addon/GuildyGear-K5/Media/Text.ttf: Roboto, a little narrow and semibold (Open Font License, Media/Text.txt).
# npm pack @fontsource-variable/roboto, unpack it, then: python tools/font.py <package folder> <out.ttf> [width 87] [weight 600]. Needs fonttools and brotli.
# Latin, accents and Cyrillic, for names; without the tables the game doesn't use.
import os, sys, tempfile
from fontTools.merge import Merger
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
package, out = sys.argv[1:3]
width, weight = (float(x) for x in (sys.argv[3:5] + ['87', '600'][len(sys.argv) - 3:]))
with tempfile.TemporaryDirectory() as folder:
    parts = []
    for part in ('latin', 'latin-ext', 'cyrillic'):
        font = TTFont('%s/files/roboto-%s-standard-normal.woff2' % (package, part))
        font.flavor = None
        for table in ('GSUB', 'GPOS', 'GDEF'):
            if table in font: del font[table]
        font = instancer.instantiateVariableFont(font, {'wdth': width, 'wght': weight})
        for table in ('STAT', 'DSIG', 'meta'):
            if table in font: del font[table]
        parts.append('%s/%s.ttf' % (folder, part))
        font.save(parts[-1])
    font = Merger().merge(parts)
    for record in font['name'].names: # one plain name for everything
        if record.nameID in (1, 4, 6, 16): record.string = 'GuildyGearText'
    font.save(out)
print(out, os.path.getsize(out), 'bytes,', len(font.getBestCmap()), 'characters')
