// The words of the app in three languages. The fixed ones are in assets/strings.json, the ones with numbers in them are here.
class Words {
  Words(this.lang, this._m);
  final String lang;
  final Map<String, dynamic> _m;
  String operator [](String k) => _m[k] as String;
  List<String> list(String k) => (_m[k] as List).cast<String>();
  String me(String k) => _m['me'][k] as String;
  String why(String k) => _m['why'][k] as String;
  String city(String k) => _m['city'][k] as String;
  List<List> get kinds => (_m['kinds'] as List).cast<List>();
  String? tajweed(String k) => _m['tj'][k] as String?;
  String _t(String en, String kk, String ru) => switch (lang) { 'kk' => kk, 'ru' => ru, _ => en };
  static int _plural(int n) => n % 10 == 1 && n % 100 != 11 ? 0 : n % 10 > 1 && n % 10 < 5 && (n % 100 < 10 || n % 100 > 20) ? 1 : 2;
  static String _times(int n) => '$n ${const ['раз', 'раза', 'раз'][_plural(n)]}';

  String hints(int n) => _t('$n tajweed ${n == 1 ? 'hint' : 'hints'}: tap a blue word.', 'Тәжуид ескертпелері: $n. Көк сөзді басыңыз.', 'Подсказки по таджвиду: $n. Нажмите на голубое слово.');
  String pair(String x) => _t('Letters that sound alike: $x.', 'Ұқсас әріптер: $x.', 'Похожие буквы: $x.');
  String from(int v) => _t('Tap the microphone and go on from verse $v.', 'Микрофонды басып, $v-аяттан жалғастырыңыз.', 'Нажмите на микрофон и продолжайте с аята $v.');
  String big(int n) {
    final p = n > 0 ? ', $n%' : '';
    return _t('The voice check is loading$p. Your voice stays on this device.', 'Дауыспен тексеру жүктелуде$p. Дауысыңыз осы құрылғыда қалады.', 'Проверка голосом загружается$p. Ваш голос остаётся на этом устройстве.');
  }

  String get(int n) => _t('Downloading… $n%', 'Жүктелуде… $n%', 'Загрузка… $n%');
  String builds(String x) => _t('builds on $x', '$x негізінде', 'опирается на $x');
  String tested(int a, int n) => _t('You knew $a of $n.', '$n аяттың $a есіңізде.', 'Вы вспомнили $a из $n.');
  String nOf(int a, int n) => _t('$a of $n', '$a / $n', '$a из $n');
  String at(int v, int n) => v > 0 ? _t('Verse $v of $n', 'Аят $v/$n', 'Аят $v из $n') : _t('Opening · $n verses', 'Басталуы · $n аят', 'Начало · ${count(n)}');
  String atPart(int v, int p, int a, int b) {
    final s = a == b ? '$a' : '$a–$b';
    return _t('${v > 0 ? 'Verse $v' : 'Opening'} · part $p, ${span(a, b)}', '${v > 0 ? 'Аят $v' : 'Басталуы'} · $p-бөлік ($s)', '${v > 0 ? 'Аят $v' : 'Начало'} · часть $p ($s)');
  }

  String atSec(int i, int n) => _t('section $i of $n', 'бөлім $i/$n', 'раздел $i из $n');
  String span(int a, int b) => a == b ? _t('verse $a', '$a-аят', 'аят $a') : _t('verses $a–$b', '$a–$b-аяттар', 'аяты $a–$b');
  String count(int n) => _t('$n verses', '$n аят', '$n ${const ['аят', 'аята', 'аятов'][_plural(n)]}');
  String sec(int i) => _t('Section $i', '$i-бөлім', 'Раздел $i');
  String more(String x) => _t('Sections and verses of $x', 'Бөлімдері мен аяттары: $x', 'Разделы и аяты: $x');
  String slide(int i, int n) => _t('Part $i of $n', 'Бөлік $i/$n', 'Часть $i из $n');
  String of(int i, int n) => n > 0 ? _t('$i of $n', '$i/$n', '$i из $n') : _t('always', 'тоқтаусыз', 'без конца');
  String range(String x) => _t('Repeat a range in $x', '$x сүресіндегі аралықты қайталау', 'Повторять отрывок суры «$x»');
  String song(String x, int v) => v > 0 ? _t('$x, verse $v', '$x, $v-аят', '$x, аят $v') : x;
  String will(int a, int b, int n) => switch (lang) {
        'kk' => span(a, b) + (n > 0 ? ' $n рет оқылады, содан кейін тізім жалғасады.' : ' осы аралықтан шыққанша қайталана береді.'),
        'ru' => a == b
            ? 'Аят $a${n > 0 ? ' прозвучит ${_times(n)}, затем чтение пойдёт дальше.' : ' будет повторяться, пока вы не перейдёте к другому.'}'
            : 'Аяты $a–$b${n > 0 ? ' прозвучат ${_times(n)}, затем чтение пойдёт дальше.' : ' будут повторяться, пока вы не выйдете за пределы отрывка.'}',
        _ => '${a == b ? 'Verse $a' : 'Verses $a to $b'} will play ${n > 0 ? '$n times, then the playlist goes on.' : 'until you move out of the range.'}',
      };
}
