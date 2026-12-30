import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What is kept on this device. Each value is JSON under the same name as on the website.
class Store {
  Store(this._p);
  final SharedPreferences _p;
  static Future<Store> open() async => Store(await SharedPreferences.getInstance());
  dynamic get(String k, [dynamic otherwise]) {
    try {
      final s = _p.getString('playlist.$k');
      return s == null ? otherwise : jsonDecode(s) ?? otherwise;
    } catch (_) {
      return otherwise;
    }
  }

  void set(String k, dynamic v) => _p.setString('playlist.$k', jsonEncode(v));
}
