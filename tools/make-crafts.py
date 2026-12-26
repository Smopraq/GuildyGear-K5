# Makes addon/GuildyGear-K5/CraftData.lua: the rare crafts worth looking for, best first, checked against a database of the game.
#   python3 -I make-crafts.py <ClassicDB_1_12_1_*.sql> <Spell.sql> <out>
# The database: github.com/cmangos/classic-db (Full_DB, unpacked) and github.com/cmangos/mangos-classic (sql/base/dbc/original_data).
# Rare: no trainer teaches it. It drops, comes from a quest, needs a reputation, or a vendor has one at a time.
# A recipe that only comes from Zul'Gurub, Ahn'Qiraj, Naxxramas or their factions gets "~": it stays out of sight until someone can make it.
import re, sys
from collections import defaultdict
PICK = {
 'Alchemy': [
  ('Flasks', 'Flask of the Titans|Flask of Supreme Power|Flask of Distilled Wisdom|Flask of Chromatic Resistance|Flask of Petrification'),
  ('Elixirs', "Elixir of the Mongoose|Greater Arcane Elixir|Mageblood Potion|Elixir of Shadow Power|Elixir of Greater Firepower|Elixir of Giants|Elixir of Brute Force|"
   "Elixir of Superior Defense|Elixir of the Sages|Gift of Arthas|Elixir of Demonslaying"),
  ('Potions', "Major Healing Potion|Major Mana Potion|Major Rejuvenation Potion|Greater Stoneshield Potion|Mighty Rage Potion|Limited Invulnerability Potion|"
   "Free Action Potion|Living Action Potion|Purification Potion|Superior Mana Potion|Major Troll's Blood Potion|Greater Dreamless Sleep Potion|"
   "Invisibility Potion|Swiftness Potion|Magic Resistance Potion"),
  ('Protection', 'Greater Fire Protection Potion|Greater Shadow Protection Potion|Greater Nature Protection Potion|Greater Frost Protection Potion|Greater Arcane Protection Potion'),
  ('Transmutes', 'Transmute: Undeath to Water|Transmute: Water to Air|Transmute: Air to Fire|Transmute: Fire to Earth|Transmute: Earth to Water|Transmute: Earth to Life|'
   'Transmute: Life to Earth|Transmute: Water to Undeath|Transmute: Elemental Fire')],
 'Blacksmithing': [
  ('Weapons', 'Sulfuron Hammer|Nightfall|Ebon Hand|Blackguard|Blackfury|Black Amnesty|Persuader|Sageblade|Arcanite Reaper|Annihilator|Arcanite Champion|Hammer of the Titans|'
   'Masterwork Stormhammer|Heartseeker|Frostguard|Dark Iron Reaver|Dark Iron Destroyer|Black Grasp of the Destroyer'),
  ('Armor', 'Lionheart Helm|Titanic Leggings|Stronghold Gauntlets|Invulnerable Mail|Enchanted Thorium Breastplate|Enchanted Thorium Leggings|Enchanted Thorium Helm|'
   'Helm of the Great Chief|Whitesoul Helm|Gloves of the Dawn|Girdle of the Dawn|Heavy Timbermaw Boots|Heavy Timbermaw Belt|Storm Gauntlets|Dawnbringer Shoulders|'
   'Bloodsoul Breastplate|Bloodsoul Shoulders|Bloodsoul Gauntlets|Darksoul Breastplate|Darksoul Leggings|Darksoul Shoulders|Darkrune Breastplate|Darkrune Helm|Darkrune Gauntlets|'
   'Thick Obsidian Breastplate|Obsidian Mail Tunic|Jagged Obsidian Shield|Heavy Obsidian Belt|Light Obsidian Belt|Ironvine Breastplate|Ironvine Gloves|Ironvine Belt|'
   'Icebane Breastplate|Icebane Gauntlets|Icebane Bracers'),
  ('Fire resist', 'Dark Iron Helm|Dark Iron Boots|Dark Iron Gauntlets|Dark Iron Leggings|Dark Iron Bracers|Dark Iron Plate|Fiery Chain Shoulders|Fiery Chain Girdle'),
  ('Other', 'Elemental Sharpening Stone|Thorium Shield Spike')],
 'Enchanting': [
  ('Weapon', 'Enchant Weapon - Crusader|Enchant Weapon - Spell Power|Enchant Weapon - Healing Power|Enchant Weapon - Agility|Enchant Weapon - Strength|Enchant Weapon - Superior Striking|'
   'Enchant Weapon - Mighty Intellect|Enchant Weapon - Mighty Spirit|Enchant Weapon - Lifestealing|Enchant Weapon - Fiery Weapon|Enchant Weapon - Icy Chill|'
   'Enchant Weapon - Unholy Weapon|Enchant Weapon - Demonslaying'),
  ('2H weapon', 'Enchant 2H Weapon - Superior Impact|Enchant 2H Weapon - Agility|Enchant 2H Weapon - Major Intellect|Enchant 2H Weapon - Major Spirit'),
  ('Chest', 'Enchant Chest - Greater Stats|Enchant Chest - Major Health|Enchant Chest - Major Mana'),
  ('Bracer', 'Enchant Bracer - Healing Power|Enchant Bracer - Superior Strength|Enchant Bracer - Superior Stamina|Enchant Bracer - Mana Regeneration|Enchant Bracer - Greater Intellect|'
   'Enchant Bracer - Superior Spirit|Enchant Bracer - Deflection'),
  ('Gloves', 'Enchant Gloves - Threat|Enchant Gloves - Superior Agility|Enchant Gloves - Healing Power|Enchant Gloves - Fire Power|Enchant Gloves - Frost Power|Enchant Gloves - Shadow Power|'
   'Enchant Gloves - Greater Agility|Enchant Gloves - Greater Strength|Enchant Gloves - Riding Skill|Enchant Gloves - Advanced Herbalism|Enchant Gloves - Advanced Mining'),
  ('Cloak', 'Enchant Cloak - Subtlety|Enchant Cloak - Dodge|Enchant Cloak - Stealth|Enchant Cloak - Greater Fire Resistance|Enchant Cloak - Greater Nature Resistance|'
   'Enchant Cloak - Greater Resistance|Enchant Cloak - Superior Defense|Enchant Cloak - Lesser Agility'),
  ('Boots', 'Enchant Boots - Greater Agility|Enchant Boots - Greater Stamina|Enchant Boots - Spirit'),
  ('Shield', 'Enchant Shield - Greater Stamina|Enchant Shield - Superior Spirit|Enchant Shield - Frost Resistance'),
  ('Other', 'Brilliant Wizard Oil|Brilliant Mana Oil|Runed Arcanite Rod|Smoking Heart of the Mountain')],
 'Engineering': [
  ('Ranged', 'Core Marksman Rifle|Biznicks 247x128 Accurascope|Flawless Arcanite Rifle|Dark Iron Rifle|Sniper Scope|Thorium Shells'),
  ('Gear', "Force Reactive Disk|Bloodvine Goggles|Bloodvine Lens|Spellpower Goggles Xtreme Plus|Master Engineer's Goggles|Arcanite Dragonling|Ultra-Flash Shadow Reflector|"
   'Hyper-Radiant Flame Reflector|Gyrofreeze Ice Reflector'),
  ('Tools', 'Field Repair Bot 74A|Goblin Jumper Cables XL|Major Recombobulator|Arcane Bomb|Dark Iron Bomb|Powerful Seaforium Charge|Masterwork Target Dummy|Alarm-O-Bot')],
 'Leatherworking': [
  ('Armor', 'Onyxia Scale Cloak|Hide of the Wild|Shifting Cloak|Chromatic Cloak|Onyxia Scale Breastplate|Devilsaur Gauntlets|Devilsaur Leggings|Black Dragonscale Breastplate|'
   'Black Dragonscale Leggings|Black Dragonscale Shoulders|Stormshroud Armor|Stormshroud Pants|Stormshroud Shoulders|Stormshroud Gloves|Living Breastplate|Living Leggings|Living Shoulders|'
   'Blue Dragonscale Breastplate|Blue Dragonscale Shoulders|Red Dragonscale Breastplate|Warbear Harness|Warbear Woolies|Ironfeather Breastplate|Ironfeather Shoulders|'
   'Mongoose Boots|Swift Flight Bracers|Girdle of Insight|Golden Mantle of the Dawn|Dawn Treaders|Timbermaw Brawlers|Might of the Timbermaw|'
   'Primal Batskin Jerkin|Primal Batskin Gloves|Primal Batskin Bracers|Blood Tiger Breastplate|Blood Tiger Shoulders|Dreamscale Breastplate|Sandstalker Breastplate|Sandstalker Gauntlets|'
   'Sandstalker Bracers|Spitfire Breastplate|Spitfire Gauntlets|Spitfire Bracers|Bramblewood Helm|Bramblewood Boots|Bramblewood Belt|Polar Tunic|Polar Gloves|Polar Bracers|'
   'Icy Scale Breastplate|Icy Scale Gauntlets|Icy Scale Bracers'),
  ('Fire resist', 'Molten Helm|Molten Belt|Lava Belt|Corehound Boots|Corehound Belt|Black Dragonscale Boots|Chromatic Gauntlets'),
  ('Other', 'Core Armor Kit')],
 'Tailoring': [
  ('Armor', 'Truefaith Vestments|Robe of the Archmage|Robe of the Void|Gloves of Spell Mastery|Belt of the Archmage|Bloodvine Vest|Bloodvine Leggings|Bloodvine Boots|Mooncloth Robe|'
   'Mooncloth Vest|Mooncloth Circlet|Mooncloth Shoulders|Mooncloth Leggings|Mooncloth Gloves|Felcloth Gloves|Inferno Gloves|Cloak of Warding|Cloak of Fire|Robe of Winter Night|'
   "Argent Shoulders|Argent Boots|Mantle of the Timbermaw|Wisdom of the Timbermaw|Runed Stygian Leggings|Runed Stygian Boots|Runed Stygian Belt|Sylvan Vest|Sylvan Crown|Sylvan Shoulders|"
   "Gaea's Embrace|Glacial Vest|Glacial Gloves|Glacial Wrists|Glacial Cloak"),
  ('Fire resist', 'Flarecore Leggings|Flarecore Robe|Flarecore Mantle|Flarecore Gloves|Flarecore Wraps'),
  ('Bags', 'Bottomless Bag|Core Felcloth Bag|Mooncloth Bag|Big Bag of Enchantment|Satchel of Cenarius')]}
SKILL = {171: 'Alchemy', 164: 'Blacksmithing', 333: 'Enchanting', 202: 'Engineering', 165: 'Leatherworking', 197: 'Tailoring'}
LATE_MAPS, LATE_REPS = {309, 509, 531, 533}, {270, 609}  # Zandalar Tribe, Cenarion Circle
LATE = re.compile(r'^(Polar|Icy Scale|Icebane|Glacial|Darkrune|Runed Stygian|Jagged Obsidian|Obsidian Mail|Enchant Gloves - (Superior Agility|\w+ Power)|Enchant Cloak - (Dodge|Stealth))')
# The database has no source for the first ones, and the enchants also drop from a creature of the Ahn'Qiraj event outside.

def read(path, tables):
    out, columns, current = {t: [] for t in tables}, defaultdict(list), None
    token = re.compile(r"'((?:[^'\\]|\\.|'')*)'|([^,()';]+)|([(),;])")
    for line in open(path, encoding='utf-8', errors='replace'):
        if m := re.match(r'CREATE TABLE `(\w+)`', line): current = m[1]
        elif current and (m := re.match(r'\s+`(\w+)`', line)): columns[current].append(m[1])
        elif (m := re.match(r'INSERT INTO `(\w+)` VALUES ', line)) and m[1] in out:
            row = None
            for t in token.finditer(line[m.end():]):
                if t[3] == '(': row = []
                elif t[3] == ')': out[m[1]].append(dict(zip(columns[m[1]], row)))
                elif t[1] is not None: row.append(t[1].replace("\\'", "'"))
                elif t[2] and t[2].strip(): v = t[2].strip(); row.append(None if v == 'NULL' else float(v) if '.' in v or 'e' in v else int(v))
    assert all(out.values()), [t for t in out if not out[t]]
    return out

db = read(sys.argv[1], ['item_template', 'creature_loot_template', 'gameobject_loot_template', 'reference_loot_template', 'npc_vendor', 'npc_vendor_template', 'npc_trainer', 'npc_trainer_template',
                        'creature_template', 'creature', 'creature_spawn_entry'])
spells = {s['Id']: s for s in read(sys.argv[2], ['spell_template'])['spell_template']}
def taught(id):
    s = spells.get(id)
    return [s['EffectTriggerSpell%d' % i] for i in (1, 2, 3) if s['Effect%d' % i] == 36] if s else []
trained = {x for t in ('npc_trainer', 'npc_trainer_template') for r in db[t] for x in taught(r['spell']) or [r['spell']]}
references = defaultdict(list)
for r in db['reference_loot_template']: references[r['entry']].append(r)
def loot(rows, seen=()):
    for r in rows:
        if r['mincountOrRef'] >= 0: yield r['item']
        elif -r['mincountOrRef'] not in seen: yield from loot(references[-r['mincountOrRef']], seen + (-r['mincountOrRef'],))
maps, at = defaultdict(set), {}
for r in db['creature']: maps[r['id']].add(r['map']); at[r['guid']] = r['map']
for r in db['creature_spawn_entry']:
    if r['guid'] in at: maps[r['entry']].add(at[r['guid']])
carriers, chests, sold = defaultdict(set), set(), defaultdict(list)
by = defaultdict(list)
for r in db['creature_loot_template']: by[r['entry']].append(r)
for c in db['creature_template']:
    for item in loot(by[c['LootId']]) if c['LootId'] else (): carriers[item].add(c['Entry'])
for item in loot(db['gameobject_loot_template']): chests.add(item)
for t in ('npc_vendor', 'npc_vendor_template'):
    for r in db[t]: sold[r['item']].append(r['maxcount'])
recipes = defaultdict(list)  # (profession, name) -> recipe items
for i in db['item_template']:
    if i['class'] == 9 and i['RequiredSkill'] in SKILL and taught(i['spellid_1']):
        spell = taught(i['spellid_1'])[0]
        recipes[SKILL[i['RequiredSkill']], ' '.join(spells[spell]['SpellName'].split())].append((i, spell))

lines, count, late = [], 0, 0
for prof, groups in PICK.items():
    text = []
    for title, names in groups:
        part = []
        for name in names.split('|'):
            found = recipes[prof, name]
            assert found, (prof, name)
            assert len({s for _, s in found}) == 1, (name, found)
            spell = found[0][1]
            assert spell not in trained, name + ' is taught by a trainer'
            early = open_ = False
            for i, _ in found:
                id = i['entry']
                where = set().union(*[maps[c] for c in carriers[id]]) if carriers[id] else set()
                dropped = bool(carriers[id]) and (not where or bool(where - LATE_MAPS)) or id in chests
                early |= dropped or bool(sold[id]) and i['RequiredReputationFaction'] not in LATE_REPS or not carriers[id] and not sold[id]
                if id in sold and not i['RequiredReputationFaction'] and not dropped and 0 in sold[id]: open_ = True
            assert not open_, name + ' is for sale without a limit'
            later = not early or bool(LATE.search(name))
            count, late = count + 1, late + later
            s = spells[spell]
            gives = s['EffectMiscValue1'] if s['Effect1'] == 53 else 0  # what the item gets: the number of the enchant
            needs = ','.join('%d*%d' % (s['Reagent%d' % n], s['ReagentCount%d' % n]) for n in range(1, 9) if s['Reagent%d' % n] > 0)
            part.append('%d%s%s%s/%s' % (spell, '.%d' % s['EffectItemType1'] if s['EffectItemType1'] else '', '=%d' % gives if gives else '', '~' if later else '', needs))
            if later: print('later:', name)
        text.append(title + ':' + ' '.join(part))
    lines.append('%s = "%s",\n' % (prof, ';'.join(text)))
with open(sys.argv[3], 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- The rare crafts, best first. Made by tools/make-crafts.py, which says what counts as rare.\nlocal _, GG = ...\n'
            '-- "title:spell.item it makes=enchant it gives/what it takes ...;next title:...", what it takes as "item*how many,...", and ~ before the / of what\n-- comes from Zul\'Gurub and later.\nGG.CRAFTS = {\n' + ''.join(lines) + '}\n')
print(count, 'crafts,', late, 'later')
