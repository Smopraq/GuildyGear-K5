# Makes addon/GuildyGear-K5/WishData.lua: the names of rare and better gear and where it comes from, so it can be found when making a wishlist.
#   python3 -I make-wishes.py <db.json of github.com/wowsims/classic (MIT), assets/database> <out>
import collections, json, sys
src, out = sys.argv[1:3]
db = json.load(open(src, encoding='utf-8'))
ZONES = {z['id']: z['name'] for z in db['zones']}
NPCS = {n['id']: n['name'] for n in db['npcs']}
FACTIONS = {f['id']: f['name'] for f in db['factions']}
ZONES.update({3428: "Ahn'Qiraj", 3429: "Ruins of Ahn'Qiraj", 3456: 'Naxxramas', 16: 'Azshara', 4: 'Blasted Lands', 1377: 'Silithus', 33: 'Stranglethorn Vale'})
NPCS.update({179703: 'Majordomo Executus', 15263: 'The Prophet Skeram', 15511: 'Lord Kri', 15543: 'Princess Yauj', 15544: 'Vem', 15516: 'Battleguard Sartura',
    15510: 'Fankriss the Unyielding', 15299: 'Viscidus', 15509: 'Princess Huhuran', 15276: "Emperor Vek'lor", 15275: "Emperor Vek'nilash", 15517: 'Ouro', 15727: "C'Thun",
    15348: 'Kurinnaxx', 15341: 'General Rajaxx', 15340: 'Moam', 15370: 'Buru the Gorger', 15369: 'Ayamiss the Hunter', 15339: 'Ossirian the Unscarred',
    15956: "Anub'Rekhan", 15953: 'Grand Widow Faerlina', 15952: 'Maexxna', 15954: 'Noth the Plaguebringer', 15936: 'Heigan the Unclean', 16011: 'Loatheb',
    16061: 'Instructor Razuvious', 16060: 'Gothik the Harvester', 181366: 'The Four Horsemen', 16028: 'Patchwerk', 15931: 'Grobbulus', 15932: 'Gluth', 15928: 'Thaddius',
    15989: 'Sapphiron', 15990: "Kel'Thuzad", 5709: 'Shade of Eranikus', 14887: 'Ysondre', 14888: 'Lethon', 14889: 'Emeriss', 14890: 'Taerar', 6109: 'Azuregos', 12397: 'Lord Kazzak'})
PROFS = {2: 'Blacksmithing', 3: 'Enchanting', 4: 'Engineering', 8: 'Leatherworking', 11: 'Tailoring'} # as that database numbers them
MARK = {3: '-', 4: '', 5: '+'}
RAIDS = ['Molten Core', "Onyxia's Lair", 'Blackwing Lair', "Zul'Gurub", "Ruins of Ahn'Qiraj", "Ahn'Qiraj", 'Naxxramas']

def source(item):  # "boss|zone", the one a raid would ask for first
    best = (9, '', '')
    for s in item.get('sources', []):
        kind, v = next(iter(s.items()))
        if kind == 'drop':
            zone = ZONES.get(v.get('zoneId'), '')
            who = NPCS.get(v.get('npcId'), '') or v.get('otherName', '')
            e = (0 if zone in RAIDS else 1, who, zone)
        elif kind == 'crafted': e = (2, PROFS[v['profession']], 'Crafted')
        elif kind == 'rep': e = (3, FACTIONS.get(v.get('repFactionId'), ''), 'Reputation')
        elif kind == 'quest': e = (4, v.get('name', ''), 'Quest')
        elif kind == 'soldBy': e = (5, v.get('npcName', ''), 'Vendor')
        else: continue
        best = min(best, (e[0], e[1].strip(), e[2]), key=lambda x: (x[0], x[1] == ''))
    return best

groups, level = collections.defaultdict(list), {}
for i in db['items']:
    if i.get('quality') not in MARK or not i.get('ilvl', 0): continue
    order, who, zone = source(i)
    groups[(order, RAIDS.index(zone) if zone in RAIDS else 9, zone, who)].append(i)
rank = lambda g: (g[0], g[1], g[2], g[3])
with open(out, 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- The names of rare and better gear, by where it comes from. Made by tools/make-wishes.py.\nlocal _, GG = ...\n')
    f.write('-- { who or what gives it, where, "id name;id name" }, the best first; behind an id: - for rare, + for legendary.\nGG.WISHES = {\n')
    for g in sorted(groups, key=rank):
        items = sorted(groups[g], key=lambda i: (-i['ilvl'], i['name']))
        f.write('{%s,%s,%s},\n' % (json.dumps(g[3], ensure_ascii=False), json.dumps(g[2], ensure_ascii=False),
            json.dumps(';'.join('%d%s %s' % (i['id'], MARK[i['quality']], i['name']) for i in items), ensure_ascii=False)))
    f.write('}\n')
n = sum(map(len, groups.values())); print(n, 'items', len(groups), 'groups')
