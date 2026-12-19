import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PinService {
  static const _s = FlutterSecureStorage();
  static String _hash(String pin) =>
      sha256.convert(utf8.encode('calcvault_salt$pin')).toString();

  static Future<bool> hasPin() async => (await _s.read(key: 'pin')) != null;
  static Future<void> setPin(String pin) =>
      _s.write(key: 'pin', value: _hash(pin));
  static Future<bool> check(String pin) async =>
      (await _s.read(key: 'pin')) == _hash(pin);
}
