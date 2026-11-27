
import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class FcmService {
  static final FirebaseMessaging _messaging =
      FirebaseMessaging.instance;

  // Firebase Web Push public VAPID key.
  static const String vapidKey =
      'BG6wlKE3VNjnZKF3YjMq9jBrBJK0faCznXkRu0P6vToK-oR_3Ca9SfvkZBoOBcHJJNj-O7jFSY-v-Fny70RnfRw';

  // FastAPI backend URL.
  // This works when Flutter and FastAPI run on the same computer.
  static const String apiBaseUrl = 'http://127.0.0.1:8000';

  static Future<String?> enableNotifications() async {
    StreamSubscription<String>? subscription;

    try {
      // Step 1: Check Firebase Authentication.
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        debugPrint('FCM error: No student is logged in.');
        return null;
      }

      // Step 2: Listen for the FCM token.
      final tokenCompleter = Completer<String>();

      subscription = _messaging.onRegistered.listen((token) {
        if (!tokenCompleter.isCompleted) {
          tokenCompleter.complete(token);
        }
      });

      // Step 3: Register Firebase Cloud Messaging.
      await _messaging.register(
        vapidKey: kIsWeb ? vapidKey : null,
        serviceWorkerScriptPath:
        kIsWeb ? '/firebase-messaging-sw.js' : null,
      );

      final token = await tokenCompleter.future.timeout(
        const Duration(seconds: 15),
      );

      if (token.isEmpty) {
        debugPrint('FCM returned an empty token.');
        return null;
      }

      debugPrint('FCM token generated successfully.');

      // Step 4: Get Firebase Authentication ID token.
      final idToken = await user.getIdToken();

      if (idToken == null || idToken.isEmpty) {
        debugPrint('Unable to retrieve Firebase ID token.');
        return null;
      }

      // Step 5: Send FCM token to FastAPI.
      final response = await http
          .post(
        Uri.parse('$apiBaseUrl/fcm/register'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'token': token,
        }),
      )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        debugPrint(
          'FCM backend registration failed: '
              '${response.statusCode} ${response.body}',
        );
        return null;
      }

      debugPrint('FCM token saved successfully through FastAPI.');

      return token;
    } on FirebaseException catch (error) {
      debugPrint(
        'Firebase Messaging error: '
            '${error.code} - ${error.message}',
      );
      return null;
    } on TimeoutException {
      debugPrint('FCM registration timed out.');
      return null;
    } catch (error) {
      debugPrint('FCM registration error: $error');
      return null;
    } finally {
      await subscription?.cancel();
    }
  }
}
