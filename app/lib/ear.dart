// The voice check. The app only talks to [Ear], so tests can use one that hears what it is told.
import 'dart:async';

import 'package:tilawa_sdk/tilawa_sdk.dart';

/// Verse and word, counted from 1.
typedef Spot = ({int v, int k});

/// Words from [from] to [to] were heard.
typedef Heard = ({int s, Spot from, Spot to});

/// A mistake. [sure]: true shows it, false takes it back, null leaves it.
typedef Slip = ({String kind, Spot at, bool? sure});

class EarDenied implements Exception {}

abstract class Take {
  /// Closes the microphone and waits for the last words.
  Future<void> stop();
  Future<List<Slip>> slips();
}

abstract class Ear {
  bool get ready;

  /// Makes the model ready: about 50 MB the first time, kept on the device afterwards.
  Future<void> load(void Function(int percent) progress);
  Future<Take> listen(int surah, int from, int to, {required bool tajweed, required void Function(Heard) heard, required void Function(Slip) slip, required void Function() lost});
}

class TilawaEar extends Ear {
  Tilawa? _t;
  Future<void>? _loading;
  @override
  bool get ready => _t != null;
  @override
  Future<void> load(void Function(int) progress) => _loading ??= Tilawa.create(TilawaOptions(
        tier: TilawaTier.lite,
        telemetry: false,
        onProgress: (p) => progress(p.stage == 'model' && p.loaded < p.total ? (p.fraction * 100).round().clamp(0, 99) : 0),
      )).then<void>((t) => _t = t).catchError((Object e) {
        _loading = null;
        throw e;
      });

  /// Opens the microphone for [s]. The answer closes it and ends the session. A test can play a recording instead.
  Future<Future<List<TilawaEvent>> Function()> open(TilawaSession s) async => (await s.listen()).stop;

  @override
  Future<Take> listen(int surah, int from, int to, {required bool tajweed, required void Function(Heard) heard, required void Function(Slip) slip, required void Function() lost}) async {
    final s = await _t!.startMemorization(Passage(surah: surah, fromAyah: from, toAyah: to), policy: SessionPolicy(confirm: Confirm.nextWord, pronunciation: tajweed ? Pronunciation.all : null));
    void on(TilawaEvent e) {
      switch (e) {
        case PositionEvent p when p.state == 'locked' && p.observed.isNotEmpty:
          final o = p.observed.first;
          heard((s: o.word.surah, from: (v: o.span.start.ayah, k: o.span.start.word), to: (v: o.word.ayah, k: o.word.word)));
        case CheckerEvent c:
          slip(_slip(c));
        default:
      }
    }

    s.events.listen(on, onError: (_) => lost());
    try {
      return _Take(s, await open(s), on);
    } on TilawaException catch (e) {
      unawaited(s.dispose());
      if (e.name == 'MicrophoneError' && e.detail == 'denied') throw EarDenied();
      rethrow;
    }
  }
}

Slip _slip(CheckerEvent c) =>
    (kind: c.errorClass, at: (v: c.location.ayah, k: c.location.word), sure: c.state == 'confirmed' || c.due ? true : c.state == 'resolved' || c.state == 'uncertain' ? false : null);

class _Take extends Take {
  _Take(this.s, this.close, this.on);
  final TilawaSession s;
  final Future<List<TilawaEvent>> Function() close;
  final void Function(TilawaEvent) on;
  @override
  Future<void> stop() async => (await close()).forEach(on);
  @override
  Future<List<Slip>> slips() async {
    final l = [for (final c in await s.mistakes()) _slip(c)];
    unawaited(s.dispose());
    return l;
  }
}
