import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ear.dart';
import 'quran.dart';
import 'reader.dart';
import 'sound.dart';
import 'store.dart';
import 'ui/bar.dart';
import 'ui/look.dart';
import 'ui/stage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  LicenseRegistry.addLicense(() async* {
    for (final (n, f) in const [('Onest', 'onest'), ('Readex Pro', 'readex')]) {
      yield LicenseEntryWithLineBreaks([n], await rootBundle.loadString('assets/OFL-$f.txt'));
    }
  });
  runApp(const QuranApp(open: open));
}

Future<Reader> open({Ear? ear}) async {
  final store = await Store.open(), lang = store.get('lang', 'en'), panel = await Panel.open();
  final r = Reader(await Quran.load(const ['en', 'kk', 'ru'].contains(lang) ? lang : 'en'), store, Stream1(panel), ear ?? TilawaEar());
  panel
    ..onPlay = (() => r.on || r.memorize ? null : r.toggle())
    ..onPause = (() => r.on ? r.stop() : null)
    ..onSkip = (() => r.verse(1))
    ..onBack = (() => r.verse(-1));
  unawaited(r.sound.restore());
  // The voice model is made ready once the app stands on the screen.
  Timer(const Duration(milliseconds: 600), () => r.loadEar().catchError((_) {}));
  return r;
}

class QuranApp extends StatefulWidget {
  const QuranApp({super.key, required this.open});
  final Future<Reader> Function() open;
  @override
  State<QuranApp> createState() => _QuranAppState();
}

class _QuranAppState extends State<QuranApp> {
  Reader? _r;
  @override
  void initState() {
    super.initState();
    widget.open().then((r) => setState(() => _r = r));
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return MaterialApp(
        title: 'Quran',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: C.bar, canvasColor: C.land, splashFactory: NoSplash.splashFactory, colorScheme: const ColorScheme.dark(primary: C.hot, surface: C.land)),
        // Large text settings of the phone are followed up to a point; the verses have their own sizes.
        builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
        home: r == null ? const ColoredBox(color: C.bar) : Scope(reader: r, child: const Home()));
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Reader _r = Scope.read(context);
  final _progress = ValueNotifier(0.0);
  late final _ticker = createTicker((_) {
    _r.tick();
    _progress.value = _r.progress;
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _r.addListener(_sync);
    _sync();
  }

  // Frames are drawn only while something plays.
  void _sync() {
    _progress.value = _r.progress;
    if (_r.on && !_ticker.isActive) _ticker.start();
    if (!_r.on && _ticker.isActive) _ticker.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _r.rec != null) _r.end();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _r.removeListener(_sync);
    _ticker.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final Shape shape = (wide: size.width >= 760, short: size.height <= 460 && size.width >= 560, small: size.height <= 620 && size.width < 760);
    return Scaffold(
        resizeToAvoidBottomInset: false,
        body: Column(children: [Expanded(child: Stage(shape)), Bar(shape, progress: _progress)]));
  }
}
