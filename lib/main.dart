import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/providers.dart';
import 'services/auth_action_link_service.dart';
import 'utils/app_theme.dart';
import 'services/push_notification_service.dart';
import 'views/auth/welcome_screen.dart';
import 'views/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  try {
    await PushNotificationService.instance.initialize();
  } catch (e) {
    // Allow app startup even when web push/service worker isn't configured.
    debugPrint('Push notification init skipped: $e');
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final auth = AuthProvider();
  await auth.bootstrapSession();
  if (auth.isLoggedIn && auth.orgId != null && auth.user != null) {
    try {
      await PushNotificationService.instance.setNotificationsEnabled(
        enabled: auth.user!.notificationsEnabled,
        orgId: auth.orgId!,
        uid: auth.user!.id,
      );
    } catch (e) {
      debugPrint('Notification state sync skipped: $e');
    }
  }

  // Providers must wrap the entire app (including [MaterialApp]) so every
  // route and [MaterialApp.builder] subtree can use [context.watch] /
  // [context.read]. Keep the pre-bootstrapped [AuthProvider] instance via
  // [.value] so session state is preserved.
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<InventoryProvider>(
          create: (_) => InventoryProvider(),
        ),
        ChangeNotifierProvider<OrderProvider>(
          create: (_) => OrderProvider(),
        ),
        ChangeNotifierProvider<BarbershopProvider>(
          create: (_) => BarbershopProvider(),
        ),
      ],
      child: const EcWholesalerApp(),
    ),
  );
}

class EcWholesalerApp extends StatefulWidget {
  const EcWholesalerApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  State<EcWholesalerApp> createState() => _EcWholesalerAppState();
}

class _EcWholesalerAppState extends State<EcWholesalerApp> {
  @override
  void initState() {
    super.initState();
    AuthActionLinkService.instance.initialize(EcWholesalerApp.navigatorKey);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: EcWholesalerApp.navigatorKey,
      title: 'EC Wholesaler',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const _AuthGate(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.noScaling),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.sessionLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (auth.isLoggedIn) {
      return const MainShell();
    }
    return const WelcomeScreen();
  }
}
