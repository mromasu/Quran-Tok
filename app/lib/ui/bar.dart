// The bar at the bottom: the lines, the surah, Memorize and the round buttons.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import '../reader.dart';
import 'look.dart';
import 'sheets.dart';

/// How the screen is divided: a phone held upright, a wide window, or a phone on its side.
typedef Shape = ({bool wide, bool short, bool small});

class Bar extends StatelessWidget {
  const Bar(this.shape, {super.key, required this.progress});
  final Shape shape;
  final ValueNotifier<double> progress;
  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.paddingOf(context), safe = edge.bottom, wide = shape.wide || shape.short;
    final track = Track(progress: progress, height: shape.short ? 30.0 : shape.small ? 34.0 : 42.0, top: shape.short ? 5.0 : shape.small ? 6.0 : 9.0);
    final below = shape.short ? 4.0 + safe * .5 : (shape.small ? 4.0 : 8.0) + max(0.0, safe - 8);
    return Container(
        color: C.bar,
        padding: EdgeInsets.fromLTRB(14 + edge.left, 0, 14 + edge.right, below),
        child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: wide
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        track,
                        SizedBox(
                            height: shape.short ? 52 : 72,
                            child: Row(children: [
                              const Expanded(child: _Now()),
                              SizedBox(width: shape.short ? 270 : 340, child: _Buttons(shape.short ? 48 : 58)),
                              const Expanded(child: Align(alignment: Alignment.centerRight, child: _Memorize())),
                            ])),
                      ])
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        track,
                        SizedBox(height: shape.small ? 48 : 52, child: const Row(children: [Expanded(child: _Now()), SizedBox(width: 10), _Memorize()])),
                        SizedBox(height: shape.small ? 56 : 60, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: const _Buttons(58)))),
                      ]))));
  }
}

class _Now extends StatelessWidget {
  const _Now();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, q = r.q, t = q.t, x = r.box;
    String where;
    if (r.memorize) {
      final a = r.list[x.q0].v, s = i.span(a == 0 ? r.list[x.q0 + 1].v : a, r.list[x.q1].v);
      where = s[0].toUpperCase() + s.substring(1);
    } else {
      where = t.part > 0 ? i.atPart(q.v, t.part, t.a, t.b) : i.at(q.v, t.b);
    }
    if (!r.feed && t.rs.length > 1 && t.part == 0) where += ' · ${i.atSec(q.r - t.rs[0] + 1, t.rs.length)}';
    return Tap(
        onTap: () => openSurahs(context),
        label: '${i['choose']}. ${t.named(r.lang)}, $where',
        shrink: .98,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.named(r.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type_(18, w: 600, height: 1.25)),
          Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type_(14, color: C.soft, height: 1.25, digits: true)),
        ]));
  }
}

class _Memorize extends StatelessWidget {
  const _Memorize();
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), on = r.memorize, due = r.dueCount;
    return Tap(
        onTap: () => r.setMemorize(!on),
        on: on,
        label: r.i['memo'],
        child: Container(
            constraints: const BoxConstraints(minWidth: 96, minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: on ? C.hot : null, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.hot : C.line)),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(r.i['memo'], style: context.type_(14, w: on ? 600 : 400, color: on ? C.land : C.ink)),
              if (due > 0) ...[const SizedBox(width: 7), Badge1('$due', dark: on)],
            ])));
  }
}

class Badge1 extends StatelessWidget {
  const Badge1(this.text, {super.key, this.dark = false});
  final String text;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(color: dark ? C.land : C.hot, borderRadius: BorderRadius.circular(9)),
      child: Center(widthFactor: 1, child: Text(text, style: context.type_(12, w: 600, height: 1, color: dark ? C.ink : C.land, digits: true))));
}

class _Buttons extends StatelessWidget {
  const _Buttons(this.big);
  final double big;
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, feed = r.feed, mz = r.memorize, p = r.passage();
    Widget icon(String d, String label, VoidCallback f, {bool on = false, bool? toggles, Widget? mark}) => Tap(
        onTap: f,
        label: label,
        on: toggles,
        shrink: .9,
        child: SizedBox(width: 52, height: 48, child: Stack(clipBehavior: Clip.none, children: [Center(child: Glyph(d, size: 26, color: on ? C.hot : C.ink)), ?mark])));
    Widget round(String d, String label, VoidCallback f, {bool wait = false, Color fill = C.ink, Color ink = C.bar}) => Tap(
        onTap: f,
        label: label,
        shrink: .94,
        child: Container(
            width: big,
            height: big,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: Stack(alignment: Alignment.center, children: [Opacity(opacity: wait ? .25 : 1, child: Glyph(d, size: 28, color: ink)), if (wait) Ring(color: ink)])));
    // Repeat: how it stands, in short on the button and in words for a screen reader.
    final g = r.range, one = r.each != 1, busy = <String>[];
    if (one) busy.add('${i['one']}: ${i.of(min(r.said + 1, max(r.each, 1)), r.each)}');
    if (g != null) busy.add('${r.list[g.a].v}–${r.list[g.b].v}: ${i.of(min(r.round + 1, max(g.n, 1)), g.n)}');
    final mark = g != null ? (g.n > 0 ? '${min(r.round + 1, g.n)}/${g.n}' : '∞') : one ? (r.each > 0 ? '${min(r.said + 1, r.each)}/${r.each}' : '∞') : '';
    final loved = p != null && r.m.love.contains(p.i), learning = p != null && r.m.learn.contains(p.i);
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      if (mz)
        icon(Ic.eye, r.c?.shown ?? false ? i.me('hide') : i.me('show'), r.showText, on: r.c?.shown ?? false)
      else if (feed)
        p == null || r.m.done(p, DateTime.now().millisecondsSinceEpoch) ? const SizedBox(width: 52) : icon(Ic.bookmark, learning ? i['learning'] : i['learnIt'], r.learn, on: learning, toggles: learning)
      else
        icon(Ic.repeat, busy.isEmpty ? i['repeat'] : '${i['repeat']}. ${busy.join(', ')}', () => openRepeat(context), on: busy.isNotEmpty, mark: mark.isEmpty ? null : Positioned(left: 32, top: 2, child: Badge1(mark))),
      icon(Ic.previous, i['ps'], () => r.surah(-1)),
      if (mz)
        round(r.rec != null ? Ic.halt : Ic.mic, r.rec != null ? i.me('stop') : i.me('rec'), r.voice, wait: r.micBusy, fill: r.rec != null ? const Color(0xffc23a45) : C.ink, ink: r.rec != null ? Colors.white : C.bar)
      else
        round(r.on ? Ic.pause : Ic.play, r.on ? i['pause'] : i['play'], r.toggle, wait: r.waiting),
      icon(Ic.next, i['ns'], () => r.surah(1)),
      feed ? icon(Ic.heart, i['more1'], r.love, on: loved, toggles: loved) : icon(Ic.surahs, i['all'], () => openSurahs(context)),
    ]);
  }
}

/// Two lines: below, the current section with one piece per verse; above, the whole surah with one piece per section. A finger on them looks through the verses.
class Track extends StatefulWidget {
  const Track({super.key, required this.progress, required this.height, required this.top});
  final ValueNotifier<double> progress;
  final double height, top;
  @override
  State<Track> createState() => _TrackState();
}

List<(double, double)> _pieces(List<double> parts, double width) {
  final sum = parts.fold(0.0, (a, b) => a + b), gap = min(2.0, width / parts.length * .3), room = width - gap * (parts.length - 1);
  var x = 0.0;
  return [
    for (final p in parts) () {
        final w = room * p / sum, a = x;
        x += w + gap;
        return (a, w);
      }()
  ];
}

class _TrackState extends State<Track> {
  bool _upper = false;
  int? _finger;
  void _find(Reader r, double x, double width) {
    final t = r.q.t;
    if (_upper) {
      final l = _pieces([for (final s in t.rs) r.quran.sections[s].len], width);
      var k = l.length - 1;
      while (k > 0 && l[k].$1 > x) {
        k--;
      }
      final s = r.quran.sections[t.rs[k]], at = s.len * ((x - l[k].$1) / l[k].$2).clamp(0, 1);
      var i = s.q0;
      while (i < s.q1 && r.list[i].t1 <= at) {
        i++;
      }
      return r.scrub(i);
    }
    final b = r.box, l = _pieces([for (var k = b.q0; k <= b.q1; k++) r.list[k].len], width);
    var k = l.length - 1;
    while (k > 0 && l[k].$1 > x) {
      k--;
    }
    r.scrub(b.q0 + k);
  }

  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), two = !r.feed && r.q.t.rs.length > 1;
    void end(PointerEvent e) {
      if (e.pointer != _finger) return;
      setState(() {
        _finger = null;
        _upper = false;
      });
      r.scrubEnd();
    }

    return ExcludeSemantics(
        child: LayoutBuilder(
            builder: (context, box) => IgnorePointer(
                ignoring: r.memorize,
                child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (_finger != null) return;
                      setState(() {
                        _finger = e.pointer;
                        _upper = two && e.localPosition.dy < widget.top + 9;
                      });
                      r.scrubStart();
                      _find(r, e.localPosition.dx, box.maxWidth);
                    },
                    onPointerMove: (e) => e.pointer == _finger ? _find(r, e.localPosition.dx, box.maxWidth) : null,
                    onPointerUp: end,
                    onPointerCancel: end,
                    child: RepaintBoundary(child: CustomPaint(size: Size(box.maxWidth, widget.height), painter: _Lines(r, widget.progress, widget.top, two, _upper)))))));
  }
}

class _Lines extends CustomPainter {
  _Lines(this.r, this.progress, this.top, this.two, this.upper) : super(repaint: progress);
  final Reader r;
  final ValueNotifier<double> progress;
  final double top;
  final bool two, upper;
  @override
  void paint(Canvas canvas, Size size) {
    final q = r.q, b = r.box;
    void bar(double x, double w, double y, double h, double f, Color back, Color front) {
      final o = RRect.fromLTRBR(x, y, x + w, y + h, const Radius.circular(2));
      canvas.drawRRect(o, Paint()..color = back);
      if (f <= 0) return;
      canvas.save();
      canvas.clipRRect(o);
      canvas.drawRect(Rect.fromLTWH(x, y, w * f, h), Paint()..color = front);
      canvas.restore();
    }

    const back = Color(0x38ffffff);
    if (two && !r.memorize) {
      final t = q.t, h = upper ? 7.0 : 3.0;
      for (final (k, (x, w)) in _pieces([for (final s in t.rs) r.quran.sections[s].len], size.width).indexed) {
        final n = t.rs[k];
        bar(x, w, top + 1.5 - h / 2, h, n < q.r ? 1 : n > q.r ? 0 : ((q.t0 + progress.value * q.len) / q.x.len).clamp(0, 1), back, C.hot);
      }
    }
    final first = r.memorize && r.list[b.q0].v == 0 ? b.q0 + 1 : b.q0, y = top + 17;
    for (final (j, (x, w)) in _pieces([for (var k = first; k <= b.q1; k++) r.list[k].len], size.width).indexed) {
      final k = first + j;
      if (r.memorize) {
        final g = r.c?.res[r.list[k].v];
        bar(x, w, y - 4, 8, g == null ? 0 : 1, back, g == null ? back : const [Color(0xffff7a7a), Color(0xffffc46b), C.good][g]);
      } else {
        final now = k == r.pos, g = r.range, h = now ? 13.6 : 8.0;
        bar(x, w, y - h / 2, h, now ? progress.value : k < r.pos ? 1 : 0, g != null && k >= g.a && k <= g.b ? const Color(0x85ffffff) : back, C.hot);
      }
    }
  }

  @override
  bool shouldRepaint(_Lines o) => true;
}
