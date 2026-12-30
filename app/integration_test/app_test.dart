// The real app on a phone or a simulator: the recitation from the internet and the real voice model.
// CLIP is a WAV file (16 kHz, mono, 16 bit) of Al-Ikhlaas 1-4 to recite instead of the microphone:
//   flutter test integration_test -d <device> --dart-define=CLIP=/tmp/ikhlaas.wav
// It prints "SHOT <name>" and waits at every picture worth taking (tool/shots.sh takes them).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quran_playlist/ear.dart';
import 'package:quran_playlist/main.dart' as app;
import 'package:quran_playlist/reader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';

const clip = String.fromEnvironment('CLIP');

class ClipEar extends TilawaEar {
  int samples = 0;
  @override
  Future<Future<List<TilawaEvent>> Function()> open(TilawaSession s) async {
    final b = File(clip).readAsBytesSync(), pcm = b.buffer.asInt16List(44, (b.length - 44) ~/ 2);
    var going = true;
    final all = () async {
      for (var i = 0; i < pcm.length && going; i += 1600) {
        final part = Float32List.fromList([for (var k = i; k < i + 1600 && k < pcm.length; k++) pcm[k] / 32768]);
        await s.pushAudio(part);
        samples += part.length;
        await Future<void>.delayed(const Duration(milliseconds: 95));
      }
    }();
    return () async {
      going = false;
      await all;
      return s.end();
    };
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('listens, swipes, and checks a recitation', (t) async {
    await (await SharedPreferences.getInstance()).clear();
    final ear = clip.isEmpty ? null : ClipEar();
    late Reader r;
    await t.pumpWidget(app.QuranApp(open: () async => r = await app.open(ear: ear)));
    Future<void> run(double s) async {
      final end = DateTime.now().add(Duration(milliseconds: (s * 1000).round()));
      while (DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    Future<bool> until(bool Function() f, double s) async {
      for (var x = 0.0; x < s && !f(); x += .1) {
        await run(.1);
      }
      return f();
    }

    Future<void> shot(String n) async {
      await run(1.6);
      // ignore: avoid_print
      print('SHOT $n');
      await run(2.5);
    }

    Future<void> tap(String label) async {
      await t.tap(find.bySemanticsLabel(RegExp('^$label')).first);
      await run(.7);
    }

    await until(() => find.bySemanticsLabel('Play').evaluate().isNotEmpty, 20);
    await shot('01-opening');
    await tap('Play');
    expect(await until(() => r.sound.position > .5 && r.progress > 0, 20), true, reason: 'the recitation starts');
    expect(await until(() => r.q.v == 1, 15), true, reason: 'the first verse follows the opening');
    expect(await until(() => r.q.v == 2, 15), true, reason: 'the second verse follows');
    await shot('02-listening');
    // Three times: a swipe after the app has gone on by itself moves one verse, on the screen and in the recitation.
    for (var n = 0; n < 3; n++) {
      final before = r.pos;
      expect(await until(() => r.pos == before + 1 && r.sound.position > .8 && r.sound.position < 2 || r.pos > before + 1, 40), true, reason: 'goes on by itself');
      final v = r.pos;
      await t.fling(find.byType(app.Home), const Offset(0, -300), 1500);
      expect(await until(() => r.pos > v && r.on && r.sound.position > .3 && ((r.sound.duration ?? 0) - r.q.len).abs() < .05, 15), true, reason: 'the recording of the verse on the screen plays after a swipe');
      expect(r.pos, v + 1);
    }
    await tap('Pause');
    expect(r.sound.playing, false);
    r.go(r.quran.at['2:255']!);
    await shot('03-long-verse');
    await tap('TikTok mode');
    await shot('04-tiktok-mode');
    await tap('By heart');
    await shot('05-by-heart');
    await tap('Done');
    await tap('TikTok mode');
    await tap('Settings');
    r.setTajweed(true);
    await shot('06-settings');
    await tap('Done');
    await tap('All surahs');
    await shot('07-surahs');
    await tap('Close');
    r.go(r.quran.at['112:1']!);
    await run(1);
    await tap('Memorize');
    await shot('08-memorize');
    expect(await until(() => r.ear.ready, 240), true, reason: 'the voice model loads');
    if (ear != null) {
      await tap('Recite');
      expect(await until(() => r.c!.words.where((w) => w.said).length > 5, 30), true, reason: 'words appear as they are heard');
      await shot('09-reciting');
      expect(await until(() => r.rec == null && !r.micBusy && r.c!.res.length == 4, 40), true, reason: 'the microphone closes by itself');
      expect(r.c!.res, {1: 2, 2: 2, 3: 2, 4: 2});
      await shot('10-result');
    }
    r.setMemorize(false);
    await r.setLang('ru');
    r.go(r.quran.at['93:1']!);
    await shot('11-russian');
    await r.setLang('kk');
    await shot('12-kazakh');
  }, timeout: const Timeout(Duration(minutes: 12)));
}
