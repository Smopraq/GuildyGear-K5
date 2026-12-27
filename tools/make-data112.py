# Makes addon/GuildyGear-K5/Client112/Data.lua: what the 1.12 client can't tell an addon about items and spells. The 1.14 client doesn't load it.
#   python3 -I tools/make-data112.py <cmangos classic-db .sql.gz> <wowsims assets/db_inputs folder> <old StatData.lua> <out>, in the source folder
# Which items there are, and their numbers: github.com/cmangos/classic-db. Texts and icons: github.com/wowsims/classic (MIT).
import collections, gzip, html, json, re, sys
db, inputs, old, out = sys.argv[1:5]
addon = 'addon/GuildyGear-K5/'
read = lambda f: open(f, encoding='utf-8').read()

def rows(sql, table):
    names = re.findall(r'^  `(\w+)`', re.search(r'CREATE TABLE `%s` \((.*?)\n\)' % table, sql, re.S)[1], re.M)
    for values in re.findall(r'^INSERT INTO `%s` VALUES (.*?);$' % table, sql, re.M | re.S):
        for row in re.findall(r"\(((?:'(?:[^'\\]|\\.|'')*'|[^()'])*)\)", values):
            cells = re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", row)
            assert len(cells) == len(names), row[:200]
            yield dict(zip(names, cells))
text = lambda s: re.sub(r"\\(.)", r"\1", s[1:-1].replace("''", "'"))
plain = lambda s: re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', '', s))).strip()
lines = lambda s: [x for x in (plain(p) for p in re.split(r'<br ?/?>|</?(?:table|div|td|tr|th)\b[^>]*>', s)) if x]

sql = gzip.open(db, 'rt', encoding='utf-8', errors='replace').read()
table = {int(r['entry']): r for r in rows(sql, 'item_template')}
pages = {}
for l in open(inputs + '/wowhead_item_tooltips.csv', encoding='utf-8'):
    i, _, j = l.partition(','); pages[int(i)] = json.loads(j)
used = {int(i) for i in re.findall(r'(?<![\d.*])(\d+)\*\d', read(addon + 'CraftData.lua'))} | {int(i) for i in re.findall(r'\d+\.(\d+)[=~/]', read(addon + 'CraftData.lua'))}
used |= {int(i) for i in re.findall(r'(?<!\d)(\d+)[+-]? [A-Z]', read(addon + 'WishData.lua'))}

items, common = {}, collections.Counter()
for i, r in sorted(table.items()):
    page = pages.get(i)
    if not page or int(r['InventoryType']) in (0, 18, 24, 27) and i not in used: continue # nothing to wear, bags, ammo and quivers
    tip = re.sub(r'<div class="whtt-sellprice">.*', '', page['tooltip'], flags=re.S)
    kind, bundle = re.search(r'<!--scstart(\d+):(\d+)', tip), re.search(r'item-set=(\d+)', tip)
    ls = [re.sub(r' \(Proc chance:[^)]*\)', '', x) for x in lines(tip)[1:] if not x.startswith('Item Level')] # the game doesn't say how often
    items[i] = [text(r['name']), r['Quality'], r['ItemLevel'], r['InventoryType'], kind[1] if kind else r['class'], kind[2] if kind else r['subclass'], page['icon'] or 'inv_misc_questionmark', bundle[1] if bundle else ''], ls
    common.update(ls)
missing = sorted(i for i in used if i not in items)
q = lambda s: '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'
# A line that several items have is written once.
shared = [l for l, n in common.most_common() if n > 2 and len(l) * (n - 1) > 20]
number = {l: n + 1 for n, l in enumerate(shared)}
f = open(out, 'w', encoding='utf-8', newline='\n')
f.write('-- What the 1.12 client does not tell an addon. Made by tools/make-data112.py.\nlocal D = {}\nGuildyGear.data = D\n')
f.write('-- Lines that many tooltips have.\nD.lines = {\n%s}\n' % ''.join(q(l) + ',\n' for l in shared))
f.write('-- [item] = "name|quality|item level|slot|class|subclass|icon|set|the lines of its tooltip", a line as its text or as # and its place in the list above.\nD.items = {\n')
for i, (head, ls) in items.items():
    assert not any('|' in x for x in head + ls) and not any(x.startswith('#') for x in ls), i
    f.write('[%d]=%s,\n' % (i, q('|'.join(head + ['#%d' % number[x] if x in number else x for x in ls]))))
f.write('}\n')

NAMES = dict(str='Strength', agi='Agility', sta='Stamina', int='Intellect', spi='Spirit', ar='Armor', ap='Attack Power', rap='ranged Attack Power', sp='Damage and Healing Spells',
  heal='Healing Spells', bv='Block', rfi='Fire Resistance', rna='Nature Resistance', rfr='Frost Resistance', rsh='Shadow Resistance', rar='Arcane Resistance', rall='All Resistances',
  dfi='Fire Spell Damage', dna='Nature Spell Damage', dfr='Frost Spell Damage', dsh='Shadow Spell Damage', dar='Arcane Spell Damage', dho='Holy Spell Damage', wd='Weapon Damage', mpf='mana every 5 sec.', hpf='health every 5 sec.')
OTHER = {'def': 'Increased Defense +%s', 'dod': '+%s%% Dodge', 'blo': '+%s%% Block'}
f.write('-- [random suffix] = "name|the lines it adds"\nD.suffixes = {\n')
unknown = collections.Counter()
for i, name, codes in re.findall(r'^\[(\d+)\]=\{"([^"]*)","([^"]*)"\}', read(old).split('\nsuffix={')[1].split('\n}')[0], re.M):
    ls = []
    for code, n in re.findall(r'([a-z]+)(-?[\d.]+)', codes):
        if code in NAMES: ls.append('+%s %s' % (n, NAMES[code]))
        elif code in OTHER: ls.append(OTHER[code] % n)
        else: unknown[code] += 1
    f.write('[%s]=%s,\n' % (i, q('|'.join([name] + ls))))
f.write('}\n')

spells = {}
for l in open(inputs + '/wowhead_spell_tooltips.csv', encoding='utf-8'):
    i, _, j = l.partition(','); spells[int(i)] = json.loads(j)
f.write('-- [spell] = "name|icon", of the talents and the rare crafts; a talent also has the lines of its tooltip\nD.spells = {\n')
talents = {int(s) for part in re.findall(r'\d{3}:([\d,]+)', read(addon + 'GameData.lua')) for s in part.split(',')}
crafts = {int(s) for s in re.findall(r'[: ](\d+)(?=[.=~/])', read(addon + 'CraftData.lua'))}
gone = []
for i in sorted(talents | crafts):
    s = spells.get(i)
    if not s: gone.append(i); continue
    ls = [x for x in lines(s['tooltip'])[1:] if x != 'Talent' and not x.startswith('Requires ')] if i in talents else []
    f.write('[%d]=%s,\n' % (i, q('|'.join([s['name'], s['icon']] + [x.replace('|', '/') for x in ls]))))
f.write('}\n')
f.close()
print(len(items), 'items,', len(shared), 'shared lines; not there:', missing, 'suffix codes without words:', dict(unknown), 'spells:', len(talents), 'talents,', len(crafts), 'crafts, without a page:', gone)
