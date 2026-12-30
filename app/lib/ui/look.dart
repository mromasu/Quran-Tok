// Colours, type and the small parts that every screen uses. The same values as on the website.
import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import '../reader.dart';

abstract final class C {
  static const ink = Color(0xfffdf1ee), soft = Color(0xffdcb9bd), land = Color(0xff2c0f1c), bar = Color(0xff1b0811), line = Color(0x2bffffff), hot = Color(0xffff9a86);
  static const good = Color(0xff5fd19c), mark = [Color(0xffff8d8d), Color(0xffffc46b), Color(0xff6fe0ab)], blue = Color(0xffc5e6ff), dots = Color(0xff8fd0ff);
  static const answer = [Color(0xffa8323c), Color(0xff8a5a12), Color(0xff1f7350)];
  static const faint = Color(0x12ffffff);
}

/// The state, for every widget below. They are drawn again when it changes.
class Scope extends InheritedNotifier<Reader> {
  const Scope({super.key, required Reader reader, required super.child}) : super(notifier: reader);
  static Reader of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  static Reader read(BuildContext c) => c.getInheritedWidgetOfExactType<Scope>()!.notifier!;
}

const tabular = [FontFeature.tabularFigures()];

/// Readex Pro has no Cyrillic letters, so Kazakh and Russian use Onest.
TextStyle type(String lang, double size, {int w = 400, Color? color, double height = 1.35, bool digits = false}) => TextStyle(
    fontFamily: lang == 'en' ? 'Readex' : 'Onest',
    fontFamilyFallback: [lang == 'en' ? 'Onest' : 'Readex', 'Hafs'],
    fontSize: size,
    fontWeight: FontWeight.values[(w ~/ 100) - 1],
    fontVariations: [FontVariation('wght', w.toDouble())],
    height: height,
    leadingDistribution: TextLeadingDistribution.even,
    color: color ?? C.ink,
    letterSpacing: 0,
    fontFeatures: digits ? tabular : null,
    decoration: TextDecoration.none);

TextStyle hafs(double size, {double height = 1.95, Color color = C.ink}) =>
    TextStyle(fontFamily: 'Hafs', fontSize: size, height: height, leadingDistribution: TextLeadingDistribution.even, color: color, letterSpacing: 0, decoration: TextDecoration.none);

extension Typed on BuildContext {
  TextStyle type_(double size, {int w = 400, Color? color, double height = 1.35, bool digits = false}) => type(Scope.of(this).lang, size, w: w, color: color, height: height, digits: digits);
}

class _Build extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

final _paths = <String, Path>{};
Path svg(String d) => _paths[d] ??= () {
      final b = _Build();
      writeSvgPathDataToPath(d, b);
      return b.path;
    }();

class Glyph extends StatelessWidget {
  const Glyph(this.d, {super.key, this.size = 24, this.color});
  final String d;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _GlyphPainter(d, color ?? DefaultTextStyle.of(context).style.color ?? C.ink));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.d, this.color);
  final String d;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = svg(d);
    // The gear has a hole; the other icons are drawn as they are.
    if (d.startsWith('M10.03')) p.fillType = PathFillType.evenOdd;
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.d != d || o.color != color;
}

/// Anything that can be tapped: it shrinks a little while pressed.
class Tap extends StatefulWidget {
  const Tap({super.key, required this.onTap, required this.child, this.label, this.on, this.shrink = .96});
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final bool? on;
  final double shrink;
  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;
  void _set(bool d) {
    if (_down != d) setState(() => _down = d);
  }

  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.label,
      toggled: widget.on,
      excludeSemantics: widget.label != null,
      onTap: widget.label != null ? widget.onTap : null,
      child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: AnimatedScale(scale: _down ? widget.shrink : 1, duration: const Duration(milliseconds: 120), child: widget.child)));
}

/// A button with a frame. [on]: chosen.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.onTap, this.on = false, this.size = 16, this.label, this.pad = 14, this.fill, this.ink, this.min = 44, this.bold = false, this.toggles = false});
  final String text;
  final VoidCallback? onTap;
  final bool on, bold, toggles;
  final double size, pad, min;
  final String? label;
  final Color? fill, ink;
  @override
  Widget build(BuildContext context) => Tap(
      onTap: onTap,
      label: label ?? text,
      on: toggles ? on : null,
      child: Container(
          constraints: BoxConstraints(minHeight: min),
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: 6),
          decoration: BoxDecoration(color: on ? C.hot : fill, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.hot : fill ?? C.line)),
          child: Center(widthFactor: 1, heightFactor: 1, child: Text(text, textAlign: TextAlign.center, style: context.type_(size, w: on || bold ? 600 : 400, height: 1.15, color: on ? C.land : ink, digits: true)))));
}

/// The turning ring on a round button.
class Ring extends StatefulWidget {
  const Ring({super.key, required this.color});
  final Color color;
  @override
  State<Ring> createState() => _RingState();
}

class _RingState extends State<Ring> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _a, child: CustomPaint(size: Size.infinite, painter: _RingPainter(widget.color)));
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc((Offset.zero & size).deflate(8.5), 0, 4.7, false, Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3);
  @override
  bool shouldRepaint(_RingPainter o) => o.color != color;
}
