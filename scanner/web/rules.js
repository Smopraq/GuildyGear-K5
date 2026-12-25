// Works out each member's gear sets from outfits seen on the armory and the items in their activity history.
// setsFor(member, history, db, bars) -> [{name, seen: unix time or 0, gear: [[slot, id, enchant, suffix, guessed]]}]
// "seen" sets were really worn. Slots marked guessed (and whole sets with seen 0) are the best items the player obtained.
const BIT = { Warrior: 1, Hunter: 4, Rogue: 8, Priest: 16, Shaman: 64, Mage: 128, Warlock: 256, Druid: 1024, Paladin: 2 };
const ARMOR = { Warrior: 4, Paladin: 4, Hunter: 3, Shaman: 3, Rogue: 2, Druid: 2, Priest: 1, Mage: 1, Warlock: 1 };
const WEAPONS = { // weapon subclasses: 0/1 axe, 2 bow, 3 gun, 4/5 mace, 6 polearm, 7/8 sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand
  Warrior: [0,1,2,3,4,5,6,7,8,10,13,15,16,18], Hunter: [0,1,2,3,6,7,8,10,13,15,18], Rogue: [2,3,4,7,13,15,16,18], Priest: [4,10,15,19],
  Paladin: [0,1,4,5,6,7,8], Shaman: [0,1,4,5,10,13,15], Mage: [7,10,15,19], Warlock: [7,10,15,19], Druid: [4,5,10,13,15] };
const RELIC = { Druid: '4.8', Shaman: '4.9', Paladin: '4.7' };
// The kinds of set per class, most important first. DPS is split where the gear shows the spec: by weapon, or by school of magic.
const ROLES = { Paladin: ['Healer', 'Tank', 'DPS'], Warrior: ['Tank', 'Fury', 'Arms'], Druid: ['Tank', 'DPS', 'Healer', 'Caster'], Shaman: ['Healer', 'DPS', 'Caster'], Priest: ['Healer', 'Caster'],
  Rogue: ['Combat', 'Daggers'], Mage: ['Frost', 'Fire'], Hunter: ['DPS'], Warlock: ['DPS'] };
const BASE = { Fury: 'DPS', Arms: 'DPS', Combat: 'DPS', Daggers: 'DPS', Frost: 'DPS', Fire: 'DPS' };
const SPEC = { // what the addon calls them; the kinds above and PvP and Fire res are names already
  Warrior: { Tank: 'Protection' }, Druid: { Tank: 'Bear', DPS: 'Cat', Healer: 'Restoration', Caster: 'Balance' },
  Shaman: { Healer: 'Restoration', DPS: 'Enhancement', Caster: 'Elemental' }, Priest: { Healer: 'Holy', Caster: 'Shadow' },
  Hunter: { DPS: 'Marksmanship' }, Warlock: { DPS: 'SM/Ruin' },
  Paladin: { Healer: 'Holy', Tank: 'Protection', DPS: 'Retribution' } };
// Schools of magic a kind (or class) uses; damage that only helps other schools is worth nothing.
const USES = { Frost: ['sfrost'], Fire: ['sfire'], Warlock: ['sshadow', 'sfire'], Shaman: ['snature', 'sfire', 'sfrost'], Druid: ['snature', 'sarcane'], Priest: ['sshadow', 'sholy'], Paladin: ['sholy'] };
const ONE_SCHOOL = ['sholy', 'sfire', 'snature', 'sfrost', 'sshadow', 'sarcane'], SCHOOL_BUILT = 20;
const DAGGER = '2.15', MAX_SETS = 6;
const SCORE = { Hunter: 'Ranged', Mage: 'Caster', Warlock: 'Caster' }; // which score "DPS" means for a class
const PLACE = { head: [0], neck: [1], shoulder: [2], chest: [4], waist: [5], legs: [6], feet: [7], wrist: [8], hands: [9], ring: [10, 11], trinket: [12, 13], back: [14] };
// Per guild, from its state file: players who pick up dungeon BoEs for the guild bank, so that one only counts as theirs once
// seen worn; and druids who tank, whose feral gear is tank gear also when its stats say dps.
let BANK_LOOTERS = [], BEARS = [];
const RIDING_ENCHANTS = ['Minor Mount Speed Increase', 'Mithril Spurs'];
const FIRE_WEIGHT = 4; // one point of fire resistance against the role scores in itemdb.json
// What stats don't show: weapon effects (Quel'Serrar, Thunderfury).
const EXTRA = { 18348: { Tank: 45 }, 19019: { Tank: 200, DPS: 80 } };
const INSIGNIA = /^Insignia of the (Horde|Alliance)$/;

const riding = g => g[1] === 11122 || g[1] === 25653 || (g[0] === 9 && g[2] === RIDING_ENCHANTS[0]) || (g[0] === 7 && g[2] === RIDING_ENCHANTS[1]);
const fishing = (g, db) => db[g[1]]?.type === '2.20';
const temporary = (g, db) => riding(g) || fishing(g, db);
const total = (gear, db) => { const t = {}; for (const g of gear) for (const [k, v] of Object.entries(db[g[1]]?.stats || {})) t[k] = (t[k] || 0) + v; return t; };

const FIRE = 'Fire res', FIRE_SEEN = 100, FIRE_BUILT = 75; // fire resistance from which gear counts as a set for it: seen worn, and built
const fireOf = (gear, db) => gear.reduce((n, g) => n + (db[g[1]]?.stats.fire || 0), 0);

function role(gear, cls, db) {
  if (fireOf(gear, db) >= FIRE_SEEN) return FIRE;
  const honor = gear.filter(g => db[g[1]]?.honor > 0 && !INSIGNIA.test(db[g[1]].name)).length;
  if (honor >= 7 || (honor >= 4 && gear.some(g => INSIGNIA.test(db[g[1]]?.name)))) return 'PvP';
  const s = k => t[k] || 0, t = total(gear, db), power = s('str') + s('agi') + s('ap') / 2, melee = power + 14 * (s('crit') + s('hit'));
  const healOnly = s('heal'), caster = s('int') + s('spi') + s('spell') + s('heal') + 3 * s('mp5');
  if (cls === 'Warrior') return (gear.some(g => db[g[1]]?.slot === 'shield') && s('def') + 7 * (s('dodge') + s('parry')) >= 20) || s('def') >= 40 ? 'Tank' : 'DPS';
  if (cls === 'Druid' || cls === 'Shaman') {
    if (melee > caster) return cls === 'Druid' && s('sta') + 1.5 * s('def') + 10 * s('dodge') > 1.3 * power ? 'Tank' : 'DPS';
    return s('spell') > healOnly * 1.2 && s('spell') >= 60 ? 'Caster' : 'Healer';
  }
  if (cls === 'Paladin') return s('def') >= 30 ? 'Tank' : melee > caster ? 'DPS' : 'Healer';
  if (cls === 'Priest') return s('spell') > healOnly * 1.2 && s('spell') >= 80 ? 'Caster' : 'Healer';
  return 'DPS';
}

function usable(item, cls, level) {
  if (!item || item.level > level || !(item.classes & BIT[cls]) && item.classes > 0) return false;
  const [kind, sub] = item.type.split('.').map(Number);
  if (kind === 2) return WEAPONS[cls].includes(sub) && (item.slot !== 'offhand' || ['Warrior', 'Rogue', 'Hunter'].includes(cls));
  if (sub === 6) return ['Warrior', 'Shaman', 'Paladin'].includes(cls);
  if (sub >= 7) return item.type === RELIC[cls];
  return sub === 0 || item.slot === 'back' || sub <= ARMOR[cls];
}

// The best obtained items for a role: {slot: id}
function best(owned, cls, level, kind, db, value) {
  const wanted = BASE[kind] || kind;
  const threat = id => (wanted === 'Tank' && cls === 'Warrior' && ['onehand', 'mainhand'].includes(db[id].slot) ? .7 * (db[id].stats.dps || 0) : 0) + (EXTRA[id]?.[wanted] || 0);
  const score = id => value ? value(db[id]) + threat(id) : worthOf(db[id], kind, cls) + threat(id) - (cls === 'Druid' && wanted !== 'Healer' ? 2.2 * (db[id].stats.dps || 0) * (wanted === 'DPS') : 0);
  const list = owned.filter(id => usable(db[id], cls, level) && score(id) > 0).sort((a, b) => score(b) - score(a) || db[b].ilvl - db[a].ilvl), out = {};
  const first = (...slots) => list.find(id => slots.includes(db[id].slot));
  for (const [slot, places] of Object.entries(PLACE)) list.filter(id => db[id].slot === slot).slice(0, places.length).forEach((id, i) => { out[places[i]] = id; });
  const mains = list.filter(id => ['onehand', 'mainhand'].includes(db[id].slot) && (kind === 'Combat' ? db[id].type !== DAGGER : kind === 'Daggers' ? db[id].type === DAGGER : true));
  const main = kind === 'Arms' ? undefined : mains[0], two = kind === 'Fury' ? undefined : first('twohand'), pt = id => id ? score(id) : 0;
  let off = first('shield', 'held');
  if (wanted === 'DPS') off = ['Warrior', 'Rogue', 'Hunter'].includes(cls) ? list.find(id => ['onehand', 'offhand'].includes(db[id].slot) && id !== main) : undefined;
  if (wanted === 'Tank') off = first('shield');
  if (kind === 'Arms' ? !two : BASE[kind] && !main && !two) return {}; // can't be played without the weapon
  if (kind === 'Arms') off = undefined;
  if (two && !(wanted === 'Tank' && cls === 'Warrior') && pt(two) * (wanted === 'DPS' ? 1.2 : 1) > pt(main) + pt(off) * (wanted === 'DPS' ? .5 : 1)) out[15] = two;
  else { if (main) out[15] = main; if (off) out[16] = off; }
  const ranged = first('ranged', 'relic'); if (ranged) out[17] = ranged;
  return out;
}

const scoreName = (r, cls) => BASE[r] || r === 'DPS' || r === 'PvP' ? SCORE[cls] || 'DPS' : r;
// What an item is worth for a role. Bear form multiplies the armor on items by 4.6, and a bear's threat comes from strength
// and attack power instead of the weapon, so a druid's tank gear is weighed differently from a warrior's.
const worthOf = (item, kind, cls) => {
  if (!item) return 0;
  const r = item.score[kind] === undefined || kind === 'DPS' ? scoreName(kind, cls) : kind, uses = USES[kind] || USES[cls];
  if (cls === 'Druid' && r === 'Tank') return bearWorth(item);
  const other = uses && (r === 'Caster' || r === 'Healer') ? Math.max(0, (item.stats.school || 0) - Math.max(0, ...uses.map(u => item.stats[u] || 0))) : 0;
  return (item.score[r] || 0) - other * (r === 'Caster' ? 1 : .5);
};
const bearWorth = item => item.score.Tank + .1 * (item.stats.armor || 0) + .4 * (item.stats.str || 0) + .3 * (item.stats.ap || 0) - .5 * (item.stats.dps || 0);
const worth = (gear, r, db, cls) => gear.reduce((n, g) => n + worthOf(db[g[1]], r, cls), 0);
const fresh = (gear, set) => gear.filter(g => !set.gear.some(x => x[1] === g[1])).length;

// What a set must be worth before it is built from obtained items: 70% of the middle one that guildmates of the same
// class were really seen wearing for that role, or of any class when nobody was. Keeps out sets made of leftovers.
function barsFor(members, history, db) {
  const seen = {}, bars = {};
  const worn = m => remember('worn', m.name, [m.cls, m.level, history.outfits[m.name]], () => setsFor(m, { outfits: history.outfits, feed: {} }, db));
  for (const m of members) if (m.level === 60) for (const s of worn(m)) {
    if (s.name === 'PvP' || s.name === FIRE) continue;
    const kind = s.kind, r = scoreName(kind, m.cls), v = worth(s.gear, kind, db, m.cls);
    (seen[m.cls + ' ' + kind] ||= []).push(v); (seen[r] ||= []).push(v);
    if (kind === 'Tank' && BEARS.includes(m.name)) (seen[m.cls + ' DPS'] ||= []).push(worth(s.gear, 'DPS', db, m.cls)); // feral gear is an example of both
  }
  for (const [k, list] of Object.entries(seen)) { list.sort((a, b) => a - b); bars[k] = .7 * (list[list.length >> 1] + list[(list.length - 1) >> 1]) / 2; }
  return bars;
}

const seenOn = (m, history) => [...(history.outfits[m.name] || [])].sort((a, b) => b[1] - a[1]); // newest first

// Every item a player has worn or obtained, as far as it counts as theirs.
function ownedBy(m, history, db, everything) {
  const known = {}; // item id -> last seen enchant and suffix
  for (const o of seenOn(m, history).reverse()) for (const g of o[2]) known[g[1]] = [g[2], g[3]];
  const owned = [...new Set([...Object.keys(history.feed[m.name]?.items || {}), ...Object.keys(known)].map(Number))].filter(id => db[id] && (everything || !temporary([0, id], db))
    && (known[id] || !db[id].boe || !BANK_LOOTERS.includes(m.name)));
  return { known, owned };
}

// The other pieces a player could put in each slot, for swapping in the addon: [[slot, id]], best ones first, at most 10 per slot.
// Rings and trinkets are listed once, under their first slot. Pieces already in one of the given gears are left out.
function spares(m, history, db, gears) {
  if (!BIT[m.cls] || m.level < 50) return [];
  const { owned } = ownedBy(m, history, db), dual = ['Warrior', 'Rogue', 'Hunter'].includes(m.cls), one = { 11: 10, 13: 12 };
  const shownIn = new Set(gears.flat().map(g => (one[g[0]] ?? g[0]) + ':' + g[1])), by = {};
  const roles = ROLES[m.cls];
  const places = i => ({ onehand: dual ? [15, 16] : [15], mainhand: [15], twohand: [15], offhand: [16], shield: [16], held: [16], ranged: [17], relic: [17] })[i.slot] || PLACE[i.slot]?.slice(0, 1) || [];
  for (const id of owned) if (db[id].q >= 2 && usable(db[id], m.cls, m.level)) for (const p of places(db[id])) if (!shownIn.has(p + ':' + id)) (by[p] ||= []).push(id);
  return Object.entries(by).flatMap(([p, ids]) => {
    const keep = new Set(), top = (f, n) => [...ids].filter(id => f(db[id]) > 0).sort((a, b) => f(db[b]) - f(db[a])).slice(0, n).forEach(id => keep.add(id));
    top(i => i.stats.fire || 0, 3);
    for (const r of roles) top(i => worthOf(i, r, m.cls), 4);
    top(i => i.honor >= 7 || INSIGNIA.test(i.name) ? i.ilvl : 0, 1);
    top(i => i.ilvl, 10);
    return [...keep].slice(0, 10).map(id => [+p, id]);
  });
}

// Every other item (blue or better, the armory lists no others) a player ever obtained, for the item search in the addon.
function looted(m, history, db, gears) {
  const listed = new Set([...gears.flat().map(g => g[1]), ...m.spares.map(s => s[1])]);
  return ownedBy(m, history, db, true).owned.filter(id => !listed.has(id)).sort((a, b) => a - b);
}

function setsFor(m, history, db, bars = {}) {
  if (!BIT[m.cls] || m.level < 50) return [];
  const outfits = seenOn(m, history), feed = history.feed[m.name];
  const { known, owned } = ownedBy(m, history, db);
  const guess = (slot, id) => [slot, id, ...(known[id] || ['', 0]), 1], wornSets = () => sets.filter(s => s.seen);
  const sets = [];
  // Fire resistance gear is weighed for tanking on a warrior, and for everyone else for what they were last seen doing.
  const usual = () => m.cls === 'Warrior' ? 'Tank' : wornSets().find(s => s.name !== FIRE && s.name !== 'PvP')?.name || ROLES[m.cls]?.[0] || 'DPS';
  const scoreOf = r => scoreName(r === FIRE ? usual() : r, m.cls);
  // Someone wearing nearly all of the rank gear they own is in their PvP set, also with too few pieces for role() to tell,
  // but only when they were seen without it too: for some it is simply what they always wear.
  const rank = Object.values(best(owned.filter(id => db[id].honor >= 11), m.cls, m.level, 'PvP', db, i => i.ilvl));
  const share = (ids, gear) => ids.filter(id => gear.some(g => g[1] === id)).length / (ids.length || 1);
  const inPvP = gear => rank.length >= 4 && share(rank, gear) >= .75 && outfits.some(o => share(rank, o[2]) < .5);
  // The stats alone can mistake a set with a few pieces swapped. Wearing most of the best set for another role settles it.
  const picks = Object.fromEntries((ROLES[m.cls] || []).map(r => [r, Object.values(best(owned, m.cls, m.level, r, db))]));
  const nameOf = gear => {
    const name = guessName(gear);
    return name === 'DPS' && BEARS.includes(m.name) ? 'Tank' : name;
  };
  // Which dps spec: warriors by one or two weapons, rogues by the main hand, mages by the school their gear adds most to (frost when it doesn't show).
  const dpsKind = gear => {
    const main = db[gear.find(g => g[0] === 15)?.[1]], t = total(gear, db);
    if (m.cls === 'Warrior') return main?.slot === 'twohand' ? 'Arms' : 'Fury';
    if (m.cls === 'Rogue') return main?.type === DAGGER ? 'Daggers' : 'Combat';
    if (m.cls === 'Mage') return (t.sfire || 0) > (t.sfrost || 0) ? 'Fire' : 'Frost';
    return 'DPS';
  };
  const guessName = gear => {
    if (inPvP(gear)) return 'PvP';
    const plain = role(gear.filter(g => !fishing(g, db)), m.cls, db), name = plain === 'DPS' ? dpsKind(gear) : plain;
    if (!picks[name] || !feed || feed.next) return name;
    const top = Object.keys(picks).sort((a, b) => share(picks[b], gear) - share(picks[a], gear))[0];
    if ((BASE[top] || top) === (BASE[name] || name)) return name;
    return share(picks[top], gear) >= .7 && share(picks[top], gear) >= share(picks[name], gear) + .2 ? top : name;
  };
  for (const [first, last, gear] of outfits) {
    const name = nameOf(gear);
    // Two or three swapped items don't make another set, except for a warrior picking up a shield.
    const close = s => gear.filter(g => !temporary(g, db) && g[0] !== 3 && g[0] !== 18 && !s.gear.some(x => x[1] === g[1])).length <= 2;
    const set = sets.find(s => s.name === name) || (m.cls !== 'Warrior' && sets.find(close));
    if (!set) { sets.push({ name, seen: last, gear: gear.map(g => [...g, 0]) }); continue; }
    // An older outfit of the same kind shows what goes where the riding item is now.
    for (const g of gear) { const i = set.gear.findIndex(x => x[0] === g[0]); if (i >= 0 && temporary(set.gear[i], db) && !temporary(g, db) && !set.gear.some(x => x[1] === g[1])) set.gear[i] = [...g, 0]; }
  }
  for (const set of sets) {
    const top = best(owned.filter(id => !set.gear.some(g => g[1] === id)), m.cls, m.level, set.name === FIRE ? usual() : set.name, db);
    set.gear = set.gear.flatMap(g => {
      if (!temporary(g, db)) return [g];
      const id = top[g[0] === 13 ? 12 : g[0]];
      if (!id) return [g];
      if (riding(g) && g[1] !== 11122 && worthOf(db[id], set.name === FIRE ? usual() : set.name, m.cls) <= worthOf(db[g[1]], set.name === FIRE ? usual() : set.name, m.cls)) return [g]; // good gloves that happen to have the enchant
      return [guess(g[0], id)];
    });
  }
  const whole = feed && !feed.next, differs = (gear, n = 3) => sets.every(s => fresh(gear, s) >= n); // sets are only built once the whole history has been read
  const build = (r, value) => Object.entries(best(owned, m.cls, m.level, r, db, value)).map(([slot, id]) => guess(+slot, id));
  if (whole) for (const r of ROLES[m.cls] || []) {
    const gear = build(r), old = sets.find(s => s.name === r);
    if (old) { // a tank seen in half dps gear: also show what they could tank in
      if (r === 'Tank' && worth(gear, r, db, m.cls) >= 1.1 * worth(old.gear, r, db, m.cls) && differs(gear, 4)) sets.push({ name: 'Main tank', seen: 0, gear });
      continue;
    }
    // Another weapon is enough to make another spec; for the rest three pieces must differ. A mage needs gear for that school.
    const school = { Fire: 'sfire', Frost: 'sfrost' }[r], weapon = m.cls === 'Warrior' && r !== 'Tank' || m.cls === 'Rogue';
    if (school && (total(gear, db)[school] || 0) < SCHOOL_BUILT) continue;
    if (gear.length >= 13 && worth(gear, r, db, m.cls) >= (bars[m.cls + ' ' + r] ?? bars[scoreOf(r)] ?? 0) && differs(gear, weapon ? 1 : 3)) sets.push({ name: r, seen: 0, gear });
  }
  if (whole && !sets.some(s => s.name === FIRE)) {
    const kind = usual(), gear = build(kind, i => worthOf(i, kind, m.cls) + FIRE_WEIGHT * (i.stats.fire || 0));
    if (gear.length >= 13 && fireOf(gear, db) >= FIRE_BUILT && differs(gear)) sets.push({ name: FIRE, seen: 0, gear });
  }
  if (whole && !sets.some(s => s.name === 'PvP')) {
    const pick = best(owned.filter(id => db[id].honor > 0 || INSIGNIA.test(db[id].name)), m.cls, m.level, 'PvP', db, i => i.ilvl), pieces = Object.entries(pick).map(([slot, id]) => guess(+slot, id));
    // At least four pieces of the real rank gear (Blood Guard / Knight-Lieutenant and up), and not what they wear already.
    if (pieces.filter(g => db[g[1]].honor >= 11).length >= 4 && wornSets().every(s => fresh(pieces, s) >= 4)) {
      const rest = (wornSets()[0]?.gear || []).filter(g => !temporary(g, db) && g[0] !== 3 && g[0] !== 18 && !pieces.some(p => p[0] === g[0] || p[1] === g[1]));
      sets.push({ name: 'PvP', seen: 0, gear: [...pieces, ...rest.map(g => [...g.slice(0, 4), 1])] }); // the other slots as in their latest set
    }
  }
  // More than fit in the addon: leave out a built set for the least important spec.
  const least = [...(ROLES[m.cls] || [])].reverse();
  while (sets.length > MAX_SETS) { const kind = least.shift(), i = sets.findIndex(s => !s.seen && s.name === kind); if (kind === undefined) sets.pop(); else if (i >= 0) sets.splice(i, 1); }
  // A warrior who tanks in half dps gear is what people call a fury tank.
  const title = s => m.cls === 'Warrior' && s.name === 'Tank' && sets.some(x => x.name === 'Main tank') ? 'Fury tank' : SPEC[m.cls]?.[s.name] || s.name;
  return sets.map(s => ({ ...s, kind: s.name, name: title(s), gear: s.gear.sort((a, b) => a[0] - b[0]) }));
}

// Everything about everyone, as the texts of Armory.lua (see readMember in Store.lua).
// input: { members: [{ name, rank, cls, race, level, prof: [[name, level]], gear: [[slot, id, enchant, suffix]], readAt }], feed, outfits, loot, bears }
// Gives { members: { name: { body, key } }, enchants: { id: text } }. key is what matters for whether something changed: no times.
// Working out one player takes a moment, so it's only done again when something about them (or the bars) changed.
const memory = {};
function remember(kind, name, input, work) {
  const text = JSON.stringify(input), old = (memory[kind] ||= {})[name];
  if (old && old.text === text) return old.result;
  const result = work();
  memory[kind][name] = { text, result };
  return result;
}
const PROFS = ['Alchemy', 'Blacksmithing', 'Enchanting', 'Engineering', 'Herbalism', 'Leatherworking', 'Mining', 'Skinning', 'Tailoring'];
function compute(input, db, known) {
  BANK_LOOTERS = input.loot || []; BEARS = input.bears || [];
  const extra = {}, clean = t => t.replace(/[;~!|"\\\n\t]/g, ' ');
  const enchant = text => {
    if (!text) return '';
    let id = known[text] || known[text.replace(/^HP /, 'Health ')];
    if (!id) { let h = 7; for (const c of text) h = (h * 31 + c.codePointAt(0)) % 800000; id = 100000 + h; extra[id] = clean(text); } // the game doesn't know this number, only the addon
    return '.' + id.toString(36);
  };
  const letter = s => String.fromCharCode(65 + s), slot = ([s, id, ench, suffix, guess]) => letter(s) + id.toString(36) + enchant(ench) + (suffix ? '-' + suffix : '') + (guess ? '?' : '');
  const plain = gear => JSON.stringify(gear.map(g => g.slice(0, 4)));
  const history = { feed: input.feed, outfits: input.outfits }, bars = barsFor(input.members, history, db), out = {};
  for (const m of input.members) {
    const { sets, others, items } = remember('all', m.name, [m.cls, m.level, m.gear, input.feed[m.name], input.outfits[m.name], bars, input.loot, input.bears], () => {
      const sets = setsFor(m, history, db, bars), gears = [m.gear, ...sets.map(s => s.gear)], others = spares(m, history, db, gears);
      return { sets, others, items: looted({ ...m, spares: others }, history, db, gears) };
    });
    const worn = m.gear.map(slot), bySlot = Object.fromEntries(worn.map(t => [t[0], t]));
    const text = times => [m.name, m.rank, m.cls, m.race, m.level,
      m.prof.filter(p => PROFS.includes(p[0])).map(p => PROFS.indexOf(p[0]) + 1 + ('0' + p[1].toString(36)).slice(-2)).join(''), worn.join(''),
      sets.map((s, i) => { // a set only lists the slots that differ from the worn gear; id 0 is an empty slot
        const own = Object.fromEntries(s.gear.map(slot).map(t => [t[0], t]));
        const diff = [...new Set([...Object.keys(bySlot), ...Object.keys(own)])].sort().filter(k => own[k] !== bySlot[k]).map(k => own[k] || k + '0');
        return [s.name, times ? s.seen.toString(36) : s.seen ? 1 : 0, i === 0 && plain(s.gear) === plain(m.gear) ? 'w' : '', diff.join('')].join('~');
      }).join('!'), others.map(([s, id]) => letter(s) + id.toString(36)).join(''),
      items.map((id, i) => (id - (items[i - 1] || 0)).toString(36)).join(','), times ? m.readAt.toString(36) : ''].join(';');
    out[m.name] = { body: text(true), key: text(false) };
  }
  return { members: out, enchants: extra };
}
globalThis.compute = compute;
