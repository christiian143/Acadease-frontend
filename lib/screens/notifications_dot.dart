import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class NotificationDot extends StatefulWidget {
  final Widget child;
  final bool announcementsOnly;

  const NotificationDot({
    super.key,
    required this.child,
    this.announcementsOnly = false,
  });

  @override
  State<NotificationDot> createState() =>
      _NotificationDotState();
}

class _NotificationDotState extends State<NotificationDot> {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  // ==========================================
  // FIRESTORE SUBSCRIPTIONS
  // ==========================================

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _notificationsSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _readsSubscription;

  // ==========================================
  // STATE
  // ==========================================

  String? _currentUid;

  bool _hasUnread = false;
  bool _notificationsLoaded = false;
  bool _readsLoaded = false;

  int _listenerGeneration = 0;

  List<QueryDocumentSnapshot<Map<String, dynamic>>>
  _notifications = [];

  Set<String> _readIds = {};

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      _startListeners(user.uid);
    }

    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen(
              (user) {
            if (!mounted) return;

            final uid = user?.uid;

            if (uid == _currentUid) return;

            if (uid == null) {
              _stopListeners();

              setState(() {
                _currentUid = null;
                _hasUnread = false;
                _notificationsLoaded = false;
                _readsLoaded = false;
                _notifications = [];
                _readIds = {};
              });

              return;
            }

            _startListeners(uid);
          },
        );
  }

  // ==========================================
  // HANDLE WIDGET CONFIGURATION CHANGES
  // ==========================================

  @override
  void didUpdateWidget(covariant NotificationDot oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.announcementsOnly !=
        widget.announcementsOnly) {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid != null) {
        _startListeners(uid);
      }
    }
  }

  // ==========================================
  // STOP FIRESTORE LISTENERS
  // ==========================================

  void _stopListeners() {
    _listenerGeneration++;

    _notificationsSubscription?.cancel();
    _readsSubscription?.cancel();

    _notificationsSubscription = null;
    _readsSubscription = null;
  }

  // ==========================================
  // START REAL-TIME LISTENERS
  // ==========================================

  void _startListeners(String uid) {
    _stopListeners();

    if (!mounted) return;

    final generation = _listenerGeneration;

    setState(() {
      _currentUid = uid;
      _hasUnread = false;
      _notificationsLoaded = false;
      _readsLoaded = false;
      _notifications = [];
      _readIds = {};
    });

    Query<Map<String, dynamic>> query;

    // ========================================
    // SHARED ANNOUNCEMENTS
    // ========================================

    if (widget.announcementsOnly) {
      query = _db
          .collection('notifications')
          .where('recipient_type', isEqualTo: 'all')
          .where('is_active', isEqualTo: true);
    }

    // ========================================
    // PRIVATE APPOINTMENT NOTIFICATIONS
    // ========================================

    else {
      query = _db
          .collection('notifications')
          .where('recipient_uid', isEqualTo: uid)
          .where('recipient_type', isEqualTo: 'student')
          .where('is_active', isEqualTo: true)
          .where('type', isNotEqualTo: 'announcement');
    }

    // ========================================
    // LISTEN FOR NEW NOTIFICATIONS
    // ========================================

    _notificationsSubscription =
        query.snapshots().listen(
              (snapshot) {
            if (!mounted ||
                _currentUid != uid ||
                generation != _listenerGeneration) {
              return;
            }

            _notifications = snapshot.docs;
            _notificationsLoaded = true;

            debugPrint(
              'DOT LISTENER: '
                  'notifications=${_notifications.length}',
            );

            _updateUnreadStatus();
          },
          onError: (Object error) {
            if (!mounted ||
                generation != _listenerGeneration) {
              return;
            }

            debugPrint(
              'NOTIFICATION DOT LISTENER ERROR: $error',
            );
          },
        );

    // ========================================
    // LISTEN FOR READ STATUS CHANGES
    // ========================================

    _readsSubscription = _db
        .collection('notification_reads')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .listen(
          (snapshot) {
        if (!mounted ||
            _currentUid != uid ||
            generation != _listenerGeneration) {
          return;
        }

        _readIds = snapshot.docs
            .map(
              (doc) =>
              doc.data()['notification_id']?.toString(),
        )
            .whereType<String>()
            .toSet();

        _readsLoaded = true;

        debugPrint(
          'DOT LISTENER: reads=${_readIds.length}',
        );

        _updateUnreadStatus();
      },
      onError: (Object error) {
        if (!mounted ||
            generation != _listenerGeneration) {
          return;
        }

        debugPrint(
          'NOTIFICATION DOT READS ERROR: $error',
        );
      },
    );
  }

  // ==========================================
  // UPDATE UNREAD STATUS
  // ==========================================

  void _updateUnreadStatus() {
    if (!mounted) return;

    // Wait until both Firestore listeners
    // have returned their initial data.

    if (!_notificationsLoaded || !_readsLoaded) {
      return;
    }

    final hasUnread = _notifications.any((doc) {
      final data = doc.data();

      final isAnnouncement =
          data['type'] == 'announcement';

      // Keep announcement indicators separate
      // from appointment notification indicators.

      if (widget.announcementsOnly != isAnnouncement) {
        return false;
      }

      return !_readIds.contains(doc.id);
    });

    // ========================================
    // DEBUG UNREAD CALCULATION
    // ========================================

    debugPrint(
      'DOT RESULT: '
          'notifications=${_notifications.length}, '
          'reads=${_readIds.length}, '
          'hasUnread=$hasUnread, '
          'previous=$_hasUnread, '
          'announcementsOnly=${widget.announcementsOnly}',
    );

    // Only rebuild when the indicator changes.

    if (_hasUnread != hasUnread) {
      setState(() {
        _hasUnread = hasUnread;
      });
    }
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    _stopListeners();
    _authSubscription?.cancel();

    super.dispose();
  }

  // ==========================================
  // NOTIFICATION DOT UI
  // ==========================================

  @override
  Widget build(BuildContext context) {
    // ========================================
    // DEBUG INDICATOR RENDERING
    // ========================================

    debugPrint(
      'DOT RENDER: '
          'hasUnread=$_hasUnread, '
          'announcementsOnly=${widget.announcementsOnly}',
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,

        if (_hasUnread)
          Positioned(
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}