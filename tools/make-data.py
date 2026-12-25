# Makes addon/GuildyGear-K5/GameData.lua: the few things the game doesn't tell an addon.
#   python3 -I make-data.py <folder with wowsims talent trees *.json> <old StatData.lua> <out>
# Talent trees: github.com/wowsims/classic (MIT), ui/core/talents/trees. Base stats: cmangos classic-db, through the old StatData.lua.
import json, re, sys
trees, old, out = sys.argv[1:4]
CLASSES = 'Warrior Paladin Hunter Rogue Priest Shaman Mage Warlock Druid'.split()
ART = {'Warrior': 'WarriorArms WarriorFury WarriorProtection', 'Paladin': 'PaladinHoly PaladinProtection PaladinCombat',
       'Hunter': 'HunterBeastMastery HunterMarksmanship HunterSurvival', 'Rogue': 'RogueAssassination RogueCombat RogueSubtlety',
       'Priest': 'PriestDiscipline PriestHoly PriestShadow', 'Shaman': 'ShamanElementalCombat ShamanEnhancement ShamanRestoration',
       'Mage': 'MageArcane MageFire MageFrost', 'Warlock': 'WarlockCurses WarlockSummoning WarlockDestruction',
       'Druid': 'DruidBalance DruidFeralCombat DruidRestoration'}
f = open(out, 'w', encoding='utf-8', newline='\n')
f.write('-- What the game does not tell an addon. Made by tools/make-data.py.\nlocal _, GG = ...\n')
f.write('-- Per class three trees: { name, picture, talents }. A talent is "row column points:spell of each rank", then ">row column"\n-- of the talent it needs.\nGG.TREES = {\n')
for c in CLASSES:
    f.write('%s = {\n' % c)
    data = json.load(open('%s/%s.json' % (trees, c.lower())))
    assert len(data) == 3
    for tree, art in zip(data, ART[c].split()):
        ts = []
        for t in sorted(tree['talents'], key=lambda t: (t['location']['rowIdx'], t['location']['colIdx'])):
            need = t.get('prereqLocation')
            assert 1 <= t['maxPoints'] <= 5 and t['spellIds'], t
            ts.append('%d%d%d:%s%s' % (t['location']['rowIdx'] + 1, t['location']['colIdx'] + 1, t['maxPoints'], ','.join(map(str, t['spellIds'])),
                      '>%d%d' % (need['rowIdx'] + 1, need['colIdx'] + 1) if need else ''))
        print(c, tree['name'], len(ts), [t['fieldName'] for t in tree['talents'] if len(t['spellIds']) not in (1, t['maxPoints'])])
        f.write('  { "%s", "%s", "%s" },\n' % (tree['name'], art, ' '.join(ts)))
    f.write('},\n')
f.write('}\n')
text = open(old, encoding='utf-8').read()
sets = text.split('\nsets={\n')[1].split('\nsuffix={')[0]
f.write('-- How many pieces each bonus of an item set needs: the tooltip leaves that out for bonuses you have yourself.\nGG.SET_PIECES = {')
rows = []
for l in sets.split('\n'):
    m = re.match(r'\[(\d+)\]=\{"(?:[^"\\]|\\.)*",(\d+),\{(.*)\}\}', l)
    if m: rows.append('[%s]="%s"' % (m[1], ''.join(re.findall(r'(?:^|\},)\{(\d+),"', m[3]))))
print(len(rows), 'sets')
f.write(','.join(rows) + '}\n')
def step(n):
    assert -10 <= n <= 15, n
    return chr(107 + n)
base, life = text.split('\nbase={\n')[1].split('\n},\nlife={\n')
f.write('-- Strength, agility, stamina, intellect and spirit without gear: [race * 100 + class] = the five at level 1, then what each level adds (k is 0, l 1, j -1).\nGG.BASE = {\n')
for k, s in re.findall(r'\[(\d+)\]="([^"]*)"', base):
    g = [list(map(int, x.split())) for x in s.split(';')]
    assert len(g) == 60 and all(len(x) == 5 for x in g)
    d = ''.join(step(b - a) for x, y in zip(g, g[1:]) for a, b in zip(x, y))
    f.write('[%s]="%s;%s",\n' % (k, ' '.join(map(str, g[0])), d))
f.write('}\n-- Health and mana per level: [class] = "health mana;..."\nGG.LIFE = {\n')
for k, s in re.findall(r'\[(\d+)\]="([^"]*)"', life): f.write('[%s]="%s",\n' % (k, s))
f.write('}\n')
