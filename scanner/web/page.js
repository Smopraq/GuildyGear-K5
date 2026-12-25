// Runs inside the armory's own page: fetches one page like a click would, and gives back only what matters on it.
// The data sits in the page as Next.js text, with stream markers such as "1d:o5bc," that can split a value; those go first.
async (kind, url) => {
  const stop = new AbortController(), timer = setTimeout(() => stop.abort(), 60000);
  try {
    const r = await fetch(url, { cache: 'no-store', signal: stop.signal });
    if (!r.ok) return { http: r.status, blocked: r.headers.get('cf-mitigated') === 'challenge' || r.status === 403 };
    const html = await r.text();
    if (/<title>Just a moment/i.test(html)) return { http: 403, blocked: true };
    const raw = [...html.matchAll(/<script[^>]*>self\.__next_f\.push\(([\s\S]*?)\)<\/script>/g)].map(m => { try { const a = JSON.parse(m[1]); return typeof a[1] === 'string' ? a[1] : ''; } catch { return ''; } }).join('');
    const mark = raw.match(/(?:^|\n)([0-9a-f]+):o1,~/), f = mark ? raw.replace(new RegExp(mark[1] + ':o[0-9a-f]+,', 'g'), '') : raw;
    const last = Math.max(1, ...[...f.matchAll(/\?page=(\d+)/g)].map(m => +m[1]));

    if (kind === 'guild') {
      const rows = {};
      for (const t of f.split('["$","tr","').slice(1)) {
        if (!t.slice(0, 600).includes('/character/')) continue;
        const p = re => (t.match(re) || [])[1], name = t.slice(0, t.indexOf('"')), o = rows[name] ||= {};
        const k = p(/"guildRank",[\s\S]{0,400}?"children":"(Rank \d+|Guild Leader)"/);
        const row = { rank: k === 'Guild Leader' ? 0 : k ? +k.slice(5) : undefined, cls: p(/Classes\/[^"]*"[^}]*?"alt":"([^"]*)"/), race: p(/Races\/[^"]*"[^}]*?"alt":"([^"]*)"/), level: +p(/"level",\{[^}]*"children":(\d+)/) || undefined };
        for (const q in row) o[q] ??= row[q];
      }
      return { rows, last };
    }
    if (kind === 'activity') return { events: [...f.matchAll(/"tr","(\d+)-(\d+)-(\d+)"/g)].map(m => [+m[1], +m[2], +m[3]]), last };

    const gear = {}, prof = {};
    for (const m of f.matchAll(/\["\$","\$L\w+","(\d+)",\{"url":"([^"]*item\/tooltip\?[^"]*)","children":\["\$","a",null,\{"href":"[^"]*","className":"[^"]*_slot"[^}]*?"aria-label":("(?:[^"\\]|\\.)*")(?:(?!item\/tooltip)[\s\S])*?"data-quality":(\d+)/g)) {
      const q = new URL(m[2], location.origin).searchParams;
      gear[m[1]] = [+m[1], +q.get('id'), q.get('enchant') || '', +(q.get('randomProperty') || 0)];
    }
    for (const m of f.matchAll(/"\$L\w+","(\d+)-\d+",\{"name":"([^"]*)","expansion":0,"recipes"(?:(?!"recipes")[\s\S])*?_blockValue num","children":(\d+)/g)) prof[m[2]] = +m[3];
    return { gear: Object.values(gear), prof: Object.entries(prof), events: [...f.matchAll(/"(\d+)-(1\d{9})-(\d+)"/g)].map(m => [+m[1], +m[2], +m[3]]) };
  } catch (e) {
    return { error: String(e && e.message || e) };
  } finally { clearTimeout(timer); }
}
