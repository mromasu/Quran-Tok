// The sky over Mecca's hills or Medina's palms. It moves from night to dusk along the order of the surahs.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../hills.dart';
import '../reader.dart';
import 'look.dart';

const _sky = [(0.0, 0xff05151a, 0xff0d3a43), (.4, 0xff072028, 0xff14505a), (.74, 0xff0c3440, 0xff2c6670), (.88, 0xff15424f, 0xff5f4a5e), (1.0, 0xff1c5260, 0xff84505d)];

(Color, Color) skyAt(Reader r) {
  final l = r.quran.surahs, f = l.indexOf(r.q.t) / (l.length - 1), i = max(1, _sky.indexWhere((s) => s.$1 >= f)), a = _sky[i - 1], b = _sky[i], g = (f - a.$1) / (b.$1 - a.$1);
  return (Color.lerp(Color(a.$2), Color(b.$2), g)!, Color.lerp(Color(a.$3), Color(b.$3), g)!);
}

class Sky extends StatelessWidget {
  const Sky({super.key});
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), mecca = r.q.t.city == 'Mecca';
    final (up, low) = skyAt(r);
    return AnimatedSwitcher(
        duration: const Duration(milliseconds: 1400),
        // The old sky stays until the new one covers it.
        reverseDuration: const Duration(milliseconds: 1600),
        switchOutCurve: const Threshold(0),
        layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
        child: RepaintBoundary(key: ValueKey((up, low, mecca)), child: CustomPaint(size: Size.infinite, painter: _Hills(up, low, mecca, MediaQuery.sizeOf(context).height))));
  }
}

class _Hills extends CustomPainter {
  _Hills(this.up, this.low, this.mecca, this.screen);
  final Color up, low;
  final bool mecca;
  final double screen;
  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height * .92, all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [up, low], stops: const [0, .92]).createShader(all));
    Color mix(double land) => Color.lerp(low, C.land, land)!;
    final h = (screen * .14).clamp(48.0, 160.0), scale = max(size.width / 3600, h / 240);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, ground + 1 - h, size.width, h));
    canvas.translate(size.width / 2 - 1800 * scale, ground + 1 - 240 * scale);
    canvas.scale(scale);
    for (final x in const [0.0, 1200.0, 2400.0]) {
      canvas.save();
      canvas.translate(x, 0);
      for (final (kind, d) in mecca ? mountains : oasis) {
        if (kind == 'near' && !mecca) {
          for (final (px, py, s) in palmsBeforeNear) {
            canvas.save();
            canvas.translate(px, py);
            canvas.scale(s);
            for (final leaf in palm) {
              canvas.drawPath(svg(leaf), Paint()..color = mix(.58));
            }
            canvas.restore();
          }
        }
        canvas.drawPath(svg(d), Paint()..color = mix(switch (kind) { 'far' => .42, 'lit' => .24, 'mid' => .72, _ => 1 }));
      }
      canvas.restore();
    }
    canvas.restore();
    canvas.drawRect(Rect.fromLTRB(0, ground, size.width, size.height), Paint()..color = C.land);
  }

  @override
  bool shouldRepaint(_Hills o) => o.up != up || o.low != low || o.mecca != mecca || o.screen != screen;
}
