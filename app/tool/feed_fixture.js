// Runs the website's own feed.js through a long made-up history and writes down every choice, for test/feed_test.dart.
// node tool/feed_fixture.js <website folder> > test/feed_fixture.json
const web = process.argv[2], F = require(require('path').resolve(web, 'feed.js')), J = n => JSON.parse(require('fs').readFileSync(web + '/' + n + '.json'));
const T = J('surahs'), A = J('audio'), sec = {};
for (const t of T) t.rukus.forEach(([a], i) => { const [L, st] = A[t.ids ? t.ids[i] : t.s + '-' + (i + 1)]; st.forEach((s, k) => sec[t.s + ':' + (a + k)] = (st[k + 1] ?? L) - s) });
const P = J('feed').rows.map(([surah, a, b, level, cont, s, pre], i) => { const vs = [], l = []; for (let v = a; v <= b; v++) { vs.push(surah + ':' + v); l.push(sec[surah + ':' + v]) } return { i, surah, level, cont, vs, sec: l, score: [...s].map(x => x / 9), pre: pre.map(n => i - n) } });
let x = 12345; const rnd = () => (x = (x * 48271) % 2147483647) / 2147483647;
const m = F.fresh(), q = [], out = []; let now = 1.8e12;
for (let n = 0; n < 700; n++) {
  if (n == 60) m.pick.push(5, 11); if (n == 200) F.known(m, Array.from({ length: 30 }, (_, j) => '78:' + (j + 1)), true, now); if (n == 420) { m.start = 3; m.gain = 0 } if (n == 500) m.pick.splice(0, 1, 13);
  const recite = n % 3 == 2, c = F.next(P, m, q.slice(-30), recite, now, rnd); m.log = [...m.log.slice(-4), c.kind]; q.push(c.i); const p = P[c.i], r = rnd();
  if (recite) { for (const k of p.vs) F.grade(m, k, r < .15 ? 0 : r < .3 ? 1 : 2, now); if (F.done(m, p, now) == m.learn.includes(p.i)) F.study(m, p, !F.done(m, p, now)) }
  else { F.heard(m, p, r < .6 ? 'end' : r < .85 ? 'skip' : 'some', now); if (r > .97) F.love(m, p, true); if (r < .06) F.study(m, p, true) }
  now += r * 9e6; out.push([c.kind, c.i, c.why, c.k, +F.level(m).toFixed(9), +m.len.toFixed(9), Object.keys(m.mem).filter(k => F.active(m, k, now)).length])
}
console.log(JSON.stringify({ steps: out, end: m }));
