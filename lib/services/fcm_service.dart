import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class FcmService {
  static final FirebaseMessaging _messaging =
      FirebaseMessaging.instance;

  // ==========================================
  // FIREBASE WEB PUSH VAPID KEY
  // ==========================================

  static const String vapidKey =
      'BG6wlKE3VNjnZKF3YjMq9jBrBJK0faCznXkRu0P6vToK-oR_3Ca9SfvkZBoOBcHJJNj-O7jFSY-v-Fny70RnfRw';

  // ==========================================
  // FASTAPI BACKEND URL
  // ==========================================

  static const String apiBaseUrl =
      'https://acadease-backend.onrender.com';

  static String? lastError;

  // ==========================================
  // LOCAL REGISTRATION STORAGE
  // ==========================================

  static final Map<String, String> _registeredTokens = {};

  static String _registrationKey(String uid) =>
      'acadease_fcm_registered_$uid';

  // ==========================================
  // CHECK NOTIFICATION PERMISSION
  // ==========================================

  static bool _permissionGranted(
      NotificationSettings settings,
      ) {
    return settings.authorizationStatus ==
        AuthorizationStatus.authorized ||
        settings.authorizationStatus ==
            AuthorizationStatus.provisional;
  }

  // ==========================================
  // CHECK NOTIFICATION STATUS
  // ==========================================

  static Future<bool> isNotificationsEnabled() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) return false;

      final uid = user.uid;

      final settings =
      await _messaging.getNotificationSettings();

      if (!_permissionGranted(settings)) {
        debugPrint(
          'FCM: Notification permission is not granted.',
        );

        return false;
      }

      // Check the current session first.

      String? savedToken = _registeredTokens[uid];

      // Restore the saved registration after reopening
      // or refreshing the application.

      if (savedToken == null || savedToken.isEmpty) {
        final prefs =
        await SharedPreferences.getInstance();

        await prefs.reload();

        savedToken = prefs.getString(
          _registrationKey(uid),
        );
      }

      // Ensure the account has not changed.

      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        return false;
      }

      if (savedToken == null || savedToken.isEmpty) {
        debugPrint(
          'FCM: No saved device registration found.',
        );

        return false;
      }

      // Restore the session cache.

      _registeredTokens[uid] = savedToken;

      debugPrint(
        'FCM: Saved notification registration restored.',
      );

      return true;

    } catch (error) {
      debugPrint('FCM status check failed: $error');

      return false;
    }
  }

  // ==========================================
  // ERROR HANDLER
  // ==========================================

  static String? _fail(String message) {
    lastError = message;

    debugPrint('FCM error: $message');

    return null;
  }

  // ==========================================
  // ENABLE PHONE NOTIFICATIONS
  // ==========================================

  static Future<String?> enableNotifications() async {
    lastError = null;

    String currentStep = 'Checking authentication';

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        return _fail(
          'Please sign in to enable notifications.',
        );
      }

      final uid = user.uid;

      // ==========================================
      // STEP 1: CHECK DEVICE SUPPORT
      // ==========================================

      currentStep = 'Checking notification support';

      final supported = await _messaging.isSupported();

      if (!supported) {
        return _fail(
          'Push notifications are not supported '
              'on this browser or device.',
        );
      }

      // ==========================================
      // STEP 2: REQUEST PERMISSION
      // ==========================================

      currentStep = 'Requesting notification permission';

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!_permissionGranted(settings)) {
        return _fail(
          'Notification permission was not granted. '
              'Check your device notification settings.',
        );
      }

      debugPrint(
        'FCM: Notification permission granted.',
      );

      // ==========================================
      // STEP 3: GENERATE FCM TOKEN
      // ==========================================

      currentStep = 'Generating notification token';

      // ignore: deprecated_member_use
      final token = await _messaging.getToken(
        vapidKey: kIsWeb ? vapidKey : null,
      ).timeout(
        const Duration(seconds: 30),
      );

      if (token == null || token.isEmpty) {
        return _fail(
          'Unable to generate a notification token.',
        );
      }

      debugPrint(
        'FCM: Token generated successfully.',
      );

      // ==========================================
      // STEP 4: GET AUTHENTICATION TOKEN
      // ==========================================

      currentStep = 'Getting authentication token';

      final idToken = await user.getIdToken();

      if (idToken == null || idToken.isEmpty) {
        return _fail(
          'Authentication failed. Please sign in again.',
        );
      }

      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        return _fail(
          'Registration cancelled because '
              'the account changed.',
        );
      }

      // ==========================================
      // STEP 5: REGISTER DEVICE THROUGH FASTAPI
      // ==========================================

      currentStep = 'Registering device with backend';

      debugPrint(
        'FCM: Sending registration to backend.',
      );

      final response = await http.post(
        Uri.parse('$apiBaseUrl/fcm/register'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'token': token,
        }),
      ).timeout(
        const Duration(seconds: 90),
      );

      if (response.statusCode != 200) {
        return _fail(
          'Backend registration failed '
              '(HTTP ${response.statusCode}).',
        );
      }

      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        return _fail(
          'Registration interrupted because '
              'the account changed.',
        );
      }

      // ==========================================
      // STEP 6: SAVE SUCCESSFUL REGISTRATION
      // ==========================================

      currentStep = 'Saving device registration status';

      // Keep the registration available when switching
      // between screens during the current session.

      _registeredTokens[uid] = token;

      // Persist the registration when the application
      // is closed, reopened or refreshed.

      try {
        final prefs =
        await SharedPreferences.getInstance();

        final saved = await prefs.setString(
          _registrationKey(uid),
          token,
        );

        if (!saved) {
          debugPrint(
            'FCM: Unable to persist registration locally.',
          );
        } else {
          debugPrint(
            'FCM: Registration saved locally.',
          );
        }

      } catch (error) {
        debugPrint(
          'FCM: Local registration storage failed: $error',
        );
      }

      debugPrint(
        'FCM: Device registered successfully through FastAPI.',
      );

      lastError = null;

      return token;

    } on FirebaseException catch (error) {
      return _fail(
        '$currentStep failed: ${error.code}',
      );

    } on TimeoutException {
      return _fail(
        '$currentStep timed out. Please try again.',
      );

    } catch (error) {
      debugPrint('FCM exception: $error');

      return _fail(
        '$currentStep failed. Please try again.',
      );
    }
  }
}