import 'dart:convert';
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  LocalStorageService._();

  static final LocalStorageService instance = LocalStorageService._();

  late SharedPreferences _preferences;
  bool _initialized = false;
  Future<void> _updateQueue = Future<void>.value();

  Future<void> initialize() async {
    if (_initialized) return;

    _preferences = await SharedPreferences.getInstance();
    _initialized = true;
  }

  Future<void> saveData(
    String key,
    List<Map<String, dynamic>> data,
  ) async {
    _checkInitialized();

    final jsonData = jsonEncode(data);
    await _preferences.setString(key, jsonData);
  }

  Future<T> updateData<T>(
    String key,
    T Function(List<Map<String, dynamic>> current) transform,
  ) async {
    _checkInitialized();
    final previous = _updateQueue;
    final completer = Completer<void>();
    _updateQueue = completer.future;
    await previous;
    try {
      final current = getData(key);
      final result = transform(current);
      await saveData(key, current);
      return result;
    } finally {
      completer.complete();
    }
  }

  List<Map<String, dynamic>> getData(String key) {
    _checkInitialized();

    final jsonData = _preferences.getString(key);

    if (jsonData == null) return [];

    try {
      final decoded = jsonDecode(jsonData) as List;

      return decoded.map((item) => Map<String, dynamic>.from(item)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> removeData(String key) async {
    _checkInitialized();
    await _preferences.remove(key);
  }

  Future<void> clearAll() async {
    _checkInitialized();
    await _preferences.clear();
  }

  void _checkInitialized() {
    if (!_initialized) {
      throw StateError(
        'LocalStorageService has not been initialized.',
      );
    }
  }
}
