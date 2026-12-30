// Memorize: the whole section on one page, and the message under it.
import 'package:material_ui/material_ui.dart';

import '../quran.dart';
import '../reader.dart';
import 'look.dart';
import 'strip.dart' show sizeLimits;

class RecitePage extends StatefulWidget {
  const RecitePage({super.key, required this.side});
  final double side;
  @override
  State<RecitePage> createState() => _RecitePageState();
}

class _RecitePageState extends State<RecitePage> {
  final _scroll = ScrollController();
  final _keys = <Word, GlobalKey>{};
  Recital? _shown;
  late final Reader _r = Scope.read(context);
  @override
  void initState() {
    super.initState();
    _r.heardWord.addListener(_follow);
  }

  @override
  void dispose() {
    _r.heardWord.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  // The page moves on when the reciter comes near its lower edge.
  void _follow() {
    final o = _keys[_r.heardWord.value]?.currentContext, view = context.findRenderObject() as RenderBox?, b = o?.findRenderObject() as RenderBox?;
    if (o == null || view == null || b == null) return;
    final y = b.localToGlobal(Offset.zero, ancestor: view).dy;
    if (y + b.size.height > view.size.height - 50 || y < 0) Scrollable.ensureVisible(o, alignment: .3, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), c = r.c;
    if (c == null) return const SizedBox();
    if (c != _shown) {
      _shown = c;
      _keys.clear();
      if (_scroll.hasClients) WidgetsBinding.instance.addPostFrameCallback((_) => _scroll.hasClients ? _scroll.jumpTo(0) : null);
    }
    final size = sizeLimits(r, 'a', MediaQuery.sizeOf(context).width).v.clamp(18.0, 64.0), kids = <Widget>[];
    for (final (k, w) in c.words.indexed) {
      kids.add(_WordView(w, size, c.visible(w), () => r.tap(w.v, w), key: _keys[w] ??= GlobalKey()));
      if (k + 1 == c.words.length || c.words[k + 1].v != w.v) kids.add(_Number(w.v, size, c.res[w.v]));
    }
    return ShaderMask(
        shaderCallback: (b) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [Colors.transparent, Colors.black, Colors.black, Colors.transparent], stops: [0, 12 / b.height, 1 - 26 / b.height, 1]).createShader(b),
        blendMode: BlendMode.dstIn,
        child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
                controller: _scroll,
                child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Padding(
                        padding: EdgeInsets.fromLTRB(widget.side, 10, widget.side, 24),
                        child: Center(
                            child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 1000),
                                child: Wrap(textDirection: TextDirection.rtl, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: size * .24, children: kids))))))));
  }
}

class _WordView extends StatelessWidget {
  const _WordView(this.w, this.size, this.visible, this.onTap, {super.key});
  final Word w;
  final double size;
  final bool visible;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final hint = w.hints != null && !w.bad, color = !visible ? Colors.transparent : w.bad ? C.mark[0] : hint ? C.blue : C.ink;
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
            painter: _Under(!visible ? 0 : w.bad ? 1 : hint ? 2 : 3),
            child: ExcludeSemantics(excluding: !visible, child: Text(w.text, textDirection: TextDirection.rtl, locale: const Locale('ar'), textScaler: TextScaler.noScaling, style: hafs(size, height: 2, color: color)))));
  }
}

/// The line under a word: hidden, missed, or with a hint.
class _Under extends CustomPainter {
  _Under(this.kind);
  final int kind;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * .84;
    switch (kind) {
      case 0:
        canvas.drawRect(Rect.fromLTRB(size.width * .04, size.height * .72, size.width * .96, size.height * .72 + 2), Paint()..color = const Color(0x5cffffff));
      case 1:
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), Paint()..color = C.mark[0]);
      case 2:
        for (var x = 1.5; x < size.width; x += 6) {
          canvas.drawCircle(Offset(x, y + 1), 1.5, Paint()..color = C.dots);
        }
    }
  }

  @override
  bool shouldRepaint(_Under o) => o.kind != kind;
}

class _Number extends StatelessWidget {
  const _Number(this.v, this.size, this.grade);
  final int v;
  final double size;
  final int? grade;
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), g = grade;
    return Tap(
        onTap: () => r.tap(v),
        label: r.i.at(v, r.q.t.b) + (g == null ? '' : ', ${r.i[const ['forgot', 'hard', 'knew'][g]]}'),
        child: ConstrainedBox(constraints: const BoxConstraints(minWidth: 44), child: Text('\u06dd${arabicNumber(v)}', textAlign: TextAlign.center, textDirection: TextDirection.rtl, textScaler: TextScaler.noScaling, style: hafs(size, height: 2, color: g == null ? C.soft : C.mark[g]))));
  }
}

/// What to do next, or how it went. After the text was shown: how well did you know it?
class ReciteStatus extends StatelessWidget {
  const ReciteStatus({super.key, required this.short});
  final bool short;
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i;
    if (r.asks) {
      return Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (!short) Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(i.me('ask'), style: context.type_(14, height: 1.2))),
                Row(children: [
                  for (final (g, k) in const ['forgot', 'hard', 'knew'].indexed) ...[if (g > 0) const SizedBox(width: 8), Expanded(child: Pill(i[k], onTap: () => r.answer(g), size: 14, pad: 6, bold: true, fill: C.answer[g]))],
                ]),
              ])));
    }
    final (line, small) = r.status;
    return Semantics(
        liveRegion: true,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(child: Text(line, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.type_(short ? 13 : 15, height: 1.3))),
          if (small.isNotEmpty) Text(small, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.type_(short ? 12 : 13, height: 1.3, color: C.soft)),
        ]));
  }
}
