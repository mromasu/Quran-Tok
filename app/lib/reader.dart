// The state of the app: where the listener is, what plays, what is repeated, TikTok mode and Memorize. The widgets only show it.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'ear.dart';
import 'feed.dart' as feed_rules;
import 'feed.dart' show Memory, Passage;
import 'quran.dart';
import 'sound.dart';
import 'store.dart';
import 'words.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

/// A repeated range: slide positions and the number of rounds, 0 = until stopped.
typedef Range = ({int a, int b, int n});

class Word {
  Word(this.v, this.k, this.text);
  final int v, k;
  String text;
  bool said = false, bad = false;

  /// Tajweed hints on this word.
  List<String>? hints;
}

/// One section being recited from memory.
class Recital {
  Recital(this.box, this.s, this.vs, this.words);
  final Box box;
  final int s;
  final List<int> vs;
  final List<Word> words;

  /// How each verse went (0 forgot, 1 hard, 2 knew), and what was remembered before that.
  Map<int, int> res = {};
  Map<int, List<num>?> was = {};
  Set<int> seen = {};
  bool shown = false, over = false;
  List<String>? hint;
  int? get next => vs.where((v) => res[v] == null).firstOrNull;
  bool visible(Word w) => shown || w.said || seen.contains(w.v) || res[w.v] != null;
}

class Listening {
  Listening(this.c, this.from, this.far) : first = far + 1;
  final Recital c;
  final int from, first;
  int far;
  Take? take;
  final jumps = <(int, int)>[];
  Timer? idle, last;
}

/// What the strip of verses on the screen has to do. The screen provides it.
abstract class Strip {
  /// Moves one place (dir 1 or -1) to the current slide, or changes it in place (dir 0).
  void show(int dir, {double? speed, double? velocity});
  void reset();
  void trim();
}

const mistakes = {'wrong_word', 'omitted_word', 'added_word', 'skipped_passage'};
const pairs = {'qaf_kaf': 'ق ك', 'sad_sin': 'ص س', 'dad_dal': 'ض د', 'ta_ta': 'ط ت', 'h_ha': 'ح ه', 'ain_hamza': 'ع ء', 'dhal_zay': 'ذ ز د', 'tha_sin': 'ث س ت', 'zha_dhal': 'ظ ذ ز ض', 'kha_ha': 'خ ح غ', 'shin_sin': 'ش س'};

class Reader extends ChangeNotifier {
  Reader(this.quran, this.store, this.sound, this.ear) : list = quran.slides {
    final l = store.get('lang', 'en');
    lang = quran.langs.contains(l) ? l : 'en';
    i = quran.words(lang);
    each = store.get('each', 1);
    tajweed = store.get('tajweed', 0) == 1;
    sizes = {for (final e in (store.get('size', {}) as Map).entries) e.key as String: (e.value as num).toDouble()};
    try {
      m = Memory.of(store.get('memory', <String, dynamic>{}));
    } catch (_) {
      m = Memory();
    }
    final at = store.get('at'), g = store.get('range');
    if (at is List) pos = max(0, at[1] > 0 ? quran.at['${at[0]}:${at[1]}'] ?? 0 : list.indexWhere((q) => q.v == 0 && q.x.id == at[2]));
    if (g is Map) {
      final a = quran.at['${g['a'][0]}:${g['a'][1]}'], b = quran.at['${g['b'][0]}:${g['b'][1]}'];
      if (a != null && b != null && b >= a && list[a].t == list[b].t && pos >= a && pos <= b) range = (a: a, b: b, n: g['n']);
    }
    sound
      ..onNext = _onNext
      ..onEnd = _onEnd
      ..onError = _noSound
      ..onWait = (w) {
        if (waiting != (w && on)) {
          waiting = w && on;
          notifyListeners();
        }
      }
      ..onOutside = (p) {
        if (p == on || memorize) return;
        if (!p) {
          stop();
        } else if (_loaded == q.n) {
          on = true;
          _tell();
        }
      };
    if (store.get('mode') == true) setFeed(true);
    if (store.get('memo') == true) setMemorize(true);
    _tell();
  }

  final Quran quran;
  final Store store;
  final Sound sound;
  final Ear ear;
  Strip? strip;

  // ---- language and sizes ----
  late String lang;
  late Words i;
  late Map<String, double> sizes;
  int _asked = 0;
  Future<void> setLang(String l) async {
    final my = ++_asked;
    if (l == lang) return;
    await quran.need(l);
    if (my != _asked) return;
    lang = l;
    i = quran.words(l);
    store.set('lang', l);
    _tell();
  }

  void setSize(String k, double? v) {
    v == null ? sizes.clear() : sizes[k] = v;
    store.set('size', sizes);
    notifyListeners();
  }

  // ---- a short message ----
  final message = ValueNotifier<String?>(null);
  Timer? _hush;
  void say(String s) {
    message.value = s;
    _hush?.cancel();
    _hush = Timer(const Duration(seconds: 6), () => message.value = null);
  }

  // ---- place ----
  /// The slides in use: all of them, or those of TikTok mode, which grow as they are heard.
  List<Slide> list;
  final List<Slide> _feedList = [];
  int pos = 0, part = 0;
  bool on = false, waiting = false, feed = false, memorize = false;
  int each = 1, said = 0, round = 0;
  Range? range;
  Slide get q => list[pos];
  Box get box => q.box;
  Passage? passage([Slide? s]) => switch (quran.passageOf[(s ?? q).key]) { final int i => quran.passages[i], _ => null };
  Slide? slideAt(int n) => n >= 0 && n < list.length ? list[n] : null;

  int _home = 0, _feedPos = 0;
  Range? _homeRange;
  double? _want;
  bool _tail = false, dragging = false, holding = false, _pending = false;
  int _loaded = -1, _was = 0;
  Timer? _soon;

  void _save() {
    if (feed) {
      final b = box as Pick;
      store.set('feed', {'n': {'kind': b.kind, 'i': b.i, 'why': b.why, 'k': b.k}, 'o': pos - b.q0});
    } else {
      store.set('at', [q.t.s, q.v, q.x.id]);
    }
  }

  void _keep() {
    store.set('each', each);
    final r = range;
    store.set('range', r == null ? null : {'a': [list[r.a].t.s, list[r.a].v], 'b': [list[r.b].t.s, list[r.b].v], 'n': r.n});
  }

  void _tell() {
    if (memorize) _page();
    sound.show(i.song(q.t.named(lang), q.v), on);
    _awake();
    notifyListeners();
  }

  bool _lit = false;
  void _awake() {
    final l = on || rec != null;
    if (l == _lit) return;
    _lit = l;
    WakelockPlus.toggle(enable: l).catchError((_) {});
  }

  void _show(int dir, {double? speed, double? velocity}) {
    if (feed) _ensure();
    strip?.show(dir, speed: speed, velocity: velocity);
    _tell();
  }

  // ---- sound ----
  /// Seconds into the current verse, or null when its recording is not the one loaded.
  double? get clock => _loaded == q.n && !_tail ? sound.position : null;

  /// How far the current verse has been played, 0 to 1.
  double get progress {
    final c = clock;
    return c == null || c > q.len + .3 ? 0 : min(1, c / q.len);
  }

  bool get _loops => !feed && q.v > 0 && (each == 0 || said + 1 < each) || range != null && pos == range!.b && (range!.n == 0 || round + 1 < range!.n);

  /// The slide that follows the current one: the same verse again, the start of the range, or the next.
  int? get _ahead {
    if (!feed && q.v > 0 && (each == 0 || said + 1 < each)) return pos;
    final r = range;
    if (r != null && pos == r.b && (r.n == 0 || round + 1 < r.n)) return r.a;
    return pos + 1 < list.length ? pos + 1 : null;
  }

  int? get _aheadFile => switch (_ahead) { final int k => list[k].n, _ => null };
  void _line() {
    if (on && !_tail && _loaded == q.n) sound.queue(_aheadFile);
  }

  Future<void> play([double? at]) async {
    _soon?.cancel();
    _tail = false;
    if (memorize) return;
    on = true;
    if (feed) _ensure();
    _loaded = q.n;
    _tell();
    await sound.play(q.n, at ?? 0, _aheadFile);
  }

  void stop() {
    on = _tail = waiting = false;
    _soon?.cancel();
    sound.pause();
    _tell();
  }

  void toggle() {
    if (memorize) {
      voice();
      return;
    }
    if (on) return stop();
    final c = clock, t = _want;
    _want = null;
    if (t == null && c != null && c > 0 && c < q.len - .1) {
      on = true;
      _tell();
      sound.resume();
      _line();
    } else {
      play(t);
    }
  }

  void _noSound() {
    if (!on) return;
    _loaded = -1;
    stop();
    say(i['noAudio']);
  }

  // After a swipe or a button: hush now, and start the recitation when the new verse is in place. Quick moves in a row start it only once.
  void _later([double? at]) {
    _tail = false;
    _loaded = -1;
    sound.pause();
    _soon?.cancel();
    final s = SchedulerBinding.instance.lifecycleState;
    if (s != null && s != AppLifecycleState.resumed) {
      play(at);
    } else {
      _soon = Timer(const Duration(milliseconds: 190), () => play(at));
    }
  }

  void _onNext() {
    if (!on) return;
    if (_tail) {
      _tail = false;
      _loaded = q.n;
      _line();
      _tell();
    } else if (holding) {
      _pending = true;
    } else {
      _done();
      _loaded = q.n;
      _line();
    }
  }

  void _onEnd() {
    if (on && !holding && !dragging) _done(false);
  }

  /// The current verse has been heard to its end, and [flows]: the next one follows by itself.
  void _done([bool flows = true]) {
    if (!feed && q.v > 0 && (each == 0 || said + 1 < each)) {
      said++;
      return _again(pos, flows);
    }
    said = 0;
    final r = range;
    if (r != null && pos == r.b) {
      if (r.n == 0 || round + 1 < r.n) {
        round++;
        return _again(r.a, flows);
      }
      range = null;
      round = 0;
      _keep();
    }
    if (pos + 1 >= list.length) {
      stop();
      return say(i['end']);
    }
    _left(pos, pos + 1, true);
    pos++;
    part = 0;
    _save();
    _show(1, speed: 11);
    if (!flows) play();
  }

  void _again(int k, bool flows) {
    final back = k != pos || part > 0;
    pos = k;
    part = 0;
    _save();
    back ? _show(-1, speed: 11) : _tell();
    if (!flows) play();
  }

  /// Called for every frame while something plays. The next verse starts to move a moment before the current one ends, in the silence after it.
  void tick() {
    if (!on || dragging || holding || _tail || !sound.playing) return;
    final t = clock;
    if (t == null) return;
    final end = sound.duration ?? q.len, lead = min(.22, end / 4);
    if (!_loops && pos + 1 < list.length && end > .5 && t >= end - lead && t < end + 1) {
      _tail = true;
      _done();
      return;
    }
    if (t < q.len + .2) {
      var k = 0;
      for (final (j, p) in quran.parts(q).indexed) {
        if (t >= (p[2] as num) - .16) k = j + 1;
      }
      if (k != part) {
        part = k;
        _show(0);
      }
    }
  }

  // ---- moving ----
  void go(int k, {int? dir, double? speed, double? velocity}) {
    if (k < 0 || k >= list.length) return;
    dir ??= (k - pos).sign;
    final o = on;
    _left(pos, k);
    pos = k;
    part = 0;
    said = 0;
    _want = null;
    _pending = false;
    final r = range;
    if (r != null && (k < r.a || k > r.b)) {
      range = null;
      round = 0;
      _keep();
    }
    _save();
    if (o) _later();
    _show(dir, speed: speed ?? 14, velocity: velocity);
  }

  void verse(int d) => go(pos + d, dir: d);

  /// To the next or previous surah. In Memorize: section. In TikTok mode: passage.
  void surah(int d) {
    if (memorize && !feed) {
      final r = q.r + d;
      if (r >= 0 && r < quran.sections.length) go(quran.sections[r].q0, dir: d);
      return;
    }
    if (feed) {
      final b = box;
      if (d > 0) return go(b.q1 + 1, dir: 1);
      if (pos > b.q0 && !memorize) return go(b.q0, dir: -1);
      if (b.q0 > 0) go(list[b.q0 - 1].box.q0, dir: -1);
      return;
    }
    if (d < 0 && pos > q.t.q0 + 1) return go(q.t.q0, dir: -1);
    final k = quran.surahs.indexOf(q.t) + d;
    if (k >= 0 && k < quran.surahs.length) go(quran.surahs[k].q0, dir: d);
  }

  /// To one of the further slides of a long verse.
  void toPart(int k) {
    part = k;
    final t = quran.partTime(q, k);
    _show(0);
    on ? play(t) : _want = t;
  }

  /// A finger looks through the verses on the line.
  void scrubStart() {
    _was = pos;
    dragging = true;
    _soon?.cancel();
    sound.pause();
  }

  void scrub(int k) {
    if (k == pos) return;
    pos = k;
    part = 0;
    _show(0);
  }

  void scrubEnd() {
    if (!dragging) return;
    dragging = false;
    final k = pos;
    pos = _was;
    _loaded = -1;
    go(k, dir: 0);
  }

  void holdEnd() {
    holding = false;
    if (!_pending) return;
    _pending = false;
    if (!on) return;
    _done();
    _loaded = q.n;
    _line();
  }

  // ---- repeat ----
  void setEach(int n) {
    each = n;
    said = 0;
    _keep();
    _line();
    _tell();
  }

  void setRange(int a, int b, int n) {
    if (b < a) b = a;
    range = n == 1 ? null : (a: a, b: b, n: n);
    round = said = 0;
    _keep();
    if (range != null && (pos < a || pos > b)) {
      go(a);
    } else {
      _line();
      _tell();
    }
  }

  // ---- TikTok mode ----
  late Memory m;
  void _keepMemory() => store.set('memory', m.json());
  void _add(Pick b) {
    b.q0 = _feedList.length;
    for (final k in quran.passages[b.i].vs) {
      final s = quran.slides[quran.at[k]!];
      _feedList.add(Slide(s.x, s.r, s.v, s.n, s.t0, s.t1, b));
    }
    b.q1 = _feedList.length - 1;
  }

  void _pick() {
    final l = <int>[];
    for (var k = _feedList.length - 1; k >= 0 && l.length < 30; k = _feedList[k].pick!.q0 - 1) {
      l.insert(0, _feedList[k].pick!.i);
    }
    final n = feed_rules.next(quran.passages, m, l, recite: memorize);
    m.log = [...m.log.skip(max(0, m.log.length - 4)), n.kind];
    _add(Pick(n.kind, n.i, n.why, n.k));
  }

  // There is always a passage after the current one.
  void _ensure() {
    while (_feedList.isEmpty || pos < _feedList.length && _feedList.last.pick == _feedList[pos].pick) {
      _pick();
    }
  }

  // Drops what was chosen after the current passage, when something it depends on has changed.
  void _fresh() {
    if (!feed || holding) return;
    _feedList.length = box.q1 + 1;
    strip?.trim();
    _ensure();
    _line();
  }

  // Leaving a passage in TikTok mode: what was heard of it teaches the choice.
  void _left(int k, int to, [bool full = false]) {
    final s = list[k], b = s.box;
    if (rec != null && (to < b.q0 || to > b.q1)) end();
    if (b is! Pick || to <= b.q1 || to < k || memorize || b.told) return;
    b.told = true;
    final f = (k - b.q0 + (full ? 1 : progress)) / (b.q1 - b.q0 + 1);
    m.hear(quran.passages[b.i], f >= .8 ? 'end' : f <= .4 ? 'skip' : 'some', _now());
    _keepMemory();
  }

  /// Switches between the two lists. Each keeps its place.
  void setFeed(bool f) {
    if (f == feed) return;
    final o = on;
    if (o) stop();
    if (rec != null) end();
    if (f) {
      _home = pos;
      _homeRange = range;
      range = null;
      round = 0;
      final s = _feedList.isEmpty ? store.get('feed') : null;
      list = _feedList;
      pos = _feedPos;
      if (s is Map && s['n']['i'] is int && s['n']['i'] < quran.passages.length) {
        _add(Pick(s['n']['kind'], s['n']['i'], s['n']['why'], s['n']['k']));
        pos = min(s['o'] as int, _feedList.length - 1);
      }
    } else {
      _feedPos = pos;
      list = quran.slides;
      pos = _home;
      range = _homeRange;
    }
    feed = f;
    store.set('mode', f);
    part = said = 0;
    _want = null;
    _loaded = -1;
    if (f) _ensure();
    strip?.reset();
    _show(0);
    if (o) play();
  }

  void love() {
    final p = passage()!;
    m.setLove(p, !m.love.contains(p.i));
    _keepMemory();
    _tell();
  }

  /// The passage waits for the next time Memorize is on.
  void learn() {
    final p = passage()!, f = !m.learn.contains(p.i);
    m.setLearn(p, f);
    _keepMemory();
    if (f) say(i['added']);
    _fresh();
    _tell();
  }

  void pickTopic(int k) => _change(() => m.pick.contains(k) ? m.pick.remove(k) : m.pick.add(k));
  void startAt(int level) => _change(() {
        m.start = level;
        m.gain = 0;
      });
  void setKnown(int s, int n, bool on) => _change(() => m.known([for (var v = 1; v <= n; v++) '$s:$v'], on, _now()));
  void _change(void Function() f) {
    f();
    _keepMemory();
    _fresh();
    _tell();
  }

  int get dueCount {
    final now = _now();
    return m.mem.keys.where((k) => m.due(k, now)).length;
  }

  String passageName(Passage p) {
    final t = quran.surahs.firstWhere((t) => t.s == p.surah), a = p.vs.first.split(':')[1], b = p.vs.last.split(':')[1];
    return '${t.named(lang)} ${a == b ? a : '$a–$b'}';
  }

  /// The line under the switch: why this passage was chosen. The first part is shown strongly.
  (String, String) get tag {
    final b = box as Pick, p = quran.passages[b.i], t = i.list('topics')[b.k], now = _now();
    if (memorize && b.kind == 'check') return (i.why('check'), '');
    final plain = b.why == 'topic' || b.kind == 'check';
    final pre = p.pre.where((x) => quran.passages[x].vs.any((k) => m.active(k, now))).firstOrNull ?? p.pre.where((x) => (m.heard[x] ?? 0) > 0).firstOrNull;
    return (plain ? t : i.why(b.why), '${plain ? '' : ' · $t'}${pre != null && b.why != 'more' ? ' · ${i.builds(passageName(quran.passages[pre]))}' : ''}');
  }

  // ---- Memorize ----
  // The whole section (or passage) on one page, every word hidden behind a line. It is recited from memory, and the words appear as they are heard.
  late bool tajweed;
  Recital? c;
  Listening? rec;
  bool micBusy = false;
  int percent = 0, _turn = 0;
  String note = '';
  static final _letters = RegExp('[\u0621-\u064a\u0671]');

  void setTajweed(bool t) {
    tajweed = t;
    store.set('tajweed', t ? 1 : 0);
    notifyListeners();
  }

  /// The voice model is made ready as soon as the app has opened, so the microphone answers at once.
  Future<void> loadEar() => ear.load((p) {
        if (p == percent) return;
        percent = p;
        if (micBusy) note = p > 0 ? i.get(p) : i.me('warm');
        notifyListeners();
      }).whenComplete(() {
        percent = 0;
        notifyListeners();
      });

  void setMemorize(bool f) {
    if (f == memorize) return;
    if (rec != null) end();
    _turn++;
    if (on) stop();
    memorize = f;
    store.set('memo', f);
    c = null;
    note = '';
    part = 0;
    _fresh();
    if (!f) sound.restore();
    _show(0);
    if (f) loadEar().catchError((_) {});
  }

  /// "Check them now": the passage that has waited longest.
  void checkDue() {
    setFeed(true);
    setMemorize(true);
    if ((box as Pick).kind == 'check' && (c?.res.isEmpty ?? true)) return;
    _fresh();
    go(box.q1 + 1, dir: 1);
  }

  void _page() {
    final b = box;
    if (c?.box == b) return;
    final s = list[b.q1].t.s, vs = [for (var k = b.q0; k <= b.q1; k++) if (list[k].v > 0) list[k].v], words = <Word>[];
    for (final v in vs) {
      var k = 0;
      var before = '';
      Word? w;
      for (final t in quran.verse(s, v).split(RegExp(r'\s+')).where((t) => t.isNotEmpty)) {
        if (!_letters.hasMatch(t)) {
          // Pause signs stay with their word.
          w == null ? before += '$t ' : w.text += ' $t';
          continue;
        }
        words.add(w = Word(v, ++k, before + t));
        before = '';
      }
    }
    note = '';
    c = Recital(b, s, vs, words);
  }

  // Keeps how a verse went. Correcting it later starts again from what was remembered before.
  void _give(Recital c, int v, int g) {
    final k = '${c.s}:$v', p = quran.passages[quran.passageOf[k]!], now = _now();
    if (!c.was.containsKey(v)) c.was[v] = m.mem[k] == null ? null : [...m.mem[k]!];
    c.was[v] == null ? m.mem.remove(k) : m.mem[k] = [...c.was[v]!];
    final before = m.done(p, now);
    m.grade(k, g, now);
    c.res[v] = g;
    final after = m.done(p, now);
    if (after == m.learn.contains(p.i)) m.setLearn(p, !after);
    if (after && !before) {
      c.over = true;
      m.gain = min(m.gain + 3, (4 - m.start) * 60);
    }
  }

  void _kept() {
    _keepMemory();
    _fresh();
    _tell();
  }

  void startOver() {
    final c = this.c;
    if (c == null || rec != null) return;
    c
      ..res = {}
      ..was = {}
      ..seen = {}
      ..shown = c.over = false
      ..hint = null;
    for (final w in c.words) {
      w
        ..bad = w.said = false
        ..hints = null;
    }
    note = '';
    _tell();
  }

  void showText() {
    final c = this.c;
    if (c == null) return;
    c.shown = !c.shown;
    if (c.shown && rec != null) c.seen.addAll(c.words.where((w) => !w.said).map((w) => w.v));
    if (!c.shown) c.seen.clear();
    note = '';
    _tell();
  }

  /// The question after the text was shown: how well did you know it?
  bool get asks => c != null && c!.shown && rec == null && note.isEmpty && c!.res.isEmpty;
  void answer(int g) {
    final c = this.c!;
    for (final v in c.vs) {
      _give(c, v, g);
    }
    c.shown = false;
    _kept();
  }

  /// A tap on a word, or on the number of a verse.
  void tap(int v, [Word? w]) {
    final c = this.c!;
    if (rec == null) {
      c.hint = w?.hints != null && !w!.bad && c.res[v] != null ? w.hints : null;
      notifyListeners();
      if (c.hint != null) return;
    }
    if (c.res[v] != null) {
      if (w != null) return;
      final g = c.res[v]! > 0 ? 0 : 2;
      if (g > 0) {
        for (final w in c.words.where((w) => w.v == v)) {
          w.bad = false;
        }
      }
      _give(c, v, g);
      return _kept();
    }
    c.seen.contains(v) && rec == null ? c.seen.remove(v) : c.seen.add(v);
    _tell();
  }

  String advice(String kind) {
    final x = pairs[kind.replaceFirst('consonant_', '')];
    return x != null ? i.pair(x) : i.tajweed(kind) ?? i.tajweed('consonant_other')!;
  }

  bool get someDone => c != null && c!.next != c!.vs.first;

  /// The message under the page: a line, and a smaller one.
  (String, String) get status {
    final c = this.c;
    if (c == null) return ('', '');
    if (note.isNotEmpty) return (note, '');
    if (rec != null) return ('${i.me('hear')}${rec!.from}.', i.me('peek'));
    if (c.hint != null) return (c.hint!.map(advice).join(' '), '');
    if (!someDone) return (i.me('ready'), ear.ready ? i.me('peek') : i.big(percent));
    final n = c.next, g = c.vs.where((v) => c.res[v] != null), sum = i.tested(g.where((v) => c.res[v]! > 0).length, g.length);
    final blue = c.words.where((w) => w.hints != null && !w.bad).length;
    return (n != null ? '$sum ${i.from(n)}' : c.over && c.vs.every((v) => (c.res[v] ?? 0) > 0) ? i['passed'] : sum, blue > 0 ? i.hints(blue) : i.me('fix'));
  }

  /// The microphone button.
  Future<void> voice() async {
    if (rec != null) return end();
    if (micBusy || c == null || c!.words.isEmpty) return;
    final my = ++_turn;
    if (c!.next == null) startOver();
    c!
      ..shown = false
      ..seen.clear();
    note = '';
    micBusy = true;
    _tell();
    try {
      if (!ear.ready) {
        note = i.me('warm');
        _tell();
      }
      await loadEar();
      if (my != _turn || !memorize) return;
      final c = this.c!, from = c.next!, r = Listening(c, from, c.words.indexWhere((w) => w.v == from) - 1);
      final take = await ear.listen(c.s, from, c.vs.last, tajweed: tajweed, heard: (h) => _hears(r, h), slip: (s) => _slips(r, s), lost: () {
        if (rec == r) end();
      });
      if (my != _turn || !memorize) {
        unawaited(take.stop());
        return;
      }
      r.take = take;
      rec = r;
      note = '';
      _idle(r);
      if (r.far == c.words.length - 1) _finish(r);
    } on EarDenied {
      if (my == _turn) note = i.me('deny');
    } catch (e) {
      debugPrint('voice: $e');
      if (my == _turn) note = i.me('fail');
    } finally {
      micBusy = false;
      _tell();
    }
  }

  // Nothing more was heard: close the microphone.
  void _idle(Listening r) {
    r.idle?.cancel();
    r.idle = Timer(const Duration(seconds: 45), () => rec == r ? end() : null);
  }

  void _finish(Listening r) => r.last ??= Timer(const Duration(milliseconds: 1500), () => rec == r ? end() : null);
  int _spot(Recital c, Spot p) => p.v > c.vs.last ? c.words.length - 1 : c.words.indexWhere((w) => w.v == p.v && w.k == p.k);

  /// The last word heard, for the page to follow.
  final heardWord = ValueNotifier<Word?>(null);
  void _hears(Listening r, Heard h) {
    final c = r.c;
    if (h.s != c.s) return;
    final k = _spot(c, h.to), st = _spot(c, h.from);
    if (k < 0) return;
    if (st > r.far + 1) r.jumps.add((r.far + 1, st - 1));
    if (k > r.far) {
      for (var j = r.far + 1; j <= k; j++) {
        c.words[j].said = true;
      }
      r.far = k;
      if (rec == r) _idle(r);
      if (this.c == c) heardWord.value = c.words[k];
      notifyListeners();
    }
    if (rec == r && r.far == c.words.length - 1) _finish(r);
  }

  void _slips(Listening r, Slip s) {
    final c = r.c;
    if (!mistakes.contains(s.kind) || s.at.v > c.vs.last || s.sure == null) return;
    final k = _spot(c, s.at);
    if (k < 0) return;
    c.words[k].bad = s.sure!;
    notifyListeners();
  }

  /// Closes the microphone and grades every verse that was recited to its end. A verse left half-way stays open: the next try goes on from it.
  Future<void> end() async {
    final r = rec!, c = r.c;
    bool here() => this.c == c && memorize;
    rec = null;
    r.idle?.cancel();
    r.last?.cancel();
    if (here()) note = i.me('check');
    micBusy = true;
    notifyListeners();
    var slips = <Slip>[];
    try {
      await r.take!.stop();
      slips = await r.take!.slips();
    } catch (e) {
      debugPrint('voice end: $e');
    }
    micBusy = false;
    for (final w in c.words.where((w) => w.v >= r.from)) {
      w
        ..bad = false
        ..hints = null;
    }
    for (final s in slips) {
      if (s.at.v > c.vs.last) continue;
      final k = _spot(c, s.at);
      if (k < r.first) continue;
      if (!mistakes.contains(s.kind)) {
        final h = c.words[k].hints ??= [];
        if (!h.contains(s.kind)) h.add(s.kind);
        continue;
      }
      var to = k;
      if (s.kind == 'skipped_passage') {
        final j = r.jumps.where((j) => k >= j.$1 && k <= j.$2).firstOrNull;
        to = j?.$2 ?? c.words.lastIndexWhere((w) => w.v == c.words[k].v);
      }
      for (var j = k; j <= to; j++) {
        c.words[j].bad = true;
      }
    }
    var any = false;
    for (final v in c.vs.where((v) => v >= r.from)) {
      final l = c.words.where((w) => w.v == v).toList();
      if (c.words.indexOf(l.last) > r.far) {
        for (final w in l) {
          w
            ..said = w.bad = false
            ..hints = null;
        }
        continue;
      }
      any = true;
      final bad = l.where((w) => w.bad).length;
      _give(c, v, c.seen.contains(v) ? 0 : bad == 0 ? 2 : l.length > 4 && bad / l.length <= .2 ? 1 : 0);
    }
    _keepMemory();
    if (here()) {
      note = any ? '' : r.far < r.first ? i.me('lost') : '';
      _kept();
    } else {
      _tell();
    }
  }
}
