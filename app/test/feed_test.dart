import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_playlist/feed.dart';
import 'package:quran_playlist/quran.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('chooses, step for step, what the website chooses', () async {
    final P = (await Quran.load('en')).passages;
    final f = jsonDecode(File('test/feed_fixture.json').readAsStringSync());
    var x = 12345;
    double rnd() => (x = x * 48271 % 2147483647) / 2147483647;
    final m = Memory(), q = <int>[];
    num now = 1.8e12;
    for (final (n, e) in (f['steps'] as List).indexed) {
      if (n == 60) m.pick.addAll([5, 11]);
      if (n == 200) m.known([for (var j = 1; j <= 30; j++) '78:$j'], true, now);
      if (n == 420) {
        m.start = 3;
        m.gain = 0;
      }
      if (n == 500) m.pick[0] = 13;
      final recite = n % 3 == 2, c = next(P, m, q.length > 30 ? q.sublist(q.length - 30) : q, recite: recite, at: now, random: rnd);
      m.log = [...m.log.skip(m.log.length > 4 ? m.log.length - 4 : 0), c.kind];
      q.add(c.i);
      final p = P[c.i], r = rnd();
      if (recite) {
        for (final k in p.vs) {
          m.grade(k, r < .15 ? 0 : r < .3 ? 1 : 2, now);
        }
        if (m.done(p, now) == m.learn.contains(p.i)) m.setLearn(p, !m.done(p, now));
      } else {
        m.hear(p, r < .6 ? 'end' : r < .85 ? 'skip' : 'some', now);
        if (r > .97) m.setLove(p, true);
        if (r < .06) m.setLearn(p, true);
      }
      now += r * 9e6;
      expect([c.kind, c.i, c.why, c.k], e.sublist(0, 4), reason: 'step $n');
      expect(m.level, closeTo(e[4], 1e-6));
      expect(m.len, closeTo(e[5], 1e-6));
      expect(m.mem.keys.where((k) => m.active(k, now)).length, e[6], reason: 'step $n');
    }
    expect(m.mem, Memory.of(f['end']).mem);
    expect(Memory.of(jsonDecode(jsonEncode(m.json()))).json(), m.json());
  });
}
