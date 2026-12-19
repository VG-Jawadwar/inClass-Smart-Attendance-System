import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment loader powered by `flutter_dotenv` with `--dart-define` override support.
class EnvConfig {
  static bool _loaded = false;

  /// Loads `.env` at startup before `runApp()` and before any service initializes.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      await dotenv.load(fileName: '.env');
      debugPrint(
        '[EnvConfig] Loaded ${dotenv.env.length} environment variables from .env',
      );
    } catch (e) {
      debugPrint(
        '[EnvConfig] .env asset not loaded ($e); falling back to --dart-define.',
      );
    }
  }

  /// Resolves a variable: prefers compile-time `--dart-define`, then `dotenv.env`.
  static String get(String key, {String dartDefine = ''}) {
    if (dartDefine.isNotEmpty) return dartDefine;
    if (!dotenv.isInitialized) return '';
    return dotenv.env[key] ?? '';
  }
}
