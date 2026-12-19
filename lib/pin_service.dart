import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PinService {
  static const _s = FlutterSecureStorage();
  static String _h(String v) =>
      sha256.convert(utf8.encode('calcvault_salt$v')).toString();
  static String _d(DateTime d) => 'dob${d.year}-${d.month}-${d.day}';

  static Future<bool> hasPin() async => (await _s.read(key: 'pin')) != null;
  static Future<void> setPin(String pin) =>
      _s.write(key: 'pin', value: _h(pin));
  static Future<bool> check(String pin) async =>
      (await _s.read(key: 'pin')) == _h(pin);

  static Future<void> setDob(DateTime d) =>
      _s.write(key: 'dob', value: _h(_d(d)));
  static Future<bool> checkDob(DateTime d) async {
    final v = await _s.read(key: 'dob');
    return v != null && v == _h(_d(d));
  }
}
