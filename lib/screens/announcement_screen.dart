import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notifications_screen.dart';
import 'notifications_dot.dart';

class AnnouncementScreen extends StatefulWidget {
  const AnnouncementScreen({super.key});

  @override
  State<AnnouncementScreen> createState() =>
      _AnnouncementScreenState();
}

class _AnnouncementScreenState extends State<AnnouncementScreen> {
  final TextEditingController searchController =
  TextEditingController();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  announcementSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  announcementReadsSubscription;

  StreamSubscription<User?>? authSubscription;

  Timer? expirationTimer;

  String selectedCategory = 'All';

  bool isLoading = true;
  String? errorMessage;

  List<Map<String, dynamic>> announcements = [];
  Set<String> readAnnouncementIds = {};

  // ==========================================
  // COLORS
  // ==========================================

  ColorScheme get scheme => Theme.of(context).colorScheme;

  bool get isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get navy => scheme.onSurface;
  Color get blue => scheme.primary;
  Color get muted => scheme.onSurfaceVariant;
  Color get borderColor => scheme.outline;

  Color get background =>
      Theme.of(context).scaffoldBackgroundColor;

  Color get categoryBackground => isDark
      ? const Color(0xFF253B60)
      : const Color(0xFFEAF1FF);

  final List<String> categories = [
    'All',
    'Academic Announcement',
    'Registrar Advisory',
    'Maintenance',
    'Holiday',
    'General',
  ];

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    authSubscription =
        FirebaseAuth.instance.authStateChanges().listen((user) {
          if (user == null) {
            announcementSubscription?.cancel();
            announcementReadsSubscription?.cancel();

            announcementSubscription = null;
            announcementReadsSubscription = null;

            if (mounted) {
              setState(() {
                announcements = [];
                readAnnouncementIds = {};
                isLoading = false;
                errorMessage =
                'Please log in to view announcements.';
              });
            }
          } else {
            listenToAnnouncements();
            listenToAnnouncementReads(user.uid);
          }
        });

    expirationTimer = Timer.periodic(
      const Duration(minutes: 1),
          (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    announcementSubscription?.cancel();
    announcementReadsSubscription?.cancel();
    authSubscription?.cancel();
    expirationTimer?.cancel();
    searchController.dispose();

    super.dispose();
  }

  // ==========================================
  // REAL-TIME ANNOUNCEMENTS
  // ==========================================

  void listenToAnnouncements() {
    announcementSubscription?.cancel();

    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
      announcements = [];
    });

    announcementSubscription = FirebaseFirestore.instance
        .collection('announcements')
        .where('is_published', isEqualTo: true)
        .snapshots()
        .listen(
          (snapshot) {
        final items = snapshot.docs.map((document) {
          return <String, dynamic>{
            ...document.data(),
            'announcement_id': document.id,
          };
        }).toList();

        items.sort((a, b) {
          final aDate = parseDate(a['created_at']);
          final bDate = parseDate(b['created_at']);

          if (aDate == null && bDate == null) return 0;
          if (aDate == null) return 1;
          if (bDate == null) return -1;

          return bDate.compareTo(aDate);
        });

        if (!mounted) return;

        setState(() {
          announcements = items;
          isLoading = false;
          errorMessage = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;

        setState(() {
          isLoading = false;

          if (error is FirebaseException &&
              error.code == 'permission-denied') {
            errorMessage =
            'Permission denied. Please check your '
                'Firestore security rules and login session.';
          } else {
            errorMessage =
            'Unable to load announcements: $error';
          }
        });
      },
    );
  }

  // ==========================================
  // REAL-TIME ANNOUNCEMENT READ STATUS
  // ==========================================

  void listenToAnnouncementReads(String uid) {
    announcementReadsSubscription?.cancel();

    if (mounted) {
      setState(() {
        readAnnouncementIds = {};
      });
    }

    announcementReadsSubscription = FirebaseFirestore.instance
        .collection('announcement_reads')
        .doc(uid)
        .collection('items')
        .snapshots()
        .listen(
          (snapshot) {
        if (!mounted ||
            FirebaseAuth.instance.currentUser?.uid != uid) {
          return;
        }

        setState(() {
          readAnnouncementIds =
              snapshot.docs.map((doc) => doc.id).toSet();
        });
      },
      onError: (Object error) {
        debugPrint(
          'Unable to load announcement read status: $error',
        );
      },
    );
  }

  // ==========================================
  // MARK ANNOUNCEMENT AS READ
  // ==========================================

  Future<void> markAnnouncementAsRead(
      String announcementId,
      ) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || announcementId.isEmpty) {
      return;
    }

    if (readAnnouncementIds.contains(announcementId)) {
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('announcement_reads')
          .doc(user.uid)
          .collection('items')
          .doc(announcementId)
          .set({
        'announcement_id': announcementId,
        'read_at': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      debugPrint(
        'Unable to mark announcement as read: $error',
      );
    }
  }

  // ==========================================
  // DATE HELPERS
  // ==========================================

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;

    if (value is Timestamp) {
      return value.toDate().toLocal();
    }

    if (value is DateTime) {
      return value.toLocal();
    }

    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }

    return null;
  }

  String formatDateTime(dynamic value) {
    final date = parseDate(value);

    if (date == null) {
      return 'Date unavailable';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute =
    date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year} · '
        '$hour:$minute $period';
  }

  bool isExpired(Map<String, dynamic> announcement) {
    final expiration =
    parseDate(announcement['expiration_date']);

    if (expiration == null) return false;

    final expirationEnd = DateTime(
      expiration.year,
      expiration.month,
      expiration.day + 1,
    );

    return !DateTime.now().isBefore(expirationEnd);
  }

  // ==========================================
  // FILTER ANNOUNCEMENTS
  // ==========================================

  List<Map<String, dynamic>> get filteredAnnouncements {
    final searchText =
    searchController.text.trim().toLowerCase();

    return announcements.where((announcement) {
      if (announcement['is_published'] != true) {
        return false;
      }

      if (isExpired(announcement)) {
        return false;
      }

      final title = (announcement['title'] ?? '')
          .toString()
          .toLowerCase();

      final description = (announcement['content'] ?? '')
          .toString()
          .toLowerCase();

      final category =
      (announcement['category'] ?? 'General').toString();

      final matchesSearch =
          title.contains(searchText) ||
              description.contains(searchText) ||
              category.toLowerCase().contains(searchText);

      final matchesCategory =
          selectedCategory == 'All' ||
              category == selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  // ==========================================
  // OPEN NOTIFICATIONS
  // ==========================================

  void showNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsScreen(),
      ),
    );
  }

  // ==========================================
  // CATEGORY BUTTON
  // ==========================================

  Widget categoryButton(
      String category,
      bool isDesktop,
      ) {
    final isSelected = selectedCategory == category;

    return ChoiceChip(
      label: Text(category),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          selectedCategory = category;
        });
      },
      showCheckmark: false,
      selectedColor: blue,
      backgroundColor: scheme.surface,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 10 : 14,
        vertical: isDesktop ? 6 : 10,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          isDesktop ? 12 : 18,
        ),
        side: BorderSide(
          color: isSelected ? blue : borderColor,
          width: 1.5,
        ),
      ),
      labelStyle: TextStyle(
        color: isSelected ? scheme.onPrimary : navy,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ==========================================
  // MOBILE NOTIFICATION BELL
  // ==========================================

  Widget notificationButton() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: NotificationDot(
          child: IconButton(
            tooltip: 'Notifications',
            onPressed: showNotifications,
            icon: const Icon(
              Icons.notifications_none,
              color: Color(0xFF071E42),
              size: 26,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ENHANCED MOBILE HEADER
  // ==========================================

  Widget mobileHeader() {
    return _AnimatedDashboardGradient(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 22,
      ),
      child: Row(
        children: [
          // ANNOUNCEMENT ICON
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              color: Colors.white,
              size: 27,
            ),
          ),

          const SizedBox(width: 12),

          // HEADER TITLE
          const Expanded(
            child: Text(
              'Announcements',
              maxLines: 2,
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                height: 1.2,
              ),
            ),
          ),

          const SizedBox(width: 10),

          // NOTIFICATION BELL
          notificationButton(),
        ],
      ),
    );
  }

  // ==========================================
  // OPEN ANNOUNCEMENT
  // ==========================================

  void openAnnouncement(
      Map<String, dynamic> announcement,
      ) {
    final announcementId =
    (announcement['announcement_id'] ?? '').toString();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AnnouncementDetailScreen(
          announcement: announcement,
        ),
      ),
    );

    if (announcementId.isNotEmpty) {
      markAnnouncementAsRead(announcementId);
    }
  }

  // ==========================================
  // UNREAD INDICATOR
  // ==========================================

  Widget unreadIndicator() {
    return Container(
      width: 9,
      height: 9,
      decoration: const BoxDecoration(
        color: Colors.red,
        shape: BoxShape.circle,
      ),
    );
  }

  // ==========================================
  // MOBILE ANNOUNCEMENT CARD
  // ==========================================

  Widget mobileAnnouncementCard(
      Map<String, dynamic> announcement,
      ) {
    final category =
    (announcement['category'] ?? 'General').toString();

    final title =
    (announcement['title'] ?? '').toString();

    final description =
    (announcement['content'] ?? '').toString();

    final createdAt = announcement['created_at'];

    final announcementId =
    (announcement['announcement_id'] ?? '').toString();

    final isUnread =
    !readAnnouncementIds.contains(announcementId);

    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: () => openAnnouncement(announcement),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CATEGORY HEADER
            Ink(
              width: double.infinity,
              color: categoryBackground,
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      category,
                      style: TextStyle(
                        color: blue,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  if (isUnread) ...[
                    const SizedBox(width: 12),
                    unreadIndicator(),
                  ],
                ],
              ),
            ),

            // ANNOUNCEMENT CONTENT
            Padding(
              padding: const EdgeInsets.fromLTRB(
                18, 16, 18, 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // TITLE
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // DATE AND TIME
                  Text(
                    formatDateTime(createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // DESCRIPTION
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 55,
                    ),
                    child: Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: muted,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // READ MORE
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Read more',
                        style: TextStyle(
                          color: blue,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(width: 5),

                      Icon(
                        Icons.arrow_forward_ios,
                        size: 13,
                        color: blue,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DESKTOP ANNOUNCEMENT CARD
  // ==========================================

  Widget desktopAnnouncementCard(
      Map<String, dynamic> announcement,
      ) {
    final category =
    (announcement['category'] ?? 'General').toString();

    final title =
    (announcement['title'] ?? '').toString();

    final description =
    (announcement['content'] ?? '').toString();

    final createdAt = announcement['created_at'];

    final announcementId =
    (announcement['announcement_id'] ?? '').toString();

    final isUnread =
    !readAnnouncementIds.contains(announcementId);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => openAnnouncement(announcement),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: categoryBackground,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: blue,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),

                  const Spacer(),

                  if (isUnread) unreadIndicator(),
                ],
              ),

              const SizedBox(height: 14),

              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                formatDateTime(createdAt),
                style: TextStyle(
                  fontSize: 12,
                  color: muted,
                ),
              ),

              const SizedBox(height: 10),

              Expanded(
                child: Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: muted,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Read more',
                    style: TextStyle(
                      color: blue,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(width: 4),

                  Icon(
                    Icons.arrow_forward_ios,
                    size: 12,
                    color: blue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SEARCH FIELD
  // ==========================================

  Widget searchField(bool isDesktop) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isDesktop ? 520 : double.infinity,
      ),
      child: TextField(
        controller: searchController,
        onChanged: (_) {
          setState(() {});
        },
        style: const TextStyle(
          fontSize: 14,
        ),
        decoration: InputDecoration(
          hintText: 'Search campus updates',
          hintStyle: TextStyle(
            color: muted,
            fontSize: 14,
          ),
          prefixIcon: Icon(
            Icons.search,
            color: muted,
          ),
          filled: true,
          fillColor: scheme.surface,
          contentPadding: EdgeInsets.symmetric(
            vertical: isDesktop ? 14 : 18,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              isDesktop ? 14 : 20,
            ),
            borderSide: BorderSide(
              color: borderColor,
              width: 1.5,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              isDesktop ? 14 : 20,
            ),
            borderSide: BorderSide(
              color: blue,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // CATEGORY FILTERS
  // ==========================================

  Widget categoryFilters(bool isDesktop) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < categories.length; i++) ...[
            categoryButton(
              categories[i],
              isDesktop,
            ),

            if (i != categories.length - 1)
              const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // ANNOUNCEMENT LIST
  // ==========================================

  Widget announcementList(
      bool isDesktop,
      int columns,
      ) {
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          children: [
            Icon(
              Icons.error_outline,
              size: 42,
              color: muted,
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
              onPressed: listenToAnnouncements,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    final items = filteredAnnouncements;

    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(30),
        child: Center(
          child: Text(
            'No announcements found.',
            style: TextStyle(
              color: muted,
              fontSize: isDesktop ? 15 : 13,
            ),
          ),
        ),
      );
    }

    // DESKTOP GRID LAYOUT
    if (isDesktop) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 225,
        ),
        itemBuilder: (context, index) {
          return desktopAnnouncementCard(
            items[index],
          );
        },
      );
    }

    // MOBILE VERTICAL CARD LAYOUT
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (context, index) {
        return const SizedBox(height: 16);
      },
      itemBuilder: (context, index) {
        return mobileAnnouncementCard(
          items[index],
        );
      },
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: background,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                constraints.maxWidth >= 600;

            final columns =
            constraints.maxWidth >= 1100
                ? 3
                : constraints.maxWidth >= 600
                ? 2
                : 1;

            return Container(
                alignment: isDesktop
                    ? Alignment.topLeft
                    : null,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isDesktop) mobileHeader(),

                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 28 : 22,
                          isDesktop ? 26 : 20,
                          isDesktop ? 28 : 22,
                          25,
                        ),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            // ================= DESKTOP HEADER =================

                            if (isDesktop) ...[
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: categoryBackground,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.campaign_outlined,
                                      color: blue,
                                      size: 27,
                                    ),
                                  ),

                                  const SizedBox(width: 12),

                                  Expanded(
                                    child: Text(
                                      'Announcements',
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                        color: navy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 26),
                            ],

                            // SEARCH LABEL
                            Text(
                              'Search announcements',
                              style: TextStyle(
                                fontSize: isDesktop ? 15 : 14,
                                fontWeight: FontWeight.bold,
                                color: navy,
                              ),
                            ),

                            SizedBox(
                              height: isDesktop ? 10 : 12,
                            ),

                            // SEARCH FIELD
                            searchField(isDesktop),

                            SizedBox(
                              height: isDesktop ? 18 : 20,
                            ),

                            // CATEGORY FILTERS
                            categoryFilters(isDesktop),

                            SizedBox(
                              height: isDesktop ? 24 : 26,
                            ),

                            // ANNOUNCEMENT CARDS
                            announcementList(
                              isDesktop,
                              columns,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
            );
          },
        ),
      ),
    );
  }
}

// ==========================================
// ANNOUNCEMENT DETAILS SCREEN
// ==========================================

class AnnouncementDetailScreen extends StatelessWidget {
  final Map<String, dynamic> announcement;

  const AnnouncementDetailScreen({
    super.key,
    required this.announcement,
  });

  DateTime? parseDate(dynamic value) {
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

  String formatDateTime(dynamic value) {
    final date = parseDate(value);

    if (date == null) {
      return 'Date unavailable';
    }

    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    final hour =
    date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute =
    date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year} at '
        '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final navy = scheme.onSurface;
    final blue = scheme.primary;
    final muted = scheme.onSurfaceVariant;
    final background = theme.scaffoldBackgroundColor;
    final borderColor = scheme.outline;

    final categoryBackground =
    theme.brightness == Brightness.dark
        ? const Color(0xFF253B60)
        : const Color(0xFFEAF1FF);

    final category =
    (announcement['category'] ?? 'General').toString();

    final title =
    (announcement['title'] ?? '').toString();

    final content =
    (announcement['content'] ?? '').toString();

    final createdAt = announcement['created_at'];

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFF071E42),
                Color(0xFF2857D9),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: const Text(
          'Announcement Details',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop =
              constraints.maxWidth >= 600;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 32 : 20,
              vertical: 24,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 800,
                ),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(
                    isDesktop ? 32 : 24,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: borderColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      // CATEGORY
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: categoryBackground,
                          borderRadius:
                          BorderRadius.circular(30),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            color: blue,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // TITLE
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: isDesktop ? 28 : 23,
                          fontWeight: FontWeight.bold,
                          color: navy,
                          height: 1.3,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // DATE
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: muted,
                          ),

                          const SizedBox(width: 8),

                          Expanded(
                            child: Text(
                              formatDateTime(createdAt),
                              style: TextStyle(
                                color: muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      Divider(
                        color: borderColor,
                      ),

                      const SizedBox(height: 24),

                      // FULL ANNOUNCEMENT CONTENT
                      SelectableLinkify(
                        text: content,
                        linkifiers: const [UrlLinkifier()],
                        options: const LinkifyOptions(humanize: false),
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.8,
                          color: navy,
                        ),
                        linkStyle: TextStyle(
                          color: blue,
                          decoration: TextDecoration.underline,
                          decorationColor: blue,
                        ),
                        onOpen: (link) async {
                          final uri = Uri.tryParse(link.url);
                          if (uri == null ||
                              !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
                              uri.host.isEmpty || uri.userInfo.isNotEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Invalid web link.')),
                            );
                            return;
                          }
                          bool opened = false;
                          try {
                            opened = await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                              webOnlyWindowName: '_blank',
                            );
                          } catch (_) {
                            opened = false;
                          }
                          if (!opened && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Unable to open link.')),
                            );
                          }
                        },
                      ),

                      const SizedBox(height: 32),

                      // BACK BUTTON
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          icon: const Icon(
                            Icons.arrow_back,
                            size: 18,
                          ),
                          label: const Text(
                            'Back to Announcements',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: blue,
                            padding:
                            const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// Animated background only; dashboard content is not rebuilt each frame.
class _AnimatedDashboardGradient extends StatefulWidget {
  final double? width;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  const _AnimatedDashboardGradient({
    this.width,
    this.padding,
    required this.child,
  });

  @override
  State<_AnimatedDashboardGradient> createState() =>
      _AnimatedDashboardGradientState();
}

class _AnimatedDashboardGradientState
    extends State<_AnimatedDashboardGradient>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return CustomPaint(
          painter: _DashboardAuraPainter(t),
          child: Container(
            width: widget.width,
            padding: widget.padding,
            child: child,
          ),
        );
      },
    );
  }
}

// Soft moving light fields, painted behind the dashboard content.
class _DashboardAuraPainter extends CustomPainter {
  final double t;
  const _DashboardAuraPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      colors: const [Color(0xFF173A9E), Color(0xFF2857D9), Color(0xFF397DE8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(rect));

    void glow(Alignment center, double radius, Color color) {
      canvas.drawRect(rect, Paint()..shader = RadialGradient(
        center: center,
        radius: radius,
        colors: [color, color.withValues(alpha: 0.0)],
        stops: const [0.0, 1.0],
      ).createShader(rect));
    }

    glow(Alignment(-1.0 + 1.8 * t, -0.9 + 0.8 * t),
        1.15, const Color(0xE0559BFF));
    glow(Alignment(0.9 - 1.6 * t, 0.8 - 1.5 * t),
        1.25, const Color(0xB046C8FF));
    glow(Alignment(-0.7 + 1.3 * t, 1.0 - 0.6 * t),
        0.95, const Color(0xB04A55F5));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DashboardAuraPainter oldDelegate) =>
      oldDelegate.t != t;
}
