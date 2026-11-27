
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/api_service.dart';
import 'login_screen.dart';
import 'home_dashboard.dart';
import 'admin/admin_dashboard.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<Map<String, dynamic>> sessionFuture;

  @override
  void initState() {
    super.initState();
    sessionFuture = _checkSession();
  }

  Future<Map<String, dynamic>> _checkSession() async {
    if (FirebaseAuth.instance.currentUser == null) {
      return {'success': false, 'message': 'No active session'};
    }

    return ApiService.restoreSession();
  }

  void _retry() {
    setState(() {
      sessionFuture = _checkSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return _errorScreen();
        }

        final result = snapshot.data ?? {};
        if (result['success'] != true) {
          if (FirebaseAuth.instance.currentUser != null) {
            return _errorScreen();
          }
          return const LoginScreen();
        }

        final data = Map<String, dynamic>.from(
          result['data'] as Map,
        );

        if (data['role'] == 'admin') {
          return const AdminDashboard();
        }

        if (data['role'] == 'student') {
          return HomeDashboard(
            studentId: data['student_id']?.toString() ?? '',
            studentName: data['student_name']?.toString() ?? '',
            studentCourse: data['student_course']?.toString() ?? '',
            studentYear: data['student_year']?.toString() ?? '',
          );
        }

        return _errorScreen();
      },
    );
  }

  Widget _errorScreen() {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to verify your session.'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _retry,
              child: const Text('Try Again'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                _retry();
              },
              child: const Text('Return to Login'),
            ),
          ],
        ),
      ),
    );
  }
}
