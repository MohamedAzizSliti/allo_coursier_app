import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'notification_api_service.dart';
import 'push_notification_service.dart';

/// Top-level handler — required by firebase_messaging for background isolates.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // System tray already shows notification payloads. Nothing else to do here.
}

/// Initializes Firebase Messaging when `google-services.json` is present,
/// stores the device token, and registers it with `/push-tokens`.
///
/// Uses classic FCM registration tokens (`getToken`) because the Allo Coursier
/// backend sends via FCM HTTP v1 `message.token`.
class FcmBootstrap {
  FcmBootstrap._();

  static bool _started = false;
  static StreamSubscription<String>? _tokenSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;

  /// Safe to call every launch. No-ops when Firebase is not configured.
  /// Does **not** POST `/push-tokens` until the user is signed in.
  static Future<void> start() async {
    if (_started || kIsWeb) return;
    if (!(Platform.isAndroid || Platform.isIOS)) return;

    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('[fcm] Firebase.initializeApp skipped: $e');
      return;
    }

    _started = true;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Ensure local channel exists before any foreground FCM arrives.
    await PushNotificationService().initialize();

    _foregroundSub?.cancel();
    _foregroundSub = FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      final title = notification?.title ?? message.data['title']?.toString() ?? '';
      final body = notification?.body ?? message.data['body']?.toString() ?? '';
      if (title.isEmpty && body.isEmpty) return;
      await PushNotificationService().showLocalNotification(
        title: title.isEmpty ? 'Allo Coursier' : title,
        body: body,
        id: message.messageId?.hashCode ?? title.hashCode,
      );
    });

    _tokenSub?.cancel();
    // ignore: deprecated_member_use
    _tokenSub = messaging.onTokenRefresh.listen((token) {
      PushTokenHolder.token = token;
      unawaited(registerIfPossible());
    });

    try {
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        PushTokenHolder.token = token;
        debugPrint('[fcm] token ready len=${token.length}');
      }
    } catch (e) {
      debugPrint('[fcm] getToken failed: $e');
    }

    // Only hit the API when we already have a bearer token (cold restore).
    final access = await AlloApi.instance.getAccessToken();
    if (access != null && access.isNotEmpty) {
      await registerIfPossible();
    }
  }

  /// Re-register after login / session restore. Requires a stored access token.
  static Future<void> registerIfPossible() async {
    if (!_started) await start();
    if (!_started) return;
    final access = await AlloApi.instance.getAccessToken();
    if (access == null || access.isEmpty) {
      debugPrint('[fcm] skip /push-tokens — no access token');
      return;
    }

    var token = PushTokenHolder.token;
    if (token == null || token.isEmpty) {
      try {
        // ignore: deprecated_member_use
        token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          PushTokenHolder.token = token;
        }
      } catch (e) {
        debugPrint('[fcm] getToken failed: $e');
        return;
      }
    }
    if (token == null || token.isEmpty) {
      debugPrint('[fcm] no device token to register');
      return;
    }

    try {
      await NotificationApiService().registerPushToken(token);
      debugPrint('[fcm] registered /push-tokens ok');
    } catch (e) {
      debugPrint('[fcm] /push-tokens failed: $e');
    }
  }
}
