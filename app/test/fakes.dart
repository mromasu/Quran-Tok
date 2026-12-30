import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_playlist/ear.dart';
import 'package:quran_playlist/main.dart';
import 'package:quran_playlist/quran.dart';
import 'package:quran_playlist/reader.dart';
import 'package:quran_playlist/sound.dart';
import 'package:quran_playlist/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A recitation without sound: every verse lasts two seconds of test time.
class FakeSound extends Sound {
  static const length = 2.0;
  final played = <int>[];
  int? cur, then;
  double at = 0;
  @override
  bool playing = false;
  @override
  double get position => at;
  @override
  double? get duration => cur == null ? null : length;
  @override
  Future<void> play(int n, double from, int? next) async {
    cur = n;
    at = from;
    then = next;
    playing = true;
    played.add(n);
  }

  @override
  Future<void> queue(int? n) async => then = n;
  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> resume() async => playing = true;
  void pass(double s) {
    if (!playing) return;
    at += s;
    if (at < length) return;
    if (then == null) {
      at = length;
      onEnd?.call();
      return;
    }
    at -= length;
    cur = then;
    played.add(cur!);
    then = null;
    onNext?.call();
  }
}

class FakeEar extends Ear {
  @override
  bool ready = false;
  void Function(Heard)? heard;
  void Function(Slip)? slip;
  bool denied = false;
  bool? tajweed;
  (int, int, int)? asked;
  List<Slip> found = [];
  int stopped = 0;
  @override
  Future<void> load(void Function(int) progress) async => ready = true;
  @override
  Future<Take> listen(int surah, int from, int to, {required bool tajweed, required void Function(Heard) heard, required void Function(Slip) slip, required void Function() lost}) async {
    if (denied) throw EarDenied();
    asked = (surah, from, to);
    this.tajweed = tajweed;
    this.heard = heard;
    this.slip = slip;
    return _FakeTake(this);
  }
}

class _FakeTake extends Take {
  _FakeTake(this.e);
  final FakeEar e;
  @override
  Future<void> stop() async => e.stopped++;
  @override
  Future<List<Slip>> slips() async => e.found;
}

late Quran quran;
Future<void> setUpAssets() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (f, a) in const [('Hafs', 'hafs'), ('Onest', 'onest'), ('Readex', 'readex')]) {
    await (FontLoader(f)..addFont(rootBundle.load('assets/$a.ttf'))).load();
  }
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle', (_) async => const StandardMessageCodec().encodeMessage([null]));
  quran = await Quran.load('en');
  await quran.need('ru');
  await quran.need('kk');
}

class App {
  App(this.t, this.r, this.sound, this.ear);
  final WidgetTester t;
  final Reader r;
  final FakeSound sound;
  final FakeEar ear;

  static const phone = Size(390, 844), top = 47.0, bottom = 34.0;
  static Future<App> start(WidgetTester t, {Map<String, Object> saved = const {}, Size size = phone, double top = top, double bottom = bottom, double left = 0}) async {
    t.view
      ..devicePixelRatio = 2
      ..physicalSize = size * 2
      ..padding = FakeViewPadding(top: top * 2, bottom: bottom * 2, left: left * 2, right: left * 2)
      ..viewPadding = FakeViewPadding(top: top * 2, bottom: bottom * 2, left: left * 2, right: left * 2);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({for (final e in saved.entries) 'playlist.${e.key}': e.value});
    final sound = FakeSound(), ear = FakeEar(), r = Reader(quran, await Store.open(), sound, ear);
    await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: QuranApp(open: () async => r)));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    return App(t, r, sound, ear);
  }

  /// Lets time pass, for the recitation and for the screen.
  Future<void> run(double s) async {
    for (var x = 0.0; x < s; x += .02) {
      sound.pass(.02);
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> tap(String label) async {
    await t.tap(find.bySemanticsLabel(RegExp('^$label')).first);
    await run(.6);
  }

  Future<void> shot(String name) async {
    final dir = Platform.environment['SHOTS'];
    if (dir == null) return;
    await t.runAsync(() async {
      final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
      final i = await b.toImage(pixelRatio: 2), d = await i.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      i.dispose();
    });
  }

  /// Ends every timer, as the test asks for.
  Future<void> close() async {
    if (r.on) r.stop();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 50));
  }
}
