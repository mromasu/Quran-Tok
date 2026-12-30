// The recitation. The app only talks to [Sound], so tests can use a silent one.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

abstract class Sound {
  /// The queued verse has started, or the verse ended and nothing was queued.
  void Function()? onNext, onEnd;
  void Function()? onError;

  /// Paused or resumed by the phone: headphones, a call.
  void Function(bool playing)? onOutside;
  void Function(bool waiting)? onWait;
  Future<void> play(int n, double at, int? then);
  Future<void> queue(int? n);
  Future<void> pause();
  Future<void> resume();
  double get position;
  double? get duration;
  bool get playing;

  /// Takes the loudspeaker back after the microphone was used.
  Future<void> restore() async {}

  /// What the lock screen shows.
  void show(String title, bool on) {}
}

/// Two files on the server are old, faulty versions (37:152 starts with other recitation, 78:40 is another take). EveryAyah has the corrected ones.
String recording(int n) => switch (n) {
      3940 => 'https://everyayah.com/data/Alafasy_64kbps/037152.mp3',
      5712 => 'https://everyayah.com/data/Alafasy_64kbps/078040.mp3',
      _ => 'https://cdn.islamic.network/quran/audio/64/ar.alafasy/$n.mp3',
    };

/// Streams the verses one after another. The player always holds the next verse too, so there is no gap, also with the screen locked.
class Stream1 extends Sound {
  Stream1(this.panel) {
    _p.sequenceStateStream.listen((s) {
      final id = s.currentSource?.tag;
      if (_loading || id == null || id == _cur) return;
      if (id == _next) {
        _cur = _next;
        _next = null;
        _then = null;
        onNext?.call();
        if ((s.currentIndex ?? 0) > 12) _do(() => _p.removeAudioSourceRange(0, (_p.currentIndex ?? 1) - 1));
      }
    });
    _p.processingStateStream.listen((s) {
      onWait?.call(_p.playing && (s == ProcessingState.loading || s == ProcessingState.buffering));
      if (s == ProcessingState.completed && _p.playing && _next == null) onEnd?.call();
    });
    _p.playingStream.listen((x) {
      if (x != _want) {
        _want = x;
        onOutside?.call(x);
      }
    });
    _p.errorStream.listen((_) {
      if (_want) onError?.call();
    });
  }
  final Panel panel;
  final _p = AudioPlayer();
  int _ids = 0, _turn = 0;
  Object? _cur, _next;
  int? _then;
  bool _want = false;

  /// While a new list is set, the player still names the place in the old one, which must not pass for the next verse.
  bool _loading = false;
  Future<void> _last = Future.value();

  // Changes to the list go one after another.
  Future<void> _do(Future<void> Function() f) => _last = _last.then((_) => f()).catchError((_) {});
  AudioSource _file(int n, Object id) => AudioSource.uri(Uri.parse(recording(n)), tag: id);

  @override
  Future<void> play(int n, double at, int? then) {
    final my = ++_turn, a = ++_ids, b = then == null ? null : ++_ids;
    _cur = a;
    _next = b;
    _then = then;
    _want = true;
    return _do(() async {
      if (my != _turn) return;
      _loading = true;
      try {
        await _p.setAudioSources([_file(n, a), if (b != null) _file(then!, b)], initialIndex: 0, initialPosition: Duration(milliseconds: (at * 1000).round()));
        _loading = false;
        if (my == _turn && _want) unawaited(_p.play());
      } on PlayerInterruptedException {
        return;
      } catch (_) {
        if (my == _turn) onError?.call();
      } finally {
        _loading = false;
      }
    });
  }

  @override
  Future<void> queue(int? n) {
    if (n == _then && (n == null) == (_next == null)) return Future.value();
    _then = n;
    final my = _turn, id = n == null ? null : ++_ids;
    _next = id;
    return _do(() async {
      if (my != _turn) return;
      final i = (_p.currentIndex ?? 0) + 1;
      if (_p.audioSources.length > i) await _p.removeAudioSourceRange(i, _p.audioSources.length);
      if (id != null && id == _next) await _p.addAudioSource(_file(n!, id));
    });
  }

  @override
  Future<void> pause() {
    _want = false;
    return _p.pause();
  }

  @override
  Future<void> resume() async {
    _want = true;
    unawaited(_p.play());
  }

  @override
  double get position => _p.position.inMicroseconds / 1e6;
  @override
  double? get duration => _p.duration == null ? null : _p.duration!.inMicroseconds / 1e6;
  @override
  bool get playing => _p.playing;
  @override
  Future<void> restore() async {
    final s = await AudioSession.instance;
    await s.configure(const AudioSessionConfiguration.music());
  }

  @override
  void show(String title, bool on) => panel.show(title, on);
}

/// The buttons on the lock screen and on headphones.
class Panel extends BaseAudioHandler {
  void Function()? onPlay, onPause, onSkip, onBack;
  static Future<Panel> open() => AudioService.init(
      builder: Panel.new,
      config: const AudioServiceConfig(androidNotificationChannelId: 'io.github.mromasu.quran.audio', androidNotificationChannelName: 'Recitation', androidNotificationOngoing: true));
  void show(String title, bool on) {
    if (mediaItem.value?.title != title) mediaItem.add(MediaItem(id: title, title: title, artist: 'Mishary Alafasy', album: 'Quran playlist'));
    playbackState.add(PlaybackState(controls: [MediaControl.skipToPrevious, on ? MediaControl.pause : MediaControl.play, MediaControl.skipToNext], androidCompactActionIndices: const [0, 1, 2], processingState: AudioProcessingState.ready, playing: on));
  }

  @override
  Future<void> play() async => onPlay?.call();
  @override
  Future<void> pause() async => onPause?.call();
  @override
  Future<void> skipToNext() async => onSkip?.call();
  @override
  Future<void> skipToPrevious() async => onBack?.call();
  @override
  Future<void> stop() async => onPause?.call();
}
