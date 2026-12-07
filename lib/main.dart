
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_options.dart';

import 'screens/login_screen.dart';
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_dashboard.dart';

import 'screens/auth_gate.dart';

// SERVER CONNECTION SCREEN
import 'screens/server_connection_screen.dart';

// THEME IMPORTS
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // INITIALIZE FIREBASE
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // DEVICE-BASED AUTHENTICATION PERSISTENCE
  if (kIsWeb) {
    final bool isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;

    await FirebaseAuth.instance.setPersistence(
      isMobile
          ? Persistence.LOCAL
          : Persistence.SESSION,
    );
  }

  // LOAD SAVED THEME
  await ThemeController.loadTheme();

  // LISTEN FOR FOREGROUND FCM MESSAGES
  FirebaseMessaging.onMessage.listen(
        (RemoteMessage message) {
      debugPrint(
        'Acadease FCM message received: '
            '${message.data['type'] ?? 'unknown'}',
      );
    },
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.themeMode,

      builder: (context, currentTheme, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,

          title: 'Acadease',

          // GLOBAL APP THEMES
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: currentTheme,

          // DEFAULT ROUTE
          initialRoute: '/',

          routes: {
            // STUDENT SERVER CONNECTION
            '/': (context) =>
            const ServerConnectionScreen(
              child: AuthGate(),
            ),

            // ADMIN LOGIN SERVER CONNECTION
            '/admin/login': (context) =>
            const ServerConnectionScreen(
              isAdmin: true,
              child: AdminLoginScreen(),
            ),

            // ADMIN DASHBOARD SERVER CONNECTION
            '/admin/dashboard': (context) =>
            const ServerConnectionScreen(
              isAdmin: true,
              child: AdminDashboard(),
            ),
          },

          // UNKNOWN ROUTES RETURN TO STUDENT LOGIN
          onUnknownRoute: (settings) {
            return MaterialPageRoute(
              builder: (context) =>
              const ServerConnectionScreen(
                child: LoginScreen(),
              ),
            );
          },
        );
      },
    );
  }
}
