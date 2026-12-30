// The sheets that come up from below: surahs, repeat, by heart, settings, language.
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../icons.dart';
import '../quran.dart';
import '../reader.dart';
import 'look.dart';
import 'strip.dart' show sizeLimits;

Future<void> _open(BuildContext context, Widget Function() child, {bool dim = true, double max = 560}) {
  final r = Scope.read(context);
  return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.land,
      barrierColor: dim ? const Color(0xa80b0508) : Colors.transparent,
      constraints: BoxConstraints(maxWidth: max, maxHeight: MediaQuery.sizeOf(context).height * .88),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      clipBehavior: Clip.antiAlias,
      builder: (_) => Scope(reader: r, child: child()));
}

void openSurahs(BuildContext c) => _open(c, () => const _Surahs());
void openRepeat(BuildContext c) => _open(c, () => const _Repeat());
void openHeart(BuildContext c) => _open(c, () => const _Heart());
void openSettings(BuildContext c) => _open(c, () => const _Settings(), dim: false);
void openLanguages(BuildContext c) => _open(c, () => const _Languages(), max: 420);

class _Head extends StatelessWidget {
  const _Head(this.title, this.close);
  final String title, close;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: context.type_(24, w: 600, height: 1.1)))),
        const SizedBox(width: 12),
        Pill(close, onTap: () => Navigator.pop(context)),
      ]));
}

class _Sheet extends StatelessWidget {
  const _Sheet(this.title, this.close, this.children);
  final String title, close;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        _Head(title, close),
        Flexible(child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(context).bottom), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))),
      ]);
}

class _H extends StatelessWidget {
  const _H(this.text, {this.top = 18});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(top: top, bottom: 6), child: Semantics(header: true, child: Text(text, style: context.type_(18, w: 600))));
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.top = 0});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(top: top, bottom: 10), child: Text(text, style: context.type_(14, color: C.soft, height: 1.45)));
}

/// Text with <a href="…">links</a> in it.
class _Linked extends StatefulWidget {
  const _Linked(this.html);
  final String html;
  @override
  State<_Linked> createState() => _LinkedState();
}

class _LinkedState extends State<_Linked> {
  final _taps = <TapGestureRecognizer>[];
  void _drop() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _drop();
    final out = <InlineSpan>[], s = widget.html;
    var at = 0;
    for (final m in RegExp('<a href="([^"]+)">([^<]+)</a>').allMatches(s)) {
      out.add(TextSpan(text: s.substring(at, m.start)));
      final tap = TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(m[1]!), mode: LaunchMode.externalApplication).catchError((_) => false);
      _taps.add(tap);
      out.add(TextSpan(text: m[2], recognizer: tap, style: const TextStyle(decoration: TextDecoration.underline)));
      at = m.end;
    }
    out.add(TextSpan(text: s.substring(at)));
    return Text.rich(TextSpan(children: out), style: context.type_(14, color: C.soft, height: 1.45));
  }
}

/// A row of equal buttons, one of them chosen.
class _Choice extends StatelessWidget {
  const _Choice(this.items, this.chosen, this.onPick, {this.labels, this.size = 16});
  final List<String> items;
  final int chosen;
  final void Function(int) onPick;
  final List<String>? labels;
  final double size;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (k, t) in items.indexed) ...[if (k > 0) const SizedBox(width: 6), Expanded(child: Pill(t, onTap: () => onPick(k), on: k == chosen, toggles: true, label: labels?[k], pad: 2, size: size))],
      ]);
}

/// A choice with an explanation under it and a tick when chosen.
class _Line extends StatelessWidget {
  const _Line(this.title, this.note, this.on, this.onTap, {this.lang});
  final String title, note;
  final bool on;
  final VoidCallback onTap;
  final String? lang;
  @override
  Widget build(BuildContext context) => Tap(
      onTap: onTap,
      on: on,
      label: '$title. $note',
      shrink: .985,
      child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
          child: Row(children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: type(lang ?? Scope.of(context).lang, 18, w: 600, color: on ? C.hot : C.ink)),
              Text(note, style: type(lang ?? Scope.of(context).lang, 14, color: C.soft, height: 1.45)),
            ])),
            const SizedBox(width: 12),
            Opacity(opacity: on ? 1 : 0, child: const Glyph(Ic.tick, color: C.hot)),
          ])));
}

class _Languages extends StatelessWidget {
  const _Languages();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context);
    return _Sheet(r.i['lang'], r.i['close'], [
      for (final l in r.quran.langs)
        () {
          final w = r.quran.words(l);
          return _Line(w['own'], w['who'], l == r.lang, () {
            r.setLang(l);
            Navigator.pop(context);
          }, lang: 'ru');
        }(),
    ]);
  }
}

class _Settings extends StatelessWidget {
  const _Settings();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i;
    Widget slider(String k, String name) {
      final l = sizeLimits(r, k, MediaQuery.sizeOf(context).width);
      return SizedBox(
          height: 48,
          child: Row(children: [
            SizedBox(width: 80, child: Text(name, style: context.type_(16))),
            Expanded(
                child: SliderTheme(
                    data: const SliderThemeData(trackHeight: 6, activeTrackColor: C.hot, inactiveTrackColor: Color(0x38ffffff), thumbColor: C.ink, overlayColor: Color(0x20ffffff), thumbShape: RoundSliderThumbShape(enabledThumbRadius: 14, elevation: 0, pressedElevation: 0)),
                    child: Slider(min: l.min, max: l.max, value: l.v, label: name, onChanged: (v) => r.setSize(k, v.roundToDouble())))),
            SizedBox(width: 28, child: Text('${l.v.round()}', textAlign: TextAlign.end, style: context.type_(16, digits: true))),
          ]));
    }

    return _Sheet(i['settings'], i['done'], [
      Row(children: [Expanded(child: _H(i['size'], top: 0)), Pill(i['reset'], onTap: () => r.setSize('', null), size: 14, min: 40)]),
      slider('a', i['arabic']),
      slider('e', i['mine']),
      _Note(i['shrink'], top: 2),
      _H(i['kind'], top: 8),
      for (final (k, x) in i.kinds.indexed) _Line(x[0], x[1], r.tajweed == (k == 1), () => r.setTajweed(k == 1)),
    ]);
  }
}

const _counts = [1, 2, 3, 5, 10, 0];

class _Repeat extends StatelessWidget {
  const _Repeat();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, q = r.q, t = q.t, g = r.range, at = q.v > 0 ? r.pos : r.pos + 1;
    final a = g?.a ?? at, b = g?.b ?? at, first = t.q1 - (t.b - t.a), times = g?.n ?? 3;
    Widget select(String name, int value, void Function(int) f) => Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: context.type_(14, color: C.soft)),
          const SizedBox(height: 4),
          Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: C.faint, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
              child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                      isExpanded: true,
                      value: value,
                      menuMaxHeight: 340,
                      dropdownColor: const Color(0xff45192c),
                      icon: const Glyph(Ic.down, size: 16),
                      style: context.type_(16, digits: true),
                      items: [for (var k = first; k <= t.q1; k++) DropdownMenuItem(value: k, child: Text('${r.list[k].v}'))],
                      onChanged: (k) => f(k!)))),
        ]));
    List<String> names(String one) => [for (final n in _counts) n == 1 ? one : n > 0 ? '$n×' : '∞'];
    List<String> spoken(String one) => [for (final n in _counts) n == 1 ? one : n > 0 ? '$n×' : i['ever']];
    return _Sheet(i['repeat'], i['done'], [
      _H(i['each'], top: 8),
      _Choice(names(i['once']), _counts.indexOf(r.each), (k) => r.setEach(_counts[k]), labels: spoken(i['once']), size: 15),
      _H(i.range(t.named(r.lang))),
      Row(children: [select(i['from'], a, (k) => r.setRange(k, k > b ? k : b, times)), const SizedBox(width: 10), select(i['to'], b, (k) => r.setRange(k < a ? k : a, k, times))]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Pill(i['sec1'], onTap: () => r.setRange(q.x.q1 - (q.x.b - q.x.a), q.x.q1, times))),
        const SizedBox(width: 10),
        Expanded(child: Pill(i['sur1'], onTap: () => r.setRange(first, t.q1, times))),
      ]),
      const SizedBox(height: 10),
      _Choice(names(i['off']), _counts.indexOf(g?.n ?? 1), (k) => r.setRange(a, b, _counts[k]), labels: spoken(i['off']), size: 15),
      _Note(g != null ? i.will(r.list[g.a].v, r.list[g.b].v, g.n) : i['pick'], top: 18),
    ]);
  }
}

/// Names are compared without the letters that a Latin or Russian keyboard lacks.
String _plain(String s) {
  const from = 'әғқңөұүһіёй', to = 'агкноуухиеи';
  return s.toLowerCase().split('').map((c) => from.contains(c) ? to[from.indexOf(c)] : c).join().replaceAll(RegExp('[^a-zа-я]'), '');
}

class _Surahs extends StatefulWidget {
  const _Surahs();
  @override
  State<_Surahs> createState() => _SurahsState();
}

class _SurahsState extends State<_Surahs> {
  final _find = TextEditingController();
  late final _here = Scope.read(context).quran.surahs.indexOf(Scope.read(context).q.t);
  late final _open = {_here};
  late final _scroll = ScrollController(initialScrollOffset: _here < 3 ? 0 : _here * 69.0 + 20);
  @override
  void dispose() {
    _find.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _go(Reader r, int k) {
    Navigator.pop(context);
    r.setFeed(false);
    r.go(k);
    if (!r.on && !r.memorize) r.toggle();
  }

  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, s = _find.text.trim().toLowerCase(), m = RegExp(r'^(\d+)(?::(\d+))?$').firstMatch(s), v = int.tryParse(m?[2] ?? '') ?? 0, p = _plain(s), all = r.quran.surahs;
    final rows = <Widget Function()>[];
    var city = '';
    for (final (k, t) in all.indexed) {
      if (s.isNotEmpty) {
        final hit = m != null ? '${t.s}' == m[1] && (v == 0 || v >= t.a && v <= t.b) : p.isNotEmpty && [t.name, t.en, ...t.ru, ...t.kk].any((x) => x != null && _plain(x).contains(p)) || t.ar.contains(s);
        if (!hit) continue;
      }
      if (t.city != city) {
        final c = city = t.city;
        rows.add(() => _H(i.city(c)));
      }
      rows.add(() => _row(context, r, k, t, v));
    }
    return Column(children: [
      _Head(i['surahs'], i['close']),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: TextField(
              controller: _find,
              onChanged: (_) => setState(() => _scroll.hasClients ? _scroll.jumpTo(0) : null),
              autocorrect: false,
              style: context.type_(16),
              cursorColor: C.hot,
              decoration: InputDecoration(
                  hintText: i['hint'],
                  hintStyle: context.type_(16, color: C.soft),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.hot, width: 2))))),
      Expanded(
          child: ListView.builder(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom),
              itemCount: rows.length + 1,
              itemBuilder: (_, k) => k < rows.length ? rows[k]() : Padding(padding: const EdgeInsets.only(top: 22), child: rows.isEmpty ? Text(i['none'], style: context.type_(16)) : _Linked(i['src'])))),
    ]);
  }

  Widget _row(BuildContext context, Reader r, int k, Surah t, int v) {
    final i = r.i, now = t == r.q.t, open = v > 0 || _open.contains(k), means = t.means(r.lang), hot = now ? C.hot : null;
    return Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
                child: Tap(
                    onTap: () => _go(r, t.q0),
                    shrink: .985,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 68),
                        child: Row(children: [
                          SizedBox(width: 36, child: Text('${k + 1}', style: context.type_(16, color: hot ?? C.soft, digits: true))),
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t.named(r.lang), style: context.type_(16, w: 600, color: hot)),
                            Text('${means != null ? '$means · ' : ''}${t.part > 0 ? i.span(t.a, t.b) : i.count(t.b)}', style: context.type_(14, color: C.soft)),
                          ])),
                          const SizedBox(width: 10),
                          Text(t.ar, textDirection: TextDirection.rtl, locale: const Locale('ar'), style: hafs(24, height: 1.5)),
                        ])))),
            Tap(
                onTap: () => setState(() => open ? _open.remove(k) : _open.add(k)),
                label: i.more(t.named(r.lang)),
                on: open,
                child: SizedBox(width: 44, height: 44, child: Center(child: AnimatedRotation(turns: open ? .5 : 0, duration: const Duration(milliseconds: 200), child: const Glyph(Ic.down, size: 18))))),
          ]),
          if (open) ..._inner(context, r, t, v),
        ]));
  }

  List<Widget> _inner(BuildContext context, Reader r, Surah t, int v) {
    final i = r.i, all = r.quran.slides, at = r.feed ? r.quran.at[r.q.key] : r.pos, n = t.notes;
    return [
      if (n != null)
        Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
            child: _Linked('${n[r.lang == 'en' ? 'text' : r.lang]} ${[for (final l in n['links']) '<a href="${l[1]}">${l[0]}</a>'].join(', ')}')),
      for (final (j, k) in t.rs.indexed)
        if (r.quran.sections[k] case final x when v == 0 || v >= x.a && v <= x.b) ...[
          Tap(
              onTap: () => _go(r, x.q0),
              shrink: .985,
              child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: C.faint, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [Expanded(child: Text(t.rs.length > 1 ? i.sec(j + 1) : i['first'], style: context.type_(16))), Text(i.span(x.a, x.b), style: context.type_(14, color: C.soft))]))),
          Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              child: LayoutBuilder(builder: (context, box) {
                final cols = (box.maxWidth + 6) ~/ 52, w = (box.maxWidth - 6 * (cols - 1)) / cols;
                return Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var q = x.q1 - (x.b - x.a); q <= x.q1; q++)
                    SizedBox(width: w, child: Pill('${all[q].v}', onTap: () => _go(r, q), on: q == at || all[q].v == v, label: i.span(all[q].v, all[q].v), pad: 0)),
                ]);
              })),
        ],
    ];
  }
}

/// By heart: what is known, what interests them, where to start, and the surahs they know already.
class _Heart extends StatelessWidget {
  const _Heart();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, m = r.m, now = DateTime.now().millisecondsSinceEpoch, P = r.quran.passages;
    final due = r.dueCount, active = m.mem.keys.where((k) => m.active(k, now)).length, done = {for (final p in P) if (m.done(p, now)) p.i};
    Widget count(int n, String t) => Expanded(
        child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: C.faint, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$n', style: context.type_(26, w: 600, height: 1.15, digits: true)), Text(t, style: context.type_(14, color: C.soft, height: 1.25))])));
    Widget topic(int k, String t) {
      final l = P.where((p) => p.score[k] >= .5).toList(), c = l.where((p) => done.contains(p.i)).length, on = m.pick.contains(k);
      return Tap(
          onTap: () => r.pickTopic(k),
          on: on,
          label: '$t, ${i.nOf(c, l.length)}',
          child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: on ? const Color(0x26ff9a86) : null, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.hot : C.line)),
              child: Stack(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: context.type_(15, w: on ? 600 : 400, height: 1.2)), const SizedBox(height: 2), Text(i.nOf(c, l.length), style: context.type_(13, color: C.soft, height: 1.2, digits: true))])),
                if (c > 0) Positioned(left: 0, right: 0, bottom: 0, height: 4, child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: c / l.length, child: const ColoredBox(color: C.good))),
              ])));
    }

    final last = <int, int>{}, first = <int, Surah>{};
    for (final t in r.quran.surahs) {
      first.putIfAbsent(t.s, () => t);
      if (t.b > (last[t.s] ?? 0)) last[t.s] = t.b;
    }
    Widget surah(Surah t) {
      final n = last[t.s]!, ks = [for (var v = 1; v <= n; v++) '${t.s}:$v'], a = ks.where((k) => m.active(k, now)).length, all = a == n;
      final weak = ks.any((k) => m.due(k, now) || m.mem[k] != null && m.mem[k]![2] == 0);
      return Container(
          constraints: const BoxConstraints(minHeight: 60),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
          child: Stack(children: [
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.named(r.lang), style: context.type_(16, w: 600)), Text(i.nOf(a, n), style: context.type_(14, color: C.soft, digits: true))])),
                  const SizedBox(width: 10),
                  Pill(all ? i['known'] : i['iKnow'], onTap: () => r.setKnown(t.s, n, !all), size: 14, pad: 12, fill: all ? C.answer[2] : null, label: '${t.named(r.lang)}: ${all ? i['known'] : i['iKnow']}'),
                ])),
            if (a > 0) Positioned(left: 0, right: 0, bottom: 0, height: 3, child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: a / n, child: ColoredBox(color: weak ? C.mark[1] : C.good))),
          ]));
    }

    final list = first.values.toList(), topics = i.list('topics');
    return Column(children: [
      _Head(i['heart'], i['done']),
      Expanded(
          child: CustomScrollView(slivers: [
        SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [count(active, i['stKnow']), const SizedBox(width: 8), count(due, i['stDue']), const SizedBox(width: 8), count(m.learn.length, i['stLearn'])]),
              if (due > 0)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Pill(i.me('now'), bold: true, fill: C.ink, ink: C.bar, onTap: () {
                      Navigator.pop(context);
                      r.checkDue();
                    })),
              _Note(i['how'], top: 10),
              _H(i['likes']),
              _Note(i['likes2']),
              LayoutBuilder(builder: (context, box) {
                final cols = ((box.maxWidth + 8) ~/ 158).clamp(1, 4), w = (box.maxWidth - 8 * (cols - 1)) / cols;
                return Wrap(spacing: 8, runSpacing: 8, children: [for (final (k, t) in topics.indexed) SizedBox(width: w, child: topic(k, t))]);
              }),
              _H(i['lvl']),
              _Note(i['lvl2']),
              _Choice(i.list('lvls'), m.level.floor() - 1, (k) => r.startAt(k + 1), size: 14),
              _H(i['mine2']),
              _Note(i['mine3']),
            ]))),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverList.builder(itemCount: list.length, itemBuilder: (_, k) => surah(list[k]))),
        SliverPadding(padding: EdgeInsets.fromLTRB(16, 22, 16, 24 + MediaQuery.paddingOf(context).bottom), sliver: SliverToBoxAdapter(child: _Linked(i['memSrc']))),
      ])),
    ]);
  }
}
