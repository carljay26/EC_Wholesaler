import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'org_firestore_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Keep minimal background handler. Data processing can be added later.
}

class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  static const String _channelId = 'ec_wholesale_general';
  static const String _channelName = 'EC Wholesale Notifications';
  static const String _channelDesc = 'Orders, inventory, and barber updates';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _notificationsEnabled = true;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<String>? _tokenRefreshSub;
  String? _latestToken;
  String? _latestOrgId;
  String? _latestUserId;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
    } catch (_) {
      // Web can throw when firebase messaging service worker is not set up.
    }

    _onMessageSub = FirebaseMessaging.onMessage.listen(_showForeground);

    _tokenRefreshSub = _messaging.onTokenRefresh.listen((token) async {
      _latestToken = token;
      if (_latestOrgId != null && _latestUserId != null) {
        await OrgFirestoreService.instance.saveFcmToken(
          orgId: _latestOrgId!,
          uid: _latestUserId!,
          token: token,
        );
      }
    });

    if (kDebugMode) {
      try {
        final t = await _messaging.getToken();
        if (t != null) {
          debugPrint('FCM token: $t');
        }
      } catch (_) {
        // Ignore token errors in debug when web push isn't configured yet.
      }
    }
  }

  Future<void> syncTokenForUser({
    required String orgId,
    required String uid,
  }) async {
    if (!_notificationsEnabled) return;
    _latestOrgId = orgId;
    _latestUserId = uid;
    String? token;
    try {
      token = await _messaging.getToken();
    } catch (_) {
      return;
    }
    if (token == null || token.isEmpty) return;
    _latestToken = token;
    await OrgFirestoreService.instance.saveFcmToken(
      orgId: orgId,
      uid: uid,
      token: token,
    );
  }

  Future<void> clearUserToken() async {
    final token = _latestToken;
    final orgId = _latestOrgId;
    final uid = _latestUserId;
    if (token != null && orgId != null && uid != null) {
      await OrgFirestoreService.instance.deleteFcmToken(
        orgId: orgId,
        uid: uid,
        token: token,
      );
    }
    try {
      await _messaging.deleteToken();
    } catch (_) {
      // Ignore runtime/platform token deletion issues.
    }
    _latestToken = null;
    _latestOrgId = null;
    _latestUserId = null;
  }

  Future<void> setNotificationsEnabled({
    required bool enabled,
    String? orgId,
    String? uid,
  }) async {
    _notificationsEnabled = enabled;
    if (!enabled) {
      await clearUserToken();
      return;
    }
    if (orgId != null && uid != null) {
      await syncTokenForUser(orgId: orgId, uid: uid);
    }
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _tokenRefreshSub?.cancel();
    _onMessageSub = null;
    _tokenRefreshSub = null;
  }

  Future<void> showLocalMessage({
    required String title,
    required String body,
  }) async {
    if (!_notificationsEnabled) return;
    try {
      await _local.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      // Ignore when local notifications are not supported on runtime.
    }
  }

  Future<void> _showForeground(RemoteMessage message) async {
    if (!_notificationsEnabled) return;
    final notif = message.notification;
    if (notif == null) return;
    await _local.show(
      notif.hashCode,
      notif.title,
      notif.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
