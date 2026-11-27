
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class NotificationDot extends StatelessWidget {
  final Widget child;
  final bool announcementsOnly;

  const NotificationDot({
    super.key,
    required this.child,
    this.announcementsOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;

        if (user == null) {
          return child;
        }

        final db = FirebaseFirestore.instance;

        // ==========================================
        // SHARED ANNOUNCEMENTS
        // ==========================================

        if (announcementsOnly) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('notifications')
                .where('recipient_type', isEqualTo: 'all')
                .where('is_active', isEqualTo: true)
                .snapshots(),
            builder: (context, sharedSnapshot) {
              if (sharedSnapshot.hasError) {
                debugPrint(
                  'ANNOUNCEMENT DOT ERROR: ${sharedSnapshot.error}',
                );
                return child;
              }

              return _buildDotWithReads(
                db: db,
                uid: user.uid,
                notifications: sharedSnapshot.data?.docs ?? [],
                filterAnnouncements: true,
              );
            },
          );
        }

        // ==========================================
        // PRIVATE APPOINTMENT NOTIFICATIONS
        // ==========================================

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db
              .collection('notifications')
              .where('recipient_uid', isEqualTo: user.uid)
              .where('recipient_type', isEqualTo: 'student')
              .where('is_active', isEqualTo: true)
              .where('type', isNotEqualTo: 'announcement')
              .snapshots(),
          builder: (context, privateSnapshot) {
            if (privateSnapshot.hasError) {
              debugPrint(
                'APPOINTMENT DOT ERROR: ${privateSnapshot.error}',
              );
              return child;
            }

            return _buildDotWithReads(
              db: db,
              uid: user.uid,
              notifications: privateSnapshot.data?.docs ?? [],
              filterAnnouncements: false,
            );
          },
        );
      },
    );
  }

  // ==========================================
  // CHECK UNREAD NOTIFICATIONS
  // ==========================================

  Widget _buildDotWithReads({
    required FirebaseFirestore db,
    required String uid,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>>
    notifications,
    required bool filterAnnouncements,
  }) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db
          .collection('notification_reads')
          .where('uid', isEqualTo: uid)
          .snapshots(),
      builder: (context, readsSnapshot) {
        if (readsSnapshot.hasError) {
          debugPrint(
            'NOTIFICATION READS ERROR: ${readsSnapshot.error}',
          );
          return child;
        }

        final readIds = readsSnapshot.data?.docs
            .map((doc) => doc.data()['notification_id']?.toString())
            .whereType<String>()
            .toSet() ??
            <String>{};

        final hasUnread = notifications.any((doc) {
          final data = doc.data();
          final isAnnouncement = data['type'] == 'announcement';

          if (filterAnnouncements) {
            if (!isAnnouncement) return false;
          } else {
            if (isAnnouncement) return false;
          }

          return !readIds.contains(doc.id);
        });

        return Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            if (hasUnread)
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
      },
    );
  }
}
