
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AnnouncementDot extends StatelessWidget {
  final Widget child;

  const AnnouncementDot({
    super.key,
    required this.child,
  });

  // ==========================================
  // CHECK ANNOUNCEMENT EXPIRATION
  // ==========================================

  bool isExpired(Map<String, dynamic> data) {
    final raw = data['expiration_date'];

    if (raw == null || raw.toString().isEmpty) {
      return false;
    }

    DateTime? expiration;

    if (raw is Timestamp) {
      expiration = raw.toDate();
    } else if (raw is DateTime) {
      expiration = raw;
    } else {
      expiration = DateTime.tryParse(
        raw.toString(),
      );
    }

    if (expiration == null) {
      return true;
    }

    final expirationEnd = DateTime(
      expiration.year,
      expiration.month,
      expiration.day + 1,
    );

    return !DateTime.now().isBefore(
      expirationEnd,
    );
  }

  // ==========================================
  // BUILD ANNOUNCEMENT RED DOT
  // ==========================================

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

        // Listen to published announcements.
        return StreamBuilder<
            QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('announcements')
              .where('is_published', isEqualTo: true)
              .snapshots(),
          builder: (context, announcementSnapshot) {

            // Listen to announcements read by this student.
            return StreamBuilder<
                QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('announcement_reads')
                  .doc(user.uid)
                  .collection('items')
                  .snapshots(),
              builder: (context, readsSnapshot) {

                if (!announcementSnapshot.hasData ||
                    !readsSnapshot.hasData ||
                    announcementSnapshot.hasError ||
                    readsSnapshot.hasError) {
                  return child;
                }

                final readIds = readsSnapshot.data!.docs
                    .map((doc) => doc.id)
                    .toSet();

                // Check if at least one unread
                // published announcement exists.
                final hasUnread =
                announcementSnapshot.data!.docs.any((doc) {
                  if (isExpired(doc.data())) {
                    return false;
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
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
