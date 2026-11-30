
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/data/auth_api.dart';

class SessionStore {
  SessionStore._();

  static final instance = SessionStore._();

  final FlutterSecureStorage _storage =
      const FlutterSecureStorage();

  static const _key = 'careerly_session';

  Future<void> save(AuthSession session) {
    return _storage.write(
      key: _key,
      value: jsonEncode(session.toJson()),
    );
  }

  Future<AuthSession?> load() async {
    final raw = await _storage.read(key: _key);

    if (raw == null || raw.isEmpty) return null;

    try {
      final value = jsonDecode(raw);

      if (value is! Map<String, dynamic>) {
        return null;
      }

      return AuthSession.fromJson(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() {
    return _storage.delete(key: _key);
  }
}
