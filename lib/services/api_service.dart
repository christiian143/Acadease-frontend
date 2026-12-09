import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  static String get baseUrl {
    const productionUrl =
        'https://acadease-backend.onrender.com';

    const customUrl =
    String.fromEnvironment('API_BASE_URL');

    if (customUrl.isNotEmpty) {
      return customUrl;
    }

    return productionUrl;
  }
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // ==========================================
  // SERVER CONNECTION CHECK
  // ==========================================

  static Future<bool> checkServerConnection() async {
    final client = http.Client();

    try {
      final response = await client.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(const Duration(seconds: 120));

      if (response.statusCode != 200) {
        return false;
      }

      final data = jsonDecode(response.body);

      return data is Map<String, dynamic> &&
          data['status'] == 'ok' &&
          data['service'] == 'Acadease API';
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  // ==========================================
  // LOGIN STATUS
  // ==========================================

  static bool get isLoggedIn => _auth.currentUser != null;

  // ==========================================
  // STUDENT LOGIN
  // ==========================================

  static Future<Map<String, dynamic>> loginStudent({
    required String studentId,
    required String password,
  }) async {
    try {
      // Clear any previous Firebase session.
      await _auth.signOut();

      // STEP 1: Authenticate Student ID and password
      // through the FastAPI backend.

      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'student_id': studentId,
          'password': password,
        }),
      );

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200) {
        return {
          'success': false,
          'message': decoded is Map
              ? (decoded['detail']?.toString() ?? 'Login failed')
              : 'Login failed',
        };
      }

      if (decoded is! Map<String, dynamic>) {
        return {
          'success': false,
          'message': 'Invalid login response.',
        };
      }

      final email = decoded['email'];
      final backendUid = decoded['uid'];

      if (email is! String ||
          email.isEmpty ||
          backendUid is! String ||
          backendUid.isEmpty) {
        return {
          'success': false,
          'message':
          'Login response is missing Firebase account information.',
        };
      }

      // STEP 2: Sign in to Flutter Firebase Authentication
      // using the SAME Firebase account.

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        await _auth.signOut();

        return {
          'success': false,
          'message': 'Firebase login failed.',
        };
      }

      // STEP 3: Confirm Flutter and FastAPI
      // authenticated the same student.

      if (firebaseUser.uid != backendUid) {
        await _auth.signOut();

        debugPrint(
          'AUTH ERROR: Backend and Flutter UIDs do not match.',
        );

        return {
          'success': false,
          'message':
          'Account verification failed. Please log in again.',
        };
      }

      // STEP 4: Get a Firebase ID token.

      final token = await firebaseUser.getIdToken();

      if (token == null || token.isEmpty) {
        await _auth.signOut();

        return {
          'success': false,
          'message':
          'Unable to obtain Firebase authentication token.',
        };
      }

      debugPrint(
        'LOGIN SUCCESS: Flutter and FastAPI UIDs match.',
      );

      return {
        'success': true,
        'data': decoded,
      };
    } on FirebaseAuthException catch (error) {
      await _auth.signOut();

      debugPrint(
        'Firebase login error: ${error.code}',
      );

      return {
        'success': false,
        'message':
        'Firebase authentication failed. Please try again.',
      };
    } catch (error) {
      await _auth.signOut();

      debugPrint('Student login error: $error');

      return {
        'success': false,
        'message':
        'Unable to complete login. Please try again.',
      };
    }
  }

  // ==========================================
  // AUTHENTICATION HEADERS
  // ==========================================

  static Future<Map<String, String>> _getAuthHeaders() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception(
        'You are not logged in. Please log in again.',
      );
    }

    // Firebase automatically refreshes expired
    // ID tokens when necessary.

    final idToken = await user.getIdToken();

    if (idToken == null || idToken.isEmpty) {
      throw Exception(
        'Unable to authenticate. Please log in again.',
      );
    }

    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $idToken',
    };
  }

  // ==========================================
  // GET DISABLED DATES
  // ==========================================

  static Future<List<Map<String, dynamic>>>
  getDisabledDates() async {

    final response = await http.get(
      Uri.parse('$baseUrl/admin/disabled-dates'),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 15));

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final dates = data['disabled_dates'] as List;

      return dates.map((item) {
        return Map<String, dynamic>.from(item);
      }).toList();
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ??
          'Unable to load disabled dates.')
          : 'Unable to load disabled dates.',
    );
  }

  // ==========================================
  // CHECK APPOINTMENT AVAILABILITY
  // ==========================================

  static Future<Map<String, dynamic>>
  getAppointmentAvailability({
    required String appointmentDate,
  }) async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/appointments/availability',
      ).replace(
        queryParameters: {
          'appointment_date': appointmentDate,
        },
      ),
      headers: await _getAuthHeaders(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ??
          'Failed to load available slots')
          : 'Failed to load available slots',
    );
  }

  // ==========================================
  // CREATE APPOINTMENT
  // ==========================================

  static Future<Map<String, dynamic>> createAppointment({
    required String requestType,
    required String requestDate,
    required String requestTime,
    String remarks = '',
    String purposeOfRequest = '',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/appointments'),
      headers: await _getAuthHeaders(),
      body: jsonEncode({
        'student_requestType': requestType,
        'student_requestDate': requestDate,
        'student_requestTime': requestTime,
        'remarks': remarks,
        'purpose_of_request': purposeOfRequest,
        'additional_instructions': remarks,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ??
          'Failed to book appointment')
          : 'Failed to book appointment',
    );
  }

  // ==========================================
  // MY APPOINTMENTS
  // ==========================================

  static Future<List<dynamic>> getMyAppointments() async {
    final response = await http.get(
      Uri.parse('$baseUrl/appointments/my'),
      headers: await _getAuthHeaders(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<dynamic>.from(
        data['appointments'] ?? [],
      );
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ??
          'Failed to load appointments')
          : 'Failed to load appointments',
    );
  }

  // ==========================================
  // CANCEL APPOINTMENT
  // ==========================================

  static Future<Map<String, dynamic>> cancelAppointment({
    required String appointmentId,
  }) async {
    final response = await http.patch(
      Uri.parse(
        '$baseUrl/appointments/'
            '${Uri.encodeComponent(appointmentId)}/cancel',
      ),
      headers: await _getAuthHeaders(),
      body: jsonEncode({}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ??
          'Failed to cancel appointment')
          : 'Failed to cancel appointment',
    );
  }

  // ==========================================
  // RESTORE LOGIN SESSION
  // ==========================================

  static Future<Map<String, dynamic>> restoreSession() async {
    final user = _auth.currentUser;

    if (user == null) {
      return {
        'success': false,
        'message': 'No active session',
      };
    }

    try {
      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        return {
          'success': false,
          'message': 'Missing authentication token',
        };
      }

      final response = await http.get(
        Uri.parse('$baseUrl/auth/session'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        return {
          'success': true,
          'data': Map<String, dynamic>.from(data),
        };
      }

      if (response.statusCode == 401 ||
          response.statusCode == 403) {
        await _auth.signOut();
      }

      return {
        'success': false,
        'message': 'Unable to restore session',
      };
    } catch (error) {
      debugPrint('Session restoration error: $error');

      return {
        'success': false,
        'message': 'Unable to connect to the server',
      };
    }
  }

  // ==========================================
  // UPDATE STUDENT AVATAR
  // ==========================================

  static Future<Map<String, dynamic>> updateAvatar({
    required String avatarId,
  }) async {
    if (avatarId.isNotEmpty &&
        !RegExp(r'^(male|female)_0[1-5]$').hasMatch(avatarId)) {
      throw Exception('Invalid avatar selection.');
    }

    final response = await http.patch(
      Uri.parse('$baseUrl/auth/avatar'),
      headers: await _getAuthHeaders(),
      body: jsonEncode({
        'avatar_id': avatarId,
      }),
    ).timeout(const Duration(seconds: 30));

    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw Exception('Unable to update avatar. Please try again.');
    }

    if (response.statusCode == 200 &&
        data is Map<String, dynamic> &&
        data['avatar_id'] == avatarId) {
      return data;
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ?? 'Unable to update avatar.')
          : 'Unable to update avatar.',
    );
  }

  // ==========================================
  // REMOVE STUDENT AVATAR
  // ==========================================

  static Future<Map<String, dynamic>> removeAvatar() async {
    return updateAvatar(avatarId: '');
  }

  // ==========================================
  // ADMIN LOGIN ACTIVITY
  // ==========================================

  static Future<void> recordAdminLogin() async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/admin/log-login'),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to record admin login activity.',
      );
    }

    debugPrint(
      'ADMIN ACTIVITY: Login recorded successfully.',
    );
  }

  // ==========================================
  // ADMIN MANAGEMENT RESPONSE HANDLER
  // ==========================================

  static Map<String, dynamic> _handleAdminResponse(
      http.Response response,
      String fallbackMessage,
      ) {
    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw Exception(fallbackMessage);
    }

    if (response.statusCode == 200 &&
        data is Map<String, dynamic>) {
      return data;
    }

    throw Exception(
      data is Map
          ? (data['detail']?.toString() ?? fallbackMessage)
          : fallbackMessage,
    );
  }

  // ==========================================
  // GET ADMIN ACCOUNTS
  // ==========================================

  static Future<Map<String, dynamic>>
  getAdminAccounts() async {
    final response = await http.get(
      Uri.parse('$baseUrl/admin/accounts'),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 30));

    return _handleAdminResponse(
      response,
      'Unable to retrieve administrator accounts.',
    );
  }

  // ==========================================
  // GET ADMIN ACTIVITY LOGS
  // ==========================================

  static Future<List<dynamic>> getAdminActivityLogs({
    int limit = 100,
  }) async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/admin/activity-logs',
      ).replace(
        queryParameters: {
          'limit': limit.toString(),
        },
      ),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 30));

    final data = _handleAdminResponse(
      response,
      'Unable to retrieve activity logs.',
    );

    return List<dynamic>.from(
      data['activities'] ?? [],
    );
  }

  // ==========================================
  // DEACTIVATE ADMIN ACCOUNT
  // ==========================================

  static Future<Map<String, dynamic>> deactivateAdmin({
    required String uid,
  }) async {
    final response = await http.patch(
      Uri.parse(
        '$baseUrl/admin/accounts/'
            '${Uri.encodeComponent(uid)}/deactivate',
      ),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 30));

    return _handleAdminResponse(
      response,
      'Unable to deactivate administrator.',
    );
  }

  // ==========================================
  // REACTIVATE ADMIN ACCOUNT
  // ==========================================

  static Future<Map<String, dynamic>> reactivateAdmin({
    required String uid,
  }) async {
    final response = await http.patch(
      Uri.parse(
        '$baseUrl/admin/accounts/'
            '${Uri.encodeComponent(uid)}/reactivate',
      ),
      headers: await _getAuthHeaders(),
    ).timeout(const Duration(seconds: 30));

    return _handleAdminResponse(
      response,
      'Unable to reactivate administrator.',
    );
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  static Future<void> logout() async {
    await _auth.signOut();
  }
}
