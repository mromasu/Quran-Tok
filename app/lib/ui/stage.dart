// The picture with the verses, and the buttons on it.
import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import 'bar.dart';
import 'look.dart';
import 'page.dart';
import 'sheets.dart';
import 'sky.dart';
import 'strip.dart';

class Stage extends StatelessWidget {
  const Stage(this.shape, {super.key});
  final Shape shape;
  @override
  Widget build(BuildContext context) {
    final r = Scope.of(context), i = r.i, x = MediaQuery.paddingOf(context).top, wide = shape.wide && !shape.short, side = wide || shape.short, mz = r.memorize;
    final top = x + (shape.short ? (r.feed ? 66 : 46) : wide ? (r.feed ? 80 : 58) : r.feed ? 74 : 50), low = shape.short ? 44.0 : wide ? 48.0 : r.feed ? 64.0 : 30.0;
    const dim = Color(0xd0ffffff);
    final foot = shape.short ? 48.0 : wide ? 72.0 : 110.0, up = x + (shape.short ? 0.0 : wide ? 10.0 : 4.0);
    Widget corner(Widget child, String label, VoidCallback f) => Tap(onTap: f, label: label, child: child);
    final all = Stack(children: [
      Positioned.fill(child: Offstage(offstage: mz, child: TickerMode(enabled: !mz, child: StripView(room: (top: top, bottom: low, side: wide ? 80 : shape.short ? 84 : 18))))),
      // Verses on their way out fade into the sky before they reach the buttons at the top.
      if (!side && !mz) Positioned(top: 0, left: 0, right: 0, height: top, child: IgnorePointer(child: AnimatedContainer(duration: const Duration(milliseconds: 1400), decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .62, 1], colors: [skyAt(r).$1, skyAt(r).$1, skyAt(r).$1.withValues(alpha: 0)]))))),
      if (mz) ...[
        Positioned(top: top, left: 0, right: 0, bottom: foot, child: RecitePage(side: side ? 84 : 18)),
        Positioned(left: side ? 140 : 16, right: side ? 140 : 16, bottom: side ? 0 : 42, height: side ? foot : 68, child: ReciteStatus(short: shape.short)),
        if (r.someDone && r.rec == null && r.note.isEmpty) Positioned(right: 4, bottom: wide ? 8 : 0, child: Tap(onTap: r.startOver, child: SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Center(widthFactor: 1, child: Text(i.me('over'), style: context.type_(14, w: 600, color: dim))))))),
      ],
      if (r.feed || mz)
        Positioned(
            left: 4,
            bottom: wide ? 8 : 0,
            child: corner(SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [const Glyph(Ic.book, color: dim), const SizedBox(width: 7), Text(i['heart'], style: context.type_(14, w: 600, color: dim))]))), i['heart'], () => openHeart(context))),
      Positioned(
          top: up,
          left: 84,
          right: 84,
          child: Center(
              child: Tap(
                  onTap: () => r.setFeed(!r.feed),
                  on: r.feed,
                  label: i['forYou'],
                  child: SizedBox(
                      height: 44,
                      child: Center(
                          widthFactor: 1,
                          child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 32,
                              padding: const EdgeInsets.symmetric(horizontal: 11),
                              decoration: BoxDecoration(color: r.feed ? C.hot : const Color(0x00ff9a86), borderRadius: BorderRadius.circular(16), border: Border.all(color: r.feed ? C.hot : const Color(0x4dffffff))),
                              child: Center(widthFactor: 1, child: Text(i['forYou'], maxLines: 1, style: context.type_(14, w: r.feed ? 600 : 400, color: r.feed ? C.land : dim))))))))),
      if (r.feed) Positioned(top: up + (shape.short ? 42 : 44), left: 16, right: 16, child: IgnorePointer(child: _Tag(r.tag))),
      Positioned(
          top: up,
          left: 8,
          child: corner(SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [const Glyph(Ic.globe, size: 20, color: Color(0xc4ffffff)), const SizedBox(width: 6), Text(i['code'], style: context.type_(14, w: 600, color: const Color(0xc4ffffff)))]))), '${i['lang']}: ${i['own']}', () => openLanguages(context))),
      Positioned(top: up, right: 8, child: corner(const SizedBox(width: 44, height: 44, child: Center(child: Glyph(Ic.gear, color: Color(0xc4ffffff)))), i['settings'], () => openSettings(context))),
      Positioned(top: x + (wide ? 80 : 52), left: 24, right: 24, child: const IgnorePointer(child: _Say())),
    ]);
    return Stack(children: [const Positioned.fill(child: Sky()), Positioned.fill(child: SafeArea(top: false, bottom: false, child: all))]);
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.tag);
  final (String, String) tag;
  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [TextSpan(text: tag.$1, style: context.type_(14, w: 600)), TextSpan(text: tag.$2)]), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type_(14, color: C.soft));
}

class _Say extends StatelessWidget {
  const _Say();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: Scope.of(context).message,
      builder: (context, s, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: s == null
              ? const SizedBox()
              : Center(
                  key: ValueKey(s),
                  child: Semantics(liveRegion: true, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: const Color(0xf01b0811), borderRadius: BorderRadius.circular(10)), child: Text(s, textAlign: TextAlign.center, style: context.type_(15)))))));
}
