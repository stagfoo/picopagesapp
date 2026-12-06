import 'package:flutter/services.dart';

/// Something another app handed to PicoPages: a page file (copied into the
/// app's cache by MainActivity) or a block of shared HTML text.
class IncomingItem {
  final String? path;
  final String? name;
  final String? text;
  final String? error;

  const IncomingItem({this.path, this.name, this.text, this.error});

  factory IncomingItem.fromMap(Map<dynamic, dynamic> map) => IncomingItem(
        path: map['path'] as String?,
        name: map['name'] as String?,
        text: map['text'] as String?,
        error: map['error'] as String?,
      );
}

/// Dart side of the "picopages/incoming" channel (see MainActivity.kt).
class IncomingShareService {
  static const _channel = MethodChannel('picopages/incoming');

  /// Starts listening. [onItem] gets the item the app was launched with (if
  /// any) and every one that arrives while it's running.
  static Future<void> listen(void Function(IncomingItem item) onItem) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incoming' && call.arguments is Map) {
        onItem(IncomingItem.fromMap(call.arguments as Map));
      }
    });
    try {
      final initial = await _channel.invokeMethod<Map<dynamic, dynamic>>('takeInitial');
      if (initial != null) onItem(IncomingItem.fromMap(initial));
    } on MissingPluginException {
      // Not on Android (tests, desktop): nothing can be shared in.
    }
  }

  static void stop() => _channel.setMethodCallHandler(null);
}
