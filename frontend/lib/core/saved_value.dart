import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// One value kept between launches.
abstract interface class SavedValue {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

/// Kept in the device's encrypted storage.
class SecureValue implements SavedValue {
  const SecureValue(this._key);

  final String _key;
  static final _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
