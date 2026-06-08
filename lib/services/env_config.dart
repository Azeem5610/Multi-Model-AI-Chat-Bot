import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;

class EnvConfig {
  EnvConfig._();

  static final Map<String, String> _values = <String, String>{};

  static Future<void> load({String fileName = '.env'}) async {
    try {
      final contents = await rootBundle.loadString(fileName);
      _values
        ..clear()
        ..addAll(_parse(contents));
    } on FlutterError {
      _values.clear();
    }
  }

  static String get(String key, {String defaultValue = ''}) {
    return _values[key] ?? defaultValue;
  }

  static String require(String key) {
    final value = get(key);
    if (value.isEmpty) {
      throw StateError('Missing required environment variable: $key');
    }
    return value;
  }

  static Map<String, String> _parse(String contents) {
    final values = <String, String>{};
    final lines = contents.split(RegExp(r'\r?\n'));

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) {
        continue;
      }

      final separatorIndex = line.indexOf('=');
      if (separatorIndex == -1) {
        continue;
      }

      final key = line.substring(0, separatorIndex).trim();
      var value = line.substring(separatorIndex + 1).trim();

      if ((value.startsWith('"') && value.endsWith('"')) ||
          (value.startsWith("'") && value.endsWith("'"))) {
        value = value.substring(1, value.length - 1);
      }

      values[key] = value;
    }

    return values;
  }
}
