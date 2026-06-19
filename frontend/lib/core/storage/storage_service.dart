import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'cached_user';

  /// Save JWT auth token to local storage
  Future<bool> saveToken(String token) async {
    return await _prefs.setString(_tokenKey, token);
  }

  /// Retrieve JWT auth token from local storage
  String? getToken() {
    return _prefs.getString(_tokenKey);
  }

  /// Remove JWT auth token from local storage
  Future<bool> clearToken() async {
    return await _prefs.remove(_tokenKey);
  }

  /// Save arbitrary string content (like JSON representation of a user)
  Future<bool> saveString(String key, String value) async {
    return await _prefs.setString(key, value);
  }

  /// Read arbitrary string from local storage
  String? getString(String key) {
    return _prefs.getString(key);
  }

  /// Clear all cached data (useful for full logout resets)
  Future<bool> clearAll() async {
    return await _prefs.clear();
  }
}
