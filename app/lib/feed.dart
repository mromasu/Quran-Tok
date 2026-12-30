// "TikTok mode" and memorization: what is remembered, how it fades, and what comes next.
// The same rules as the website's feed.js, number for number: test/feed_test.dart compares the two.
import 'dart:math';

import 'package:collection/collection.dart' show mergeSort;

const _min = 6e4, day = 864e5;
double _clamp(num x, num a, num b) => min(b, max(a, x)).toDouble();
int _round(num x) => (x + .5).floor();

/// A passage: what belongs together in a commentary.
class Passage {
  Passage(this.i, this.surah, this.level, this.cont, this.score, this.pre, this.vs, this.sec);
  final int i, surah, level;

  /// The story goes on from the passage before.
  final bool cont;
  final List<double> score;

  /// Earlier passages that this one builds on.
  final List<int> pre;

  /// Its verses as 'surah:verse', and how long each is recited, in seconds.
  final List<String> vs;
  final List<double> sec;
}

/// Everything kept on this device about what was heard and learned. The website keeps the same shape.
class Memory {
  Memory();
  num start = 1, gain = 0, len = 70;
  List<int> pick = [], learn = [], love = [];
  List<double> taste = List.filled(16, 0);

  /// Each verse: [times recalled in a row, ease, wait in days, last check in minutes].
  Map<String, List<num>> mem = {};
  Map<int, int> heard = {};
  List<String> log = [];

  factory Memory.of(Map<String, dynamic> j) {
    final m = Memory();
    List<int> ints(k) => [for (final x in j[k] ?? const []) (x as num).toInt()];
    m
      ..start = j['start'] ?? 1
      ..gain = j['gain'] ?? 0
      ..len = j['len'] ?? 70
      ..pick = ints('pick')
      ..learn = ints('learn')
      ..love = ints('love')
      ..log = [...?j['log']?.cast<String>()]
      ..mem = {for (final e in (j['mem'] as Map? ?? {}).entries) e.key as String: [...(e.value as List).cast<num>()]}
      ..heard = {for (final e in (j['heard'] as Map? ?? {}).entries) int.parse(e.key as String): (e.value as num).toInt()};
    if (j['taste'] case final List t when t.length == 16) m.taste = [for (final x in t) (x as num).toDouble()];
    return m;
  }

  Map<String, dynamic> json() => {
        'v': 2, 'start': start, 'gain': gain, 'pick': pick, 'taste': taste, 'len': len, 'mem': mem, 'learn': learn, 'love': love,
        'heard': {for (final e in heard.entries) '${e.key}': e.value}, 'log': log,
      };

  // ---- memory ----
  // The waits follow SM-2 (P. Wozniak, 1987): 1 day, 6 days, then the last wait times the ease.
  // Strength falls from 1 to 0.9 over the wait (then the check is due), and the verse stops counting as known below 0.8, about twice the wait.
  double _age(List<num> e, num now) => (now - e[3] * _min) / day;
  double strength(String k, num now) {
    final e = mem[k];
    return e != null && e[2] != 0 ? pow(.9, max(0, _age(e, now)) / e[2]).toDouble() : 0;
  }

  bool active(String k, num now) => strength(k, now) >= .8;
  bool due(String k, num now) {
    final e = mem[k];
    return e != null && e[2] > 0 && _age(e, now) >= e[2];
  }

  /// g: 0 forgot, 1 hard, 2 knew it. A check long before its time does not lengthen the wait.
  void grade(String k, int g, num now) {
    final e = mem[k] ?? [0, 2.5, 0, 0], q = const [2, 3, 5][g];
    if (g == 0) {
      if (mem[k] != null) mem[k] = [0, e[1], 0, _round(now / _min)];
      return;
    }
    if (e[2] != 0 && _age(e, now) < e[2] * .5) return;
    final n = e[0].toInt() + 1, ease = max(1.3, e[1] + .1 - (5 - q) * (.08 + (5 - q) * .02));
    final w = n == 1 ? 1 : n == 2 ? 6 : _round(e[2] * e[1]);
    mem[k] = [n, double.parse(ease.toStringAsFixed(2)), min(w, 365), _round(now / _min)];
  }

  /// A surah known already: its first checks are spread over the next two weeks.
  void known(List<String> ks, bool on, num now) {
    for (final (j, k) in ks.indexed) {
      if (!on) {
        mem.remove(k);
      } else if (!active(k, now)) {
        mem[k] = [2, 2.5, 2 + j * 7 % 13, _round(now / _min)];
      }
    }
  }

  bool done(Passage p, num now) => p.vs.every((k) => active(k, now));

  // ---- taste ----
  double get level => _clamp(start + gain / 60, 1, 4);
  double like(int k) => _clamp((pick.contains(k) ? .6 : 0) + taste[k], -.6, 1.6);
  void _learn(Passage p, double by) {
    for (final (k, s) in p.score.indexed) {
      if (s >= .3) taste[k] = _clamp(taste[k] + by * s, -.6, 1);
    }
  }

  /// how: 'end', 'skip' or 'some'.
  void hear(Passage p, String how, num now) {
    final big = length(p) > len * .8;
    if (how == 'end') {
      _learn(p, .05);
      if ((heard[p.i] ?? 0) == 0) gain++;
      len = _clamp(len * (big ? 1.06 : 1.01), 40, 420);
    } else if (how == 'skip') {
      _learn(p, -.08);
      gain -= .4;
      len = _clamp(len * (big ? .9 : .98), 40, 420);
    }
    heard[p.i] = (now / day).floor() * (how == 'skip' ? -1 : 1);
    gain = _clamp(gain, (1 - start) * 60, (4 - start) * 60);
  }

  bool _flip(List<int> a, int x, bool on) {
    final had = a.contains(x);
    if (on && !had) a.add(x);
    if (!on && had) a.remove(x);
    return on != had;
  }

  void setLove(Passage p, bool on) {
    if (_flip(love, p.i, on)) _learn(p, on ? .25 : -.25);
  }

  void setLearn(Passage p, bool on) {
    if (_flip(learn, p.i, on)) _learn(p, on ? .1 : -.1);
  }

  /// The interest a passage is shown under. "Allah" fits almost everything, so a narrower one goes first.
  int topic(Passage p, [List<int>? ks]) {
    var b = 0;
    var v = 0.0;
    for (final k in ks ?? List.generate(16, (k) => k)) {
      final s = p.score[k] * (ks != null ? 1 : .6 + max(0, like(k)) - (k != 0 ? 0 : .25));
      if (s > v) {
        v = s;
        b = k;
      }
    }
    return b;
  }
}

double length(Passage p) => p.sec.fold(0.0, (a, b) => a + b);

typedef Choice = ({String kind, int i, String why, int k});

/// What comes next. q: the passages already in the list, the last one newest. recite: the choice is for reciting from memory, not for listening.
Choice next(List<Passage> P, Memory m, List<int> q, {bool recite = false, num? at, double Function()? random}) {
  final now = at ?? DateTime.now().millisecondsSinceEpoch, rnd = random ?? Random().nextDouble;
  List<int> tail(int n) => q.sublist(max(0, q.length - n));
  final recent = tail(30).toSet(), last = m.log.lastOrNull;
  int heard(int i) => m.heard[i] ?? 0;
  Choice say(String kind, int i, String why, [List<int>? ks]) => (kind: kind, i: i, why: why, k: m.topic(P[i], ks));
  if (recite) {
    // 1. Keep what is known: the passage whose check is most overdue.
    final late = <(Passage, double)>[];
    var all = 0;
    for (final p in P) {
      final v = p.vs.where((k) => m.due(k, now)).toList();
      if (v.isEmpty) continue;
      all += v.length;
      if (!tail(2).contains(p.i)) late.add((p, v.map((k) => m._age(m.mem[k]!, now) / m.mem[k]![2]).reduce(max)));
    }
    if (late.isNotEmpty) {
      mergeSort(late, compare: (a, b) => b.$2.compareTo(a.$2));
      return say('check', late.first.$1.i, 'check');
    }
    // 2. The passages being learned take turns, the one not seen for longest first. Now and then something new, unless many checks are waiting.
    final S = m.learn.where((i) => !tail(2).contains(i)).toList();
    mergeSort(S, compare: (a, b) => q.lastIndexOf(a) - q.lastIndexOf(b));
    if (S.isNotEmpty && (all > 19 || m.learn.length > 4 || last != 'learn' || rnd() < .6)) return say('learn', S.first, 'learn');
  }
  // 3. Listen. A story goes on to its end unless it was skipped.
  if (q.isNotEmpty) {
    final from = P[q.last], on = from.i + 1 < P.length ? P[from.i + 1] : null;
    if (on != null && on.cont && !recent.contains(on.i) && heard(from.i) >= 0) return say('listen', on.i, 'more');
  }
  int back(int i) {
    while (P[i].cont && heard(i - 1) == 0 && !recent.contains(i - 1)) {
      i--;
    }
    return i;
  }

  final soon = [for (final i in tail(3)) P[i]], today = (now / day).floor();
  final L = m.level, mine = <int>[], far = <int>[];
  for (var k = 0; k < 16; k++) {
    if (m.like(k) >= .35) {
      mine.add(k);
    } else if (k != 0 && m.like(k) > -.3) {
      far.add(k);
    }
  }
  // The graph: a passage is readier when the earlier passages it builds on are known by heart (1) or at least heard (a half). It is never closed.
  double ready(Passage p) => p.pre.isEmpty ? .5 : p.pre.fold(0.0, (s, a) => s + (m.done(P[a], now) ? 1 : heard(a) > 0 ? .5 : 0)) / p.pre.length;
  double base(Passage p) {
    final h = heard(p.i);
    if (recent.contains(p.i) || h != 0 && today - h.abs() < 30 || p.level > L.floor() + 1) return 0;
    final l = length(p);
    return (exp(-pow((p.level - L) / .55, 2)) + (p.level < L ? .03 : 0)) *
        (l > m.len ? exp(-pow(log(l / m.len) / .8, 2)) : 1) *
        (soon.any((x) => x.surah == p.surah) ? .35 : 1) *
        (h != 0 ? .4 : 1) *
        (.5 + rnd());
  }

  int? best(double Function(Passage) w) {
    var c = <(Passage, double)>[];
    for (final p in P) {
      var b = base(p);
      if (b != 0) b *= w(p);
      if (b > 0) c.add((p, b));
    }
    mergeSort(c, compare: (a, b) => b.$2.compareTo(a.$2));
    c = [for (final (p, b) in c.take(40)) (p, b * (.35 + ready(p)))];
    mergeSort(c, compare: (a, b) => b.$2.compareTo(a.$2));
    c = c.take(14).toList();
    var t = c.fold(0.0, (s, x) => s + x.$2) * rnd();
    for (final x in c) {
      if ((t -= x.$2) <= 0) return x.$1.i;
    }
    return c.lastOrNull?.$1.i;
  }

  double fit(Passage p, List<int> ks) => ks.fold(0.0, (s, k) => max(s, p.score[k]));
  // One in six leaves the comfort zone: a topic they have not taken up, best where it meets one they like.
  if (mine.isNotEmpty && far.isNotEmpty && rnd() < 1 / 6) {
    final i = best((p) {
      final n = fit(p, far);
      return n < .5 ? 0 : n * n * (.25 + fit(p, mine));
    });
    if (i != null) return say('listen', back(i), 'new', far);
  }
  final tired = soon.length == 3 ? mine.where((k) => soon.every((x) => x.score[k] >= .5)).toList() : const <int>[];
  final i = best((p) {
    var s = 0.0, bad = 0.0;
    for (var k = 0; k < 16; k++) {
      s = max(s, p.score[k] * m.like(k) * (k != 0 ? 1 : .6) * (tired.contains(k) && mine.length > 1 ? .4 : 1));
      if (k != 0) bad = min(bad, p.score[k] * m.like(k));
    }
    return (mine.isNotEmpty ? .06 + s * s : 1) * (1 + bad);
  });
  int j;
  if (i != null) {
    j = back(i);
  } else {
    final rest = P.where((p) => !recent.contains(p.i)).toList();
    mergeSort(rest, compare: (a, b) => heard(a.i).abs() - heard(b.i).abs());
    j = rest.first.i;
  }
  return say('listen', j, 'topic', mine.isNotEmpty && fit(P[j], mine) >= .3 ? mine : null);
}
