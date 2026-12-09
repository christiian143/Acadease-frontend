import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // ==========================================
  // COLORS
  // ==========================================

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  ColorScheme get scheme => Theme.of(context).colorScheme;
  Color get navy => scheme.onSurface;
  Color get blue => isDark ? scheme.primary : const Color(0xFF2859D9);
  Color get background => Theme.of(context).scaffoldBackgroundColor;
  Color get border => scheme.outline;
  Color get muted => scheme.onSurfaceVariant;
  Color get surface => scheme.surface;
  Color get unreadBackground => isDark ? const Color(0xFF23344F) : const Color(0xFFF0F5FF);
  Color get iconBackground => isDark ? const Color(0xFF253B60) : const Color(0xFFE3ECFF);
  Color get headerIconBackground => isDark ? iconBackground : const Color(0xFFEAF1FF);
  Color get timestampColor => isDark ? muted : const Color(0xFF8B98AD);

  final FirebaseFirestore firestore =
      FirebaseFirestore.instance;

  // ==========================================
  // FIRESTORE SUBSCRIPTIONS
  // ==========================================

  StreamSubscription<User?>? authSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  privateSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  readsSubscription;

  // ==========================================
  // STATE
  // ==========================================

  String selectedFilter = 'All';
  String? currentUid;
  String? errorMessage;

  bool loading = true;
  bool privateLoaded = false;
  bool readsLoaded = false;
  bool markingAll = false;

  List<Map<String, dynamic>> privateNotifications = [];
  Set<String> readIds = {};

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    authSubscription =
        FirebaseAuth.instance.authStateChanges().listen(
              (user) {
            stopListeners();

            if (!mounted) return;

            if (user == null) {
              setState(() {
                currentUid = null;
                loading = false;
                privateLoaded = false;
                readsLoaded = false;
                privateNotifications = [];
                readIds = {};
                errorMessage =
                'Please log in to view notifications.';
              });
            } else {
              currentUid = user.uid;


              startListeners(user.uid);
            }
          },
        );
  }

  // ==========================================
  // STOP LISTENERS
  // ==========================================

  void stopListeners() {
    privateSubscription?.cancel();
    readsSubscription?.cancel();

    privateSubscription = null;
    readsSubscription = null;
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    stopListeners();
    authSubscription?.cancel();

    super.dispose();
  }

  // ==========================================
  // START FIRESTORE LISTENERS
  // ==========================================

  void startListeners(String uid) {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;

      privateLoaded = false;
      readsLoaded = false;

      privateNotifications = [];
      readIds = {};
    });

    // ========================================
    // STUDENT APPOINTMENT NOTIFICATIONS
    // ========================================

    privateSubscription = firestore
        .collection('notifications')
        .where('recipient_uid', isEqualTo: uid)
        .where('recipient_type', isEqualTo: 'student')
        .where('is_active', isEqualTo: true)
        .where('type', isNotEqualTo: 'announcement')
        .snapshots()
        .listen(
          (snapshot) {
        if (!mounted || currentUid != uid) {
          return;
        }

        // DEBUG: Check Firestore results.

        final items = <Map<String, dynamic>>[];

        for (final doc in snapshot.docs) {
          final data = doc.data();


          // Extra protection:
          // Never display announcements here.
          if (data['type'] == 'announcement') {
            continue;
          }

          items.add({
            ...data,
            'notification_id': doc.id,
          });
        }

        setState(() {
          privateNotifications = items;
          privateLoaded = true;

          updateLoading();
        });
      },
      onError: (Object error) {

        if (currentUid == uid) {
          handleError(error);
        }
      },
    );

    // ========================================
    // NOTIFICATION READ TRACKING
    // ========================================

    readsSubscription = firestore
        .collection('notification_reads')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .listen(
          (snapshot) {
        if (!mounted || currentUid != uid) {
          return;
        }

        final ids = snapshot.docs.map((doc) {
          return (doc.data()['notification_id'] ?? '')
              .toString();
        }).toSet();

        setState(() {
          readIds = ids;
          readsLoaded = true;

          updateLoading();
        });
      },
      onError: (Object error) {

        if (currentUid == uid) {
          handleError(error);
        }
      },
    );
  }

  // ==========================================
  // UPDATE LOADING STATUS
  // ==========================================

  void updateLoading() {
    if (errorMessage != null) {
      loading = false;
      return;
    }

    loading = !(privateLoaded && readsLoaded);
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  void handleError(Object error) {
    if (!mounted) return;

    setState(() {
      loading = false;

      if (error is FirebaseException) {
        if (error.code == 'permission-denied') {
          errorMessage =
          'Unable to access notifications. '
              'Please check Firestore permissions.';
        } else if (error.code == 'failed-precondition') {
          errorMessage =
          'A Firestore index is required. '
              'Check the Run console for details.';
        } else {
          errorMessage =
          'Unable to load notifications: '
              '${error.message ?? error.code}';
        }
      } else {
        errorMessage =
        'Unable to load notifications. '
            'Please try again.';
      }
    });
  }

  // ==========================================
  // DATE PARSING
  // ==========================================

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;

    if (value is Timestamp) {
      return value.toDate().toLocal();
    }

    if (value is DateTime) {
      return value.toLocal();
    }

    if (value is String) {
      return DateTime.tryParse(value)?.toLocal();
    }

    return null;
  }

  // ==========================================
  // GET NOTIFICATIONS
  // ==========================================

  List<Map<String, dynamic>> get notifications {
    final unique = <String, Map<String, dynamic>>{};

    for (final notification in privateNotifications) {
      final id =
      (notification['notification_id'] ?? '').toString();

      if (id.isEmpty) continue;

      if (notification['type'] == 'announcement') {
        continue;
      }

      unique[id] = notification;
    }

    final result = unique.values.toList();

    result.sort((a, b) {
      final first = parseDate(a['created_at']);
      final second = parseDate(b['created_at']);

      if (first == null && second == null) {
        return 0;
      }

      if (first == null) return 1;
      if (second == null) return -1;

      return second.compareTo(first);
    });

    return result;
  }

  // ==========================================
  // CHECK READ STATUS
  // ==========================================

  bool isRead(Map<String, dynamic> notification) {
    final id =
    (notification['notification_id'] ?? '').toString();

    return readIds.contains(id);
  }

  // ==========================================
  // UNREAD COUNT
  // ==========================================

  int get unreadCount {
    return notifications
        .where((notification) => !isRead(notification))
        .length;
  }

  // ==========================================
  // FILTER NOTIFICATIONS
  // ==========================================

  List<Map<String, dynamic>> get filteredNotifications {
    if (selectedFilter == 'Unread') {
      return notifications
          .where((notification) => !isRead(notification))
          .toList();
    }

    return notifications;
  }

  // ==========================================
  // MARK NOTIFICATION AS READ
  // ==========================================

  Future<void> markAsRead(
      Map<String, dynamic> notification,
      ) async {
    final uid = currentUid;

    if (uid == null) return;

    final notificationId =
    (notification['notification_id'] ?? '').toString();

    if (notificationId.isEmpty) return;

    if (readIds.contains(notificationId)) {
      return;
    }

    final readRef = firestore
        .collection('notification_reads')
        .doc('${uid}_$notificationId');

    try {
      await readRef.set({
        'uid': uid,
        'notification_id': notificationId,
        'read_at': FieldValue.serverTimestamp(),
      });
    } catch (error) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to mark notification as read.',
          ),
        ),
      );
    }
  }

  // ==========================================
  // MARK ALL AS READ
  // ==========================================

  Future<void> markAllAsRead() async {
    if (markingAll || currentUid == null) {
      return;
    }

    setState(() {
      markingAll = true;
    });

    try {
      final unread = notifications
          .where((notification) => !isRead(notification))
          .toList();

      for (final notification in unread) {
        final uid = currentUid;

        if (uid == null) break;

        final notificationId =
        (notification['notification_id'] ?? '').toString();

        if (notificationId.isEmpty) continue;

        await firestore
            .collection('notification_reads')
            .doc('${uid}_$notificationId')
            .set({
          'uid': uid,
          'notification_id': notificationId,
          'read_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (error) {

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to mark all notifications as read.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          markingAll = false;
        });
      }
    }
  }

  // ==========================================
  // OPEN NOTIFICATION
  // ==========================================

  Future<void> openNotification(
      Map<String, dynamic> notification,
      ) async {
    await markAsRead(notification);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: surface,
          title: Text(
            (notification['title'] ?? 'Notification')
                .toString(),
          ),
          content: SizedBox(
            width: 380,
            child: Text(
              (notification['message'] ?? '').toString(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // NOTIFICATION ICONS
  // ==========================================

  IconData getNotificationIcon(String type) {
    switch (type) {
      case 'appointment_confirmed':
        return Icons.event_available_outlined;

      case 'appointment_approved':
        return Icons.check_circle_outline;

      case 'appointment_cancelled':
        return Icons.event_busy_outlined;

      case 'appointment_missed':
        return Icons.access_time_outlined;

      case 'schedule_disabled':
        return Icons.calendar_month_outlined;

      case 'appointment':
        return Icons.event_available_outlined;

      case 'request':
        return Icons.description_outlined;

      default:
        return Icons.notifications_outlined;
    }
  }

  // ==========================================
  // FORMAT NOTIFICATION TIME
  // ==========================================

  String formatTime(dynamic value) {
    final date = parseDate(value);

    if (date == null) {
      return 'Date unavailable';
    }

    final difference = DateTime.now().difference(date);

    if (!difference.isNegative) {
      if (difference.inMinutes < 1) {
        return 'Just now';
      }

      if (difference.inMinutes < 60) {
        return '${difference.inMinutes} minutes ago';
      }

      if (difference.inHours < 24) {
        return '${difference.inHours} hours ago';
      }

      if (difference.inDays == 1) {
        return 'Yesterday';
      }
    }

    return '${date.month}/${date.day}/${date.year}';
  }

  // ==========================================
  // FILTER BUTTONS
  // ==========================================

  Widget buildFilter(String label) {
    final selected = selectedFilter == label;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) {
        setState(() {
          selectedFilter = label;
        });
      },
      backgroundColor: surface,
      selectedColor: blue,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected ? blue : border,
        ),
      ),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? scheme.onPrimary : navy,
      ),
    );
  }

  // ==========================================
  // NOTIFICATION CARD
  // ==========================================

  Widget buildNotificationCard(
      Map<String, dynamic> notification,
      bool isDesktop,
      ) {
    final unread = !isRead(notification);

    final title =
    (notification['title'] ?? 'Notification').toString();

    final message =
    (notification['message'] ?? '').toString();

    final type =
    (notification['type'] ?? '').toString();

    final isCancelled = type == 'appointment_cancelled';

    return Material(
      color: unread
          ? unreadBackground
          : surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          openNotification(notification);
        },
        child: Container(
          padding: EdgeInsets.all(isDesktop ? 17 : 15),
          decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: isDesktop ? 44 : 40,
                height: isDesktop ? 44 : 40,
                decoration: BoxDecoration(
                  color: isCancelled
                      ? (isDark
                      ? const Color(0xFF450A0A)
                      : const Color(0xFFFEE2E2))
                      : iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  getNotificationIcon(type),
                  color: isCancelled
                      ? (isDark
                      ? Colors.red.shade300
                      : Colors.red.shade700)
                      : blue,
                  size: 22,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: navy,
                              fontSize: isDesktop ? 15 : 14,
                              fontWeight: unread
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                            ),
                          ),
                        ),

                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: blue,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: muted,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 9),

                    Text(
                      formatTime(notification['created_at']),
                      style: TextStyle(
                        color: timestampColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                constraints.maxWidth >= 700;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 30 : 20,
                isDesktop ? 28 : 22,
                isDesktop ? 30 : 20,
                30,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 950,
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [

                      // HEADER
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              Navigator.maybePop(context);
                            },
                            icon: Icon(
                              Icons.arrow_back,
                              color: navy,
                            ),
                          ),

                          const SizedBox(width: 8),

                          Expanded(
                            child: Text(
                              'Notifications',
                              style: TextStyle(
                                fontSize:
                                isDesktop ? 26 : 25,
                                fontWeight: FontWeight.bold,
                                color: navy,
                              ),
                            ),
                          ),

                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: headerIconBackground,
                              borderRadius:
                              BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.notifications_outlined,
                              color: blue,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'Stay updated on your requests and appointments.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 26),

                      // FILTERS
                      Row(
                        children: [
                          buildFilter('All'),
                          const SizedBox(width: 10),
                          buildFilter('Unread'),
                          const Spacer(),

                          TextButton(
                            onPressed: unreadCount == 0 ||
                                markingAll ||
                                loading ||
                                errorMessage != null
                                ? null
                                : markAllAsRead,
                            child: Text(
                              markingAll
                                  ? 'Saving...'
                                  : isDesktop
                                  ? 'Mark all as read'
                                  : 'Mark all read',
                              style: const TextStyle(
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      if (!loading &&
                          errorMessage == null &&
                          unreadCount > 0) ...[
                        Text(
                          '$unreadCount unread notifications',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // LOADING
                      if (loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(),
                          ),
                        )

                      // ERROR
                      else if (errorMessage != null)
                        Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: muted,
                                size: 40,
                              ),

                              const SizedBox(height: 12),

                              Text(
                                errorMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: muted,
                                ),
                              ),

                              const SizedBox(height: 12),

                              ElevatedButton(
                                onPressed: () {
                                  final uid = currentUid;

                                  if (uid != null) {
                                    stopListeners();
                                    startListeners(uid);
                                  }
                                },
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        )

                      // NO NOTIFICATIONS
                      else if (filteredNotifications.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(45),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius:
                              BorderRadius.circular(14),
                              border: Border.all(color: border),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.notifications_none,
                                  size: 40,
                                  color: muted,
                                ),

                                SizedBox(height: 12),

                                Text(
                                  'No notifications',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )

                        // NOTIFICATION LIST
                        else
                          for (final notification
                          in filteredNotifications) ...[
                            buildNotificationCard(
                              notification,
                              isDesktop,
                            ),
                            const SizedBox(height: 12),
                          ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
