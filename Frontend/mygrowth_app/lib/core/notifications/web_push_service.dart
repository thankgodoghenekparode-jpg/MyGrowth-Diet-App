import 'dart:convert';

import 'web_push_platform_stub.dart'
    if (dart.library.js_interop) 'web_push_platform_web.dart'
    as platform;

/// Browser Push API bridge. Native local reminders use PhoneReminderService.
class WebPushService {
  WebPushService._();

  static final WebPushService instance = WebPushService._();

  bool get supported => platform.supported;

  /// Requests browser permission and returns the PushSubscription JSON.
  /// Call this directly from a user-initiated Save action.
  Future<Map<String, dynamic>?> subscribe(String publicKey) async {
    if (!supported || publicKey.isEmpty) return null;
    final serialized = await platform.subscribe(publicKey);
    if (serialized == null) return null;
    final value = jsonDecode(serialized);
    return value is Map<String, dynamic> ? value : null;
  }

  Future<void> unsubscribe() => platform.unsubscribe();
}
