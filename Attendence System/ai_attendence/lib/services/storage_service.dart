import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class StorageService {
  static const String _userKey = "logged_in_user";
  static const String _sessionKey = "is_logged_in";

  /// Persists user model to SharedPreferences and marks session as active
  static Future<void> saveUser(UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = jsonEncode(user.toJson());
      await prefs.setString(_userKey, userJson);
      await prefs.setBool(_sessionKey, true);
      debugPrint('[StorageService] Successfully saved user session: ${user.name} (${user.rollNumber ?? user.id})');
    } catch (e) {
      debugPrint('[StorageService] Error saving user session: $e');
    }
  }

  /// Retrieves cached user model from SharedPreferences
  static Future<UserModel?> getUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userStr = prefs.getString(_userKey);
      if (userStr != null && userStr.isNotEmpty) {
        final Map<String, dynamic> data = jsonDecode(userStr);
        final user = UserModel.fromJson(data);
        debugPrint('[StorageService] Retrieved user session: ${user.name} (${user.rollNumber ?? user.id})');
        return user;
      }
    } catch (e) {
      debugPrint('[StorageService] Error reading user session: $e');
    }
    return null;
  }

  /// Checks if user session is marked active
  static Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_sessionKey) ?? false;
    } catch (e) {
      debugPrint('[StorageService] Error checking isLoggedIn: $e');
      return false;
    }
  }

  /// Clears session and cached user from SharedPreferences
  static Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
      await prefs.setBool(_sessionKey, false);
      debugPrint('[StorageService] Cleared user session from SharedPreferences');
    } catch (e) {
      debugPrint('[StorageService] Error clearing session: $e');
    }
  }

  static Future<void> setString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  static Future<String?> getString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  static Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
