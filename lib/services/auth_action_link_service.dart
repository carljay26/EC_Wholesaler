import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../views/auth/reset_password_screen.dart';

class AuthActionLinkService {
  AuthActionLinkService._();
  static final AuthActionLinkService instance = AuthActionLinkService._();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  String? _lastHandled;

  void initialize(GlobalKey<NavigatorState> navigatorKey) {
    // Web doesn't always expose the app_links method channel.
    // Parse the current URL directly and skip stream subscription there.
    if (kIsWeb) {
      _handle(Uri.base, navigatorKey);
      return;
    }

    _appLinks.getInitialLink().then((uri) {
      if (uri != null) _handle(uri, navigatorKey);
    }).catchError((_) {});

    try {
      _sub ??= _appLinks.uriLinkStream.listen(
        (uri) => _handle(uri, navigatorKey),
        onError: (_) {},
      );
    } on MissingPluginException {
      // Graceful fallback: deep-link listener unavailable on this runtime.
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }

  void _handle(Uri uri, GlobalKey<NavigatorState> navigatorKey) {
    // Expected either custom scheme deep link or firebase auth action URL
    // containing mode=resetPassword and oobCode.
    final mode = uri.queryParameters['mode'];
    final code = uri.queryParameters['oobCode'];
    if (mode != 'resetPassword' || code == null || code.isEmpty) return;

    final dedupe = '${uri.toString()}::$code';
    if (_lastHandled == dedupe) return;
    _lastHandled = dedupe;

    final nav = navigatorKey.currentState;
    if (nav == null) return;
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => ResetPasswordScreen(oobCode: code),
      ),
    );
  }
}
