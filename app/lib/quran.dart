// The verses, their order and their times in the recitation.
import 'dart:convert';

import 'package:flutter/services.dart';

import 'feed.dart';
import 'words.dart';

/// A stretch of slides shown as one line above the buttons: a section, or a passage in TikTok mode.
class Box {
  int q0 = 0, q1 = 0;
}

class Pick extends Box {
  Pick(this.kind, this.i, this.why, this.k);
  final String kind, why;

  /// The passage, and the topic it is shown under.
  final int i, k;
  bool told = false;
}

class Surah {
  Surah(Map<String, dynamic> j)
      : s = j['s'], name = j['name'], en = j['en'], ar = j['ar'], city = j['city'], part = j['part'] ?? 0, notes = j['notes'], ids = j['ids'],
        ru = (j['ru'] as List).cast(), kk = (j['kk'] as List).cast(), rukus = (j['rukus'] as List).cast();
  final int s, part;
  final String name, en, ar, city;
  final Map<String, dynamic>? notes;
  final List? ids;
  final List<String?> ru, kk;
  final List<List> rukus;
  final List<int> rs = [];
  int q0 = 0, q1 = 0;
  int get a => rukus.first[0];
  int get b => rukus.last[1];
  String named(String l) => l == 'en' ? name : (l == 'ru' ? ru : kk)[0]!;
  String? means(String l) => l == 'en' ? en : (l == 'ru' ? ru : kk)[1];
}

class Section extends Box {
  Section(this.t, this.a, this.b, this.id, this.len);
  final Surah t;
  final int a, b;
  final String id;
  final double len;
}

/// One verse (v = 0 is the opening bismillah). n: its number in the whole Quran, which names its recording. t0, t1: its place in the section, in seconds.
class Slide {
  Slide(this.x, this.r, this.v, this.n, this.t0, this.t1, [this.pick]);
  final Section x;
  final int r, v, n;
  final double t0, t1;
  final Pick? pick;
  Surah get t => x.t;
  Box get box => pick ?? x;
  String get key => '${t.s}:$v';
  double get len => t1 - t0;
}

String arabicNumber(int v) => '$v'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class Quran {
  final List<Surah> surahs = [];
  final List<Section> sections = [];
  final List<Slide> slides = [];
  final List<Passage> passages = [];

  /// 'surah:verse' to its slide, and to its passage.
  final Map<String, int> at = {}, passageOf = {};
  late final Map<String, dynamic> _text, _words;
  final Map<String, Map<String, dynamic>> _tr = {};
  late final String bismillah, bismillahEn;

  static Future<dynamic> _json(String n) async => jsonDecode(await rootBundle.loadString('assets/$n.json'));

  static Future<Quran> load(String lang) async {
    final q = Quran();
    final [surahs, audio, feed, text, words] = await Future.wait(['surahs', 'audio', 'feed', 'text', 'strings'].map(_json));
    q._text = text;
    q._words = words;
    await q.need(lang);
    q.bismillah = text['1'][0][1];
    q.bismillahEn = text['1'][0][2];
    q._order(surahs, audio);
    for (final (i, r) in (feed['rows'] as List).indexed) {
      final [int surah, int a, int b, int level, cont, String s, List pre] = r as List;
      final vs = <String>[], sec = <double>[];
      for (var v = a; v <= b; v++) {
        final k = '$surah:$v';
        vs.add(k);
        sec.add(q.slides[q.at[k]!].len);
        q.passageOf[k] = i;
      }
      q.passages.add(Passage(i, surah, level, cont == 1 || cont == true, [for (final c in s.split('')) int.parse(c) / 9], [for (final n in pre) i - (n as int)], vs, sec));
    }
    return q;
  }

  void _order(List list, Map audio) {
    for (final j in list) {
      surahs.add(Surah(j));
    }
    final count = List.filled(115, 0), before = List.filled(116, 0);
    for (final t in surahs) {
      if (t.b > count[t.s]) count[t.s] = t.b;
    }
    for (var s = 1; s < 115; s++) {
      before[s + 1] = before[s] + count[s];
    }
    for (final t in surahs) {
      t.q0 = slides.length;
      for (final (i, r) in t.rukus.indexed) {
        final int a = r[0], b = r[1];
        final id = (t.ids?[i] ?? '${t.s}-${i + 1}') as String, len = (audio[id][0] as num).toDouble();
        final st = [for (final x in audio[id][1]) (x as num).toDouble()], n = sections.length;
        final x = Section(t, a, b, id, len)..q0 = slides.length;
        t.rs.add(n);
        sections.add(x);
        if (st[0] > 1) slides.add(Slide(x, n, 0, 1, 0, st[0]));
        for (final (k, s) in st.indexed) {
          at['${t.s}:${a + k}'] = slides.length;
          slides.add(Slide(x, n, a + k, before[t.s] + a + k, s, k + 1 < st.length ? st[k + 1] : len));
        }
        x.q1 = slides.length - 1;
      }
      t.q1 = slides.length - 1;
    }
  }

  /// The Kazakh and Russian texts are read only when they are wanted.
  Future<void> need(String lang) async {
    if (lang != 'en') _tr[lang] ??= await _json(lang);
  }

  Words words(String lang) => Words(lang, _words[lang]);
  Iterable<String> get langs => _words.keys;

  List _row(Slide q) => _text['${q.t.s}'][q.v - 1];
  String verse(int s, int v) => _text['$s'][v - 1][1];

  /// Where a long verse is cut into further slides: [start in the Arabic, start in the English, seconds from the start of the verse].
  List parts(Slide q) {
    if (q.v == 0) return const [];
    final r = _row(q);
    return r.length > 3 ? r[3] ?? const [] : const [];
  }

  double partTime(Slide q, int k) => k == 0 ? 0 : (parts(q)[k - 1][2] as num).toDouble();

  String arabic(Slide q, int k) {
    if (q.v == 0) return bismillah;
    final P = parts(q);
    final String s = _row(q)[1];
    return s.substring(k > 0 ? P[k - 1][0] : 0, k < P.length ? P[k][0] : null) + (k == P.length ? '\u00a0\u06dd${arabicNumber(q.v)}' : '');
  }

  String meaning(Slide q, int k, String lang) {
    String s;
    List cuts;
    if (lang == 'en') {
      if (q.v == 0) return bismillahEn;
      s = _row(q)[2];
      cuts = [for (final p in parts(q)) p[1]];
    } else {
      final m = _tr[lang]!;
      if (q.v == 0) return m['0'];
      final x = m['${q.t.s}'][q.v - 1] as List;
      s = x[0];
      cuts = x.length > 1 ? x[1] ?? const [] : const [];
    }
    // As on the website: a missing cut means the rest of the verse, a cut past the end means nothing.
    final a = k > 0 && k <= cuts.length ? cuts[k - 1] as int : 0, b = k < cuts.length ? cuts[k] as int : s.length;
    return s.substring(a, b < a ? a : b);
  }
}
