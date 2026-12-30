// The strip of verses: slot n sits n screens below slot 0 and holds one verse. Only the strip moves, so two verses can never overlap.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../quran.dart';
import '../reader.dart';
import 'look.dart';

/// Room for a slide on the stage.
typedef Room = ({double top, double bottom, double side});

/// A spring without overshoot that starts from wherever the strip is and however fast it moves.
class _Glide extends Simulation {
  _Glide(this.d, this.v, this.w, this.to) : super(tolerance: const Tolerance(distance: .0006, velocity: .006));

  /// Distance and speed at the start, in screens and screens a second. w: how strongly it pulls.
  final double d, v, w, to;
  double _left(double t) => (d + (v + w * d) * t) * exp(-w * t);
  @override
  double x(double time) => to + _left(time);
  @override
  double dx(double time) => (v - w * (v + w * d) * time) * exp(-w * time);
  @override
  bool isDone(double time) => _left(time).abs() < .0006 && dx(time).abs() < .02;
}

class _Slot {
  _Slot(this.slide, this.i, this.k);
  Slide slide;
  int i, k;
  final key = UniqueKey();
}

class StripView extends StatefulWidget {
  const StripView({super.key, required this.room});
  final Room room;
  @override
  State<StripView> createState() => _StripViewState();
}

class _StripViewState extends State<StripView> with SingleTickerProviderStateMixin implements Strip {
  late final _y = AnimationController.unbounded(vsync: this)..addStatusListener((s) => s == AnimationStatus.completed ? _rest() : null);
  late final Reader r = Scope.read(context);
  final _slots = <int, _Slot>{};
  int _s = 0;
  double _h = 1, _from = 0, _moved = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      r.strip = this;
      show(0);
    });
  }

  @override
  void dispose() {
    if (r.strip == this) r.strip = null;
    _y.dispose();
    super.dispose();
  }

  bool _seen(int n) => (n - _y.value).abs() < .99;
  void _put(int n, int i, [int k = 0]) {
    final s = _slots[n], q = r.slideAt(i);
    if (q == null) return;
    if (s != null && s.slide == q && s.k == k) return;
    if (s != null && _seen(n)) {
      s
        ..slide = q
        ..i = i
        ..k = k;
    } else {
      _slots[n] = _Slot(q, i, k);
    }
  }

  void _around() {
    for (final d in const [1, -1]) {
      if (!_seen(_s + d) || _slots[_s + d] == null) _put(_s + d, r.pos + d);
    }
  }

  @override
  void show(int dir, {double? speed, double? velocity}) {
    if (!mounted) return;
    setState(() {
      _s += dir;
      _put(_s, r.pos, r.part);
      _around();
    });
    if (dir != 0) _glide(speed ?? 12, velocity);
  }

  void _glide(double w, [double? velocity]) {
    final x = _y.value - _s;
    var v = velocity ?? _y.velocity;
    if (MediaQuery.disableAnimationsOf(context) || x.abs() < .0005) {
      _y.value = _s.toDouble();
      return _rest();
    }
    if (v * x < 0 && v.abs() > w * x.abs()) v = -w * x;
    _y.animateWith(_Glide(x, v, w, _s.toDouble()));
  }

  void _rest() {
    if (!mounted || r.holding) return;
    setState(() {
      _slots.removeWhere((n, s) => !_seen(n) && ((n - _s).abs() > 1 || r.slideAt(r.pos + n - _s) != s.slide));
      _around();
    });
  }

  @override
  void reset() => setState(() {
        _slots.clear();
        _y.stop();
        _y.value = _s.toDouble();
      });
  @override
  void trim() => setState(() => _slots.removeWhere((n, s) => n > _s && !_seen(n)));

  // A swipe takes hold of the strip, even while it is still moving, and letting go hands its speed to the spring.
  void _start(DragStartDetails d) {
    r.holding = true;
    _y.stop();
    _from = _y.value;
    _moved = 0;
    setState(_around);
  }

  void _move(DragUpdateDetails d) {
    _moved -= d.primaryDelta! / _h;
    double soft(double d) => .5 * d / (.5 + d);
    final lo = _s - (r.slideAt(r.pos - 1) != null ? 1.0 : 0.0), hi = _s + (r.slideAt(r.pos + 1) != null ? 1.0 : 0.0);
    var y = _from + _moved;
    if (y > hi) y = hi + soft(y - hi);
    if (y < lo) y = lo - soft(lo - y);
    _y.value = y;
  }

  void _end([double velocity = 0]) {
    final v = -velocity / _h, dir = _moved.sign.toInt();
    if (dir != 0 && r.slideAt(r.pos + dir) != null && (v * dir > .55 && _moved.abs() > .025 || _moved.abs() > .22 && v * dir > -.4)) {
      r.holding = false;
      r.go(r.pos + dir, dir: dir, speed: 15, velocity: v);
    } else {
      r.holdEnd();
      _glide(15, v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context);
    return LayoutBuilder(builder: (context, box) {
      _h = box.maxHeight;
      return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: r.toggle,
          onVerticalDragStart: _start,
          onVerticalDragUpdate: _move,
          onVerticalDragEnd: (d) => _end(d.primaryVelocity ?? 0),
          onVerticalDragCancel: () => r.holding ? _end() : null,
          child: ClipRect(
              child: Stack(children: [
            for (final MapEntry(key: n, value: s) in _slots.entries)
              AnimatedBuilder(
                  key: s.key,
                  animation: _y,
                  builder: (_, child) => Transform.translate(offset: Offset(0, (n - _y.value) * _h), child: child),
                  child: RepaintBoundary(child: ExcludeSemantics(excluding: n != _s, child: SlideView(s.slide, s.k, room: widget.room, current: n == _s)))),
          ])));
    });
  }
}

/// The sizes the reader may choose from, and the chosen one.
({double min, double max, double v}) sizeLimits(Reader r, String k, double w) {
  final (lo, hi, def) = k == 'a'
      ? (18.0, (w * .17).clamp(60.0, 110.0), (w * .05).clamp(34.0, 68.0))
      : (12.0, (w * .09).clamp(34.0, 52.0), (w * .021).clamp(20.0, 30.0));
  return (min: lo, max: hi.roundToDouble(), v: (r.sizes[k] ?? def.roundToDouble()).clamp(lo, hi.roundToDouble()));
}

class SlideView extends StatelessWidget {
  const SlideView(this.q, this.k, {super.key, required this.room, required this.current});
  final Slide q;
  final int k;
  final Room room;
  final bool current;

  static final _fits = <Object, (double, double, double)>{};

  InlineSpan _arabic(Reader r, double a) {
    if (q.v > 0) return TextSpan(text: r.quran.arabic(q, k), style: hafs(a));
    return TextSpan(style: hafs(a), text: r.quran.arabic(q, 0));
  }

  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), n = r.quran.parts(q).length;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth - room.side * 2, h = box.maxHeight, space = h - room.top - room.bottom;
      final la = sizeLimits(r, 'a', box.maxWidth).v, le = sizeLimits(r, 'e', box.maxWidth).v;
      final (a, e, ew) = _fit(r, w, space, la, le);
      final t = q.t, sub = t.means(r.lang) ?? r.i.count(t.b - t.a + 1);
      final words = Column(mainAxisSize: MainAxisSize.min, children: [
        if (q.v == 0) ...[
          Text(t.named(r.lang), textAlign: TextAlign.center, style: type(r.lang, a * .5, w: 600, height: 1.3)),
          Text(sub, textAlign: TextAlign.center, style: type(r.lang, a * .36, w: 300, height: 1.3, color: C.soft)),
          SizedBox(height: a * .25),
        ],
        Text.rich(_arabic(r, a), textAlign: TextAlign.center, textDirection: TextDirection.rtl, locale: const Locale('ar'), textScaler: TextScaler.noScaling),
        SizedBox(height: e * .6),
        SizedBox(width: ew, child: Text(r.quran.meaning(q, k, r.lang), textAlign: TextAlign.center, style: type(r.lang, e, w: 300, height: 1.38), textScaler: TextScaler.noScaling)),
      ]);
      return Stack(children: [
        Positioned.fill(
            child: CustomSingleChildLayout(
                delegate: _Middle(room),
                // The old words fade out completely before the new ones fade in.
                child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 340),
                    switchInCurve: const Interval(.36, 1, curve: Curves.easeOut),
                    switchOutCurve: const Interval(.64, 1),
                    child: SizedBox(key: ValueKey((q.key, q.x.id, k, r.lang)), width: w, child: words)))),
        if (n > 0)
          Positioned(
              left: 18,
              right: 18,
              bottom: room.bottom - 28,
              child: AnimatedOpacity(
                  opacity: current ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var j = 0; j <= n; j++)
                      Tap(
                          onTap: current ? () => r.toPart(j) : null,
                          label: r.i.slide(j + 1, n + 1),
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 3),
                              child: AnimatedContainer(duration: const Duration(milliseconds: 250), width: 22, height: 4, decoration: BoxDecoration(color: j == k ? C.hot : const Color(0x45ffffff), borderRadius: BorderRadius.circular(2))))),
                  ]))),
      ]);
    });
  }

  /// The sizes of both texts, and the width of the translation. If the pair is too tall, both shrink together, and neither goes below a readable size unless nothing else fits.
  (double, double, double) _fit(Reader r, double w, double space, double la, double le) {
    final key = (q.key, q.x.id, k, r.lang, w, space, la, le);
    if (_fits.length > 600) _fits.clear();
    return _fits[key] ??= () {
      final arabic = r.quran.arabic(q, k), meaning = r.quran.meaning(q, k, r.lang);
      TextPainter lay(String s, TextStyle st, TextDirection d, double w) => TextPainter(text: TextSpan(text: s, style: st), textDirection: d, textAlign: TextAlign.center)..layout(maxWidth: w);
      double tall(double a, double e) {
        final p = lay(arabic, hafs(a), TextDirection.rtl, w), m = lay(meaning, type(r.lang, e, w: 300, height: 1.38), TextDirection.ltr, min(w, e * 44));
        final h = p.height + m.height + e * .6 + (q.v == 0 ? a * (.5 * 1.3 + .36 * 1.3 + .25) + 2 : 0);
        p.dispose();
        m.dispose();
        return h;
      }

      var a = la, e = le;
      if (tall(a, e) > space) {
        for (final (ma, me) in const [(22.0, 15.0), (0.0, 0.0)]) {
          (double, double) at(double f) => (max(min(la, ma), la * f), max(min(le, me), le * f));
          bool ok(double f) => tall(at(f).$1, at(f).$2) <= space;
          var lo = .15, hi = 1.0;
          if (!ok(lo)) {
            (a, e) = at(lo);
            continue;
          }
          while (hi - lo > .015) {
            final m = (lo + hi) / 2;
            ok(m) ? lo = m : hi = m;
          }
          (a, e) = at(lo);
          break;
        }
      }
      // Lines of about the same length: the narrowest column with the same number of lines.
      final full = min(w, e * 44), st = type(r.lang, e, w: 300, height: 1.38);
      int lines(double w) {
        final p = lay(meaning, st, TextDirection.ltr, w), n = p.computeLineMetrics().length;
        p.dispose();
        return n;
      }

      final n = lines(full);
      var lo = full * .4, hi = full;
      if (n > 1 && n < 7) {
        for (var i = 0; i < 7; i++) {
          final m = (lo + hi) / 2;
          lines(m) == n ? hi = m : lo = m;
        }
      }
      return (a, e, min(full, hi + 1));
    }();
  }
}

/// The pair sits in the exact middle. The spare space gives way when a long verse needs the room.
class _Middle extends SingleChildLayoutDelegate {
  _Middle(this.room);
  final Room room;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(maxWidth: c.maxWidth);
  @override
  Offset getPositionForChild(Size size, Size child) => Offset((size.width - child.width) / 2, max((size.height - child.height) / 2, room.top).clamp(0, max(0, max(room.top, size.height - room.bottom - child.height))));
  @override
  bool shouldRelayout(_Middle o) => o.room != room;
}
