import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  setUpAll(setUpAssets);

  testWidgets('listens from verse to verse, swipes, and remembers the place', (t) async {
    final a = await App.start(t), r = a.r;
    expect(r.q.v, 0); // the opening bismillah
    expect(t.getSemantics(find.bySemanticsLabel('Memorize')), isSemantics(isButton: true, isEnabled: true, isToggled: false));
    await a.shot('01-start');
    await a.tap('Play');
    expect(r.on, true);
    await a.run(4.2);
    expect([r.q.v, r.on, a.sound.cur], [2, true, r.q.n]);
    await a.shot('02-playing');
    await t.flingFrom(const Offset(195, 500), const Offset(0, -250), 1500);
    await a.run(.1);
    expect([r.q.v, a.sound.playing], [3, false]);
    await a.run(.5);
    expect([r.q.v, a.sound.playing, a.sound.cur], [3, true, r.q.n]);
    await t.dragFrom(const Offset(195, 400), const Offset(0, 300));
    await a.run(.8);
    expect(r.q.v, 2);
    // A small, slow drag goes back to where it was.
    await t.timedDragFrom(const Offset(195, 400), const Offset(0, -60), const Duration(milliseconds: 600));
    await a.run(.6);
    expect(r.q.v, 2);
    await t.tapAt(const Offset(195, 200));
    await a.run(.4);
    expect(r.on, false);
    expect(r.store.get('at'), [96, 2, '96-1a']);
    await a.close();
  });

  testWidgets('every surah follows the last, in the order of the website', (t) async {
    final a = await App.start(t), r = a.r;
    r.go(5);
    r.toggle();
    await a.run(2.5);
    expect(r.q.t.s, isNot(96));
    expect(a.sound.played.last, r.q.n);
    r.go(r.list.length - 1);
    await a.run(2.6);
    expect(r.on, false);
    expect(r.message.value, 'This was the last verse.');
    await a.close();
  });

  testWidgets('repeats a verse and a range the right number of times', (t) async {
    final a = await App.start(t), r = a.r;
    r.go(1);
    r.setEach(2);
    r.toggle();
    await a.run(8.5);
    expect(a.sound.played.map((n) => n - 6106), [1, 1, 2, 2, 3]);
    r.stop();
    a.sound.played.clear();
    r.setEach(1);
    r.setRange(1, 2, 2);
    expect(r.pos, 1);
    r.toggle();
    await a.run(8.6);
    expect(a.sound.played.map((n) => n - 6106), [1, 2, 1, 2, 3]);
    expect(r.range, null);
    await a.tap('Repeat');
    await a.shot('03-repeat');
    await a.tap('5×');
    expect(r.each, 5);
    await a.close();
  });

  testWidgets('long verses change their slides with the recitation', (t) async {
    final a = await App.start(t), r = a.r, k = r.quran.at['2:255']!;
    r.go(k);
    await a.run(1);
    await a.shot('04-long');
    final n = r.quran.parts(r.q).length;
    expect(n, greaterThan(1));
    r.toPart(1);
    await a.run(.6);
    expect(r.part, 1);
    r.toggle();
    expect(a.sound.at, r.quran.partTime(r.q, 1));
    await a.close();
  });

  testWidgets('TikTok mode has its own place and learns', (t) async {
    final a = await App.start(t), r = a.r;
    r.go(2);
    await a.tap('TikTok mode');
    expect(r.feed, true);
    await a.shot('05-tiktok');
    final first = r.box as dynamic, i = first.i as int;
    r.toggle();
    await a.run((first.q1 - first.q0 + 1) * 2 + .5);
    expect((r.box as dynamic).i, isNot(i));
    expect(r.m.heard[i], greaterThan(0));
    await a.tap('More like this');
    expect(r.m.love, isNotEmpty);
    await a.tap('Learn by heart');
    expect(r.m.learn, isNotEmpty);
    await a.tap('By heart');
    await a.shot('06-heart');
    // The passage behind the sheet may be shown under the same topic: tap the one on the sheet.
    await t.tap(find.bySemanticsLabel(RegExp('^Paradise and Hell, ')));
    await a.run(.6);
    expect(r.m.pick, [3]);
    await a.tap('Done');
    await a.tap('TikTok mode');
    expect([r.feed, r.pos], [false, 2]);
    await a.close();
  });

  testWidgets('Memorize: words appear as they are heard, and verses are marked', (t) async {
    final a = await App.start(t, saved: {'at': jsonEncode([112, 1, '112-1'])}), r = a.r, e = a.ear;
    await a.tap('Memorize');
    expect(r.memorize, true);
    expect(r.c!.words.any(r.c!.visible), false);
    await a.shot('07-memorize');
    await a.tap('Recite');
    expect(e.asked, (112, 1, 4));
    expect(e.tajweed, false);
    e.heard!((s: 112, from: (v: 1, k: 1), to: (v: 1, k: 4)));
    e.heard!((s: 112, from: (v: 2, k: 1), to: (v: 2, k: 2)));
    await a.run(.4);
    expect(r.c!.words.where(r.c!.visible).length, 6);
    await a.shot('08-listening');
    // Verse 3 is jumped over, verse 4 recited to its end: the microphone closes by itself.
    e.heard!((s: 112, from: (v: 4, k: 1), to: (v: 4, k: 5)));
    e.found = [(kind: 'skipped_passage', at: (v: 3, k: 1), sure: true)];
    await a.run(2);
    expect(e.stopped, 1);
    expect(r.c!.res, {1: 2, 2: 2, 3: 0, 4: 2});
    expect(r.status.$1, 'You knew 3 of 4.');
    await a.shot('09-result');
    expect(r.m.mem.keys, ['112:1', '112:2', '112:4']);
    r.tap(3);
    expect(r.c!.res[3], 2);
    expect(r.status.$1, 'You know this passage by heart.');
    await a.tap('Start over');
    expect(r.c!.res, isEmpty);
    await a.close();
  });

  testWidgets('tajweed hints never change a mark, and explain themselves', (t) async {
    final a = await App.start(t, saved: {'at': jsonEncode([111, 1, '111-1'])}), r = a.r, e = a.ear;
    await a.tap('Settings');
    await a.tap('Words and tajweed');
    await a.shot('10-settings');
    expect(r.tajweed, true);
    await a.tap('Done');
    await a.tap('Memorize');
    await a.tap('Recite');
    expect(e.tajweed, true);
    e.heard!((s: 111, from: (v: 1, k: 1), to: (v: 1, k: 5)));
    e.found = [(kind: 'madd_natural', at: (v: 1, k: 2), sure: true), (kind: 'qaf_kaf', at: (v: 1, k: 3), sure: true)];
    await a.run(.3);
    await a.tap('Stop');
    expect(r.c!.res, {1: 2});
    expect(r.status.$2, '2 tajweed hints: tap a blue word.');
    r.tap(1, r.c!.words[1]);
    expect(r.status.$1, 'The madd was held too short.');
    await a.run(.2);
    await a.shot('11-hints');
    r.tap(1, r.c!.words[2]);
    expect(r.status.$1, 'Letters that sound alike: ق ك.');
    expect(r.c!.next, 2);
    await a.close();
  });

  testWidgets('a refused microphone and a peek', (t) async {
    final a = await App.start(t, saved: {'at': jsonEncode([112, 1, '112-1']), 'memo': 'true'}), r = a.r;
    expect(r.memorize, true);
    a.ear.denied = true;
    await a.tap('Recite');
    expect(r.note, contains('Settings'));
    a.ear.denied = false;
    await a.tap('Recite');
    r.tap(1);
    a.ear.heard!((s: 112, from: (v: 1, k: 1), to: (v: 1, k: 4)));
    await a.tap('Stop');
    expect(r.c!.res, {1: 0});
    r.startOver();
    await a.tap('Show the text');
    expect(r.asks, true);
    await a.shot('12-ask');
    await a.tap('Hard');
    expect(r.c!.res, {1: 1, 2: 1, 3: 1, 4: 1});
    await a.close();
  });

  testWidgets('finds a surah and a verse', (t) async {
    final a = await App.start(t), r = a.r;
    await a.tap('All surahs');
    await a.shot('13-surahs');
    await t.enterText(find.byType(EditableText), '2:255');
    await a.run(.3);
    await a.shot('14-search');
    await t.tap(find.text('255').last);
    await a.run(1);
    expect([r.q.key, r.on], ['2:255', true]);
    await a.close();
  });

  for (final l in ['kk', 'ru']) {
    testWidgets('language $l', (t) async {
      final a = await App.start(t, saved: {'at': jsonEncode([1, 6, '1-1'])}), r = a.r;
      await a.tap('Language');
      if (l == 'kk') await a.shot('15-languages');
      await a.tap(l == 'kk' ? 'Қазақша' : 'Русский');
      expect(r.lang, l);
      await a.run(.6);
      await a.shot('16-$l');
      r.setFeed(true);
      r.setMemorize(true);
      await a.run(.5);
      await a.shot('17-$l-memorize');
      await a.close();
    });
  }

  for (final (n, s, top, bottom, left) in const [('se', Size(320, 568), 20.0, 0.0, 0.0), ('side', Size(844, 390), 0.0, 21.0, 47.0), ('pad', Size(1024, 1366), 24.0, 20.0, 0.0), ('max', Size(440, 956), 62.0, 34.0, 0.0)]) {
    testWidgets('fits a $n screen', (t) async {
      final a = await App.start(t, size: s, top: top, bottom: bottom, left: left, saved: {'at': jsonEncode([2, 255, '2-34']), 'lang': '"ru"'}), r = a.r;
      await a.shot('20-$n');
      r.setFeed(true);
      await a.run(.6);
      await a.shot('21-$n-tiktok');
      r.setMemorize(true);
      await a.run(.6);
      await a.shot('22-$n-memorize');
      r.showText();
      await a.run(.6);
      r.answer(1);
      await a.run(.6);
      await a.shot('23-$n-result');
      await a.close();
    });
  }

}
