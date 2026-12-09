import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../services/api_service.dart';

/// Stores a read receipt for each appointment, separately for each admin.
class AdminAppointmentTracker {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Admin is not signed in.');
    return uid;
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> viewsStream() {
    return _db
        .collection('admin_appointment_views')
        .where('admin_uid', isEqualTo: _uid)
        .snapshots();
  }

  static Set<String> viewedIds(
      QuerySnapshot<Map<String, dynamic>> snapshot,
      ) {
    return snapshot.docs
        .map((doc) => doc.data()['appointment_id'])
        .whereType<String>()
        .toSet();
  }

  static Future<void> markViewed(String appointmentId) async {
    final uid = _uid;
    await _db
        .collection('admin_appointment_views')
        .doc('${uid}_$appointmentId')
        .set({
      'admin_uid': uid,
      'appointment_id': appointmentId,
      'viewed_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<List<Map<String, dynamic>>> loadAppointments() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Admin is not signed in.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Missing admin authentication token.');
    }
    final response = await http.get(
      Uri.parse('${ApiService.baseUrl}/appointments'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw StateError('Could not load appointments (HTTP ${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map && decoded['appointments'] is List) {
      items = decoded['appointments'] as List;
    } else {
      throw const FormatException('Unexpected appointments response.');
    }
    return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
}

/// Shows a dot on the admin Appointments sidebar item if there are unviewed bookings.
class AdminAppointmentDot extends StatefulWidget {
  const AdminAppointmentDot({super.key});

  @override
  State<AdminAppointmentDot> createState() => _AdminAppointmentDotState();
}

class _AdminAppointmentDotState extends State<AdminAppointmentDot> {
  Timer? _timer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  List<Map<String, dynamic>> _appointments = [];
  Set<String> _viewed = {};
  bool _appointmentsLoaded = false;
  bool _viewsLoaded = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _subscription = AdminAppointmentTracker.viewsStream().listen(
          (snapshot) {
        if (!mounted) return;
        setState(() {
          _viewed = AdminAppointmentTracker.viewedIds(snapshot);
          _viewsLoaded = true;
        });
      },
      onError: (Object error) {
        debugPrint('Admin appointment dot reads error: $error');

        if (!mounted) return;

        setState(() {
          _viewsLoaded = true;
        });
      },
    );
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final appointments = await AdminAppointmentTracker.loadAppointments();
      if (!mounted) return;
      setState(() {
        _appointments = appointments;
        _appointmentsLoaded = true;
      });
    } catch (error) {
      debugPrint('Admin appointment dot fetch error: $error');
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_appointmentsLoaded || !_viewsLoaded) {
      return const SizedBox.shrink();
    }
    final hasNew = _appointments.any((appointment) {
      final id = appointment['appointment_id']?.toString() ?? '';
      return id.isNotEmpty && !_viewed.contains(id);
    });
    if (!hasNew) return const SizedBox.shrink();
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: Colors.red,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1),
      ),
    );
  }
}
