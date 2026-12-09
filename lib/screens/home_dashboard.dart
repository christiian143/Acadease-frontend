import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'services_screen.dart';
import 'announcement_screen.dart';
import 'profile_screen.dart';
import 'my_requests_screen.dart';
import 'acadease_logo.dart';
import 'notifications_screen.dart';
import 'notifications_dot.dart';
import 'announcement_dot.dart';

import '../services/api_service.dart';
import '../services/weather_service.dart';

class HomeDashboard extends StatefulWidget {
  final String studentId;
  final String studentName;
  final String studentCourse;
  final String studentYear;

  const HomeDashboard({
    super.key,
    required this.studentId,
    required this.studentName,
    required this.studentCourse,
    required this.studentYear,
  });

  @override
  State<HomeDashboard> createState() =>
      _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int selectedIndex = 0;

  late final Stream<User?> _avatarAuthStream =
  FirebaseAuth.instance.authStateChanges();
  String? _avatarStreamUid;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _avatarStream;

  Stream<QuerySnapshot<Map<String, dynamic>>> _studentAvatarStream(String uid) {
    if (_avatarStreamUid != uid || _avatarStream == null) {
      _avatarStreamUid = uid;
      _avatarStream = FirebaseFirestore.instance.collection('students')
          .where('uid', isEqualTo: uid).limit(1).snapshots();
    }
    return _avatarStream!;
  }


  // ==========================================
  // COLORS
  // ==========================================

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get navy => isDark ? const Color(0xFFF1F5F9) : const Color(0xFF192B4A);
  Color get blue => isDark ? const Color(0xFF93C5FD) : const Color(0xFF2857D9);
  Color get background => isDark ? const Color(0xFF0F172A) : const Color(0xFFF7F9FC);
  Color get cardBackground => Theme.of(context).colorScheme.surface;
  Color get borderColor => isDark ? const Color(0xFF334155) : const Color(0xFFDCE5F3);
  Color get muted => isDark ? const Color(0xFF94A3B8) : const Color(0xFF687A99);
  final Color headerNavy = const Color(0xFF071E42);
  Color get lightBlue => isDark ? const Color(0xFF253B60) : const Color(0xFFEAF1FF);
  Color get softIconBackground => isDark ? lightBlue : const Color(0xFFEAF0FD);
  Color get inactiveNavColor => isDark ? muted : const Color(0xFF7889A5);

  final LinearGradient primaryGradient = const LinearGradient(
    colors: [
      Color(0xFF2857D9),
      Color(0xFF559BFF),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ==========================================
  // REAL DATA FOR AT A GLANCE
  // ==========================================

  List<Map<String, dynamic>> upcomingAppointments = [];

  Map<String, dynamic>? latestAnnouncement;

  bool appointmentsLoading = true;
  bool announcementsLoading = true;

  String? appointmentsError;
  String? announcementsError;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  announcementSubscription;

  Timer? refreshTimer;

  // WEATHER DATA
  String weatherIcon = '';
  Timer? weatherTimer;
  bool weatherLoading = true;

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    loadUpcomingAppointments();
    listenToLatestAnnouncement();

    loadWeather();

    weatherTimer = Timer.periodic(
      const Duration(minutes: 15),
          (_) {
        if (mounted) {
          loadWeather();
        }
      },
    );

    refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
          (_) {
        if (mounted && selectedIndex == 0) {
          loadUpcomingAppointments(silent: true);
        }
      },
    );
  }

  @override
  void dispose() {
    announcementSubscription?.cancel();
    refreshTimer?.cancel();
    weatherTimer?.cancel();

    super.dispose();
  }

  // ==========================================
// LOAD CURRENT WEATHER
// ==========================================

  Future<void> loadWeather() async {
    try {
      final weather = await WeatherService.getWeather();

      final code = (weather['weather_code'] as num).toInt();
      final isDay = weather['is_day'] == 1;

      if (!mounted) return;

      setState(() {
        weatherIcon = WeatherService.getWeatherIcon(
          code,
          isDay,
        );

        weatherLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        weatherLoading = false;
      });

      debugPrint('Weather API error: $error');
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

  DateTime? parseAppointmentDate(
      Map<String, dynamic> appointment,
      ) {
    final rawDate = (
        appointment['student_requestDate'] ??
            appointment['appointment_date'] ??
            appointment['request_date'] ??
            ''
    ).toString().trim();

    final rawTime = (
        appointment['student_requestTime'] ??
            appointment['appointment_time'] ??
            appointment['request_time'] ??
            ''
    ).toString().trim();

    if (rawDate.isEmpty || rawTime.isEmpty) {
      return null;
    }

    final datePart = rawDate.length >= 10
        ? rawDate.substring(0, 10)
        : rawDate;

    final normalizedTime = rawTime.toUpperCase();

    final match = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*(AM|PM)?$',
    ).firstMatch(normalizedTime);

    if (match != null) {
      var hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final period = match.group(3);

      if (period == 'PM' && hour < 12) {
        hour += 12;
      }

      if (period == 'AM' && hour == 12) {
        hour = 0;
      }

      if (hour >= 0 &&
          hour <= 23 &&
          minute >= 0 &&
          minute <= 59) {
        final date = DateTime.tryParse(datePart);

        if (date != null) {
          return DateTime(
            date.year,
            date.month,
            date.day,
            hour,
            minute,
          );
        }
      }
    }

    return DateTime.tryParse(
      '${datePart}T$rawTime',
    )?.toLocal();
  }

  String formatDate(DateTime date) {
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

    final hour =
    date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute =
    date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year} · '
        '$hour:$minute $period';
  }

  String formatAnnouncementDate(dynamic value) {
    final date = parseDate(value);

    if (date == null) {
      return 'Date unavailable';
    }

    return formatDate(date);
  }

  // ==========================================
  // LOAD UPCOMING APPOINTMENTS
  // ==========================================

  Future<void> loadUpcomingAppointments({
    bool silent = false,
  }) async {
    if (!silent && mounted) {
      setState(() {
        appointmentsLoading = true;
        appointmentsError = null;
      });
    }

    try {
      final results =
      await ApiService.getMyAppointments();

      final now = DateTime.now();

      final appointments = results
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .where((appointment) {
        final status = (
            appointment['status'] ?? ''
        ).toString().trim().toLowerCase();

        // Only confirmed appointments are displayed.
        if (status != 'confirmed') {
          return false;
        }

        final appointmentDate =
        parseAppointmentDate(appointment);

        if (appointmentDate == null) {
          return false;
        }

        // Exclude past appointments.
        return appointmentDate.isAfter(now);
      }).toList();

      // Nearest appointment first.
      appointments.sort((a, b) {
        final first = parseAppointmentDate(a)!;
        final second = parseAppointmentDate(b)!;

        return first.compareTo(second);
      });

      if (!mounted) return;

      setState(() {
        upcomingAppointments =
            appointments.take(2).toList();

        appointmentsLoading = false;
        appointmentsError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        appointmentsLoading = false;
        appointmentsError =
        'Unable to load upcoming appointments.';
      });

      debugPrint(
        'Dashboard appointments error: $error',
      );
    }
  }

  // ==========================================
  // ANNOUNCEMENT EXPIRATION
  // ==========================================

  bool isAnnouncementExpired(
      Map<String, dynamic> announcement,
      ) {
    final expiration = parseDate(
      announcement['expiration_date'],
    );

    if (expiration == null) {
      return false;
    }

    final expirationEnd = DateTime(
      expiration.year,
      expiration.month,
      expiration.day + 1,
    );

    return !DateTime.now().isBefore(expirationEnd);
  }

  // ==========================================
  // REAL-TIME LATEST ANNOUNCEMENT
  // ==========================================

  void listenToLatestAnnouncement() {
    announcementSubscription?.cancel();

    announcementSubscription = FirebaseFirestore.instance
        .collection('announcements')
        .where('is_published', isEqualTo: true)
        .snapshots()
        .listen(
          (snapshot) {
        final announcements = snapshot.docs.map((doc) {
          return <String, dynamic>{
            ...doc.data(),
            'announcement_id': doc.id,
          };
        }).where((announcement) {
          return !isAnnouncementExpired(announcement);
        }).toList();

        // Newest announcement first.
        announcements.sort((a, b) {
          final first = parseDate(a['created_at']);
          final second = parseDate(b['created_at']);

          if (first == null && second == null) {
            return 0;
          }

          if (first == null) return 1;
          if (second == null) return -1;

          return second.compareTo(first);
        });

        if (!mounted) return;

        setState(() {
          latestAnnouncement =
          announcements.isNotEmpty
              ? announcements.first
              : null;

          announcementsLoading = false;
          announcementsError = null;
        });
      },
      onError: (error) {
        if (!mounted) return;

        setState(() {
          announcementsLoading = false;
          announcementsError =
          'Unable to load announcements.';
        });

        debugPrint(
          'Dashboard announcement error: $error',
        );
      },
    );
  }

  // ==========================================
  // GREETING
  // ==========================================

  String get greeting {
    final hour = DateTime.now().hour;

    final fullName = widget.studentName.trim();

    final firstName = fullName.isNotEmpty
        ? fullName.split(RegExp(r'\s+')).first
        : 'Student';

    if (hour < 12) {
      return 'Good morning, $firstName!';
    }

    if (hour < 18) {
      return 'Good afternoon, $firstName!';
    }

    return 'Good evening, $firstName!';
  }

  // ==========================================
  // CURRENT DATE
  // ==========================================

  String get currentDate {
    final now = DateTime.now();

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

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

    return '${weekdays[now.weekday - 1]}, '
        '${now.day} ${months[now.month - 1]} '
        '${now.year}';
  }

  // ==========================================
  // CHANGE PAGE
  // ==========================================

  void changePage(int index) {
    setState(() {
      selectedIndex = index;
    });

    if (index == 0) {
      loadUpcomingAppointments(silent: true);
    }
  }

  // ==========================================
  // OPEN MY REQUESTS
  // ==========================================

  Future<void> openMyRequests() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
        const MyRequestsScreen(),
      ),
    );

    if (mounted) {
      loadUpcomingAppointments();
    }
  }

  // ==========================================
  // OPEN NOTIFICATIONS
  // ==========================================

  void showNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
        const NotificationsScreen(),
      ),
    );
  }

  // ==========================================
  // OPEN CALENDAR
  // ==========================================

  Future<void> openCalendar() async {
    final now = DateTime.now();
    DateTime selectedDate = DateUtils.dateOnly(now);
    DateTime month = DateTime(now.year, now.month);
    final disabled = <String, String>{};
    final disabledNotes = <String, String>{};
    final booked = <String>{};
    String? disabledError;
    String? bookedError;
    String key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    DateTime? dayOf(dynamic value) {
      final d = parseDate(value);
      return d == null ? null : DateUtils.dateOnly(d);
    }
    final loading = Future.wait<void>([
          () async {
        try {
          final rows = await ApiService.getDisabledDates();
          for (final row in rows) {
            final d = dayOf(row['date']);
            if (d != null && row['disabled'] == true) {
              disabled[key(d)] = (row['reason'] ?? '').toString();
              disabledNotes[key(d)] = (row['notes'] ?? '').toString().trim();
            }
          }
        } catch (e) {
          disabledError = 'Unable to load disabled dates.';
          debugPrint('Calendar disabled dates: $e');
        }
      }(),
          () async {
        try {
          final rows = await ApiService.getMyAppointments().timeout(const Duration(seconds: 30));
          for (final row in rows.whereType<Map>()) {
            if ((row['status'] ?? '').toString().trim().toLowerCase() != 'confirmed') continue;
            final d = dayOf(row['student_requestDate'] ?? row['appointment_date'] ?? row['request_date']);
            if (d != null) booked.add(key(d));
          }
        } catch (e) {
          bookedError = 'Unable to load appointment dates.';
          debugPrint('Calendar appointments: $e');
        }
      }(),
    ]).then<void>((_) {});
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: cardBackground,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                decoration: BoxDecoration(gradient: primaryGradient),
                padding: const EdgeInsets.fromLTRB(20, 14, 10, 14),
                child: Row(children: [
                  const Icon(Icons.calendar_month_outlined, color: Colors.white),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Calendar', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold))),
                  IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close, color: Colors.white)),
                ]),
              ),
              FutureBuilder<void>(
                future: loading,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator());
                  }
                  return StatefulBuilder(builder: (context, update) {
                    final offset = month.weekday % 7;
                    final count = DateUtils.getDaysInMonth(month.year, month.month);
                    final selectedKey = key(selectedDate);
                    final local = MaterialLocalizations.of(context);
                    const red = Color(0xFFDC2626);
                    const green = Color(0xFF15803D);
                    Widget legend(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                      const SizedBox(width: 5), Text(label, style: TextStyle(color: muted, fontSize: 11)),
                    ]);
                    return Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                      if (disabledError != null) Text(disabledError!, style: const TextStyle(color: red)),
                      if (bookedError != null) Text(bookedError!, style: const TextStyle(color: red)),
                      Row(children: [
                        Expanded(child: Text(local.formatMonthYear(month), style: TextStyle(color: navy, fontWeight: FontWeight.bold, fontSize: 16))),
                        IconButton(tooltip: 'Previous month', onPressed: month.year == 2020 && month.month == 1 ? null : () => update(() { month = DateTime(month.year, month.month - 1); }), icon: const Icon(Icons.chevron_left)),
                        IconButton(tooltip: 'Next month', onPressed: month.year == 2100 && month.month == 12 ? null : () => update(() { month = DateTime(month.year, month.month + 1); }), icon: const Icon(Icons.chevron_right)),
                      ]),
                      Row(children: ['S','M','T','W','T','F','S'].map((d) => Expanded(child: Center(child: Text(d, style: TextStyle(color: muted))))).toList()),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7),
                        itemCount: ((offset + count + 6) ~/ 7) * 7,
                        itemBuilder: (context, index) {
                          final day = index - offset + 1;
                          if (day < 1 || day > count) return const SizedBox.shrink();
                          final d = DateTime(month.year, month.month, day);
                          final k = key(d);
                          final color = disabled.containsKey(k) ? red : booked.contains(k) ? green : null;
                          final selected = k == selectedKey;
                          return InkWell(
                            borderRadius: BorderRadius.circular(30),
                            onTap: () => update(() { selectedDate = d; }),
                            child: Container(margin: const EdgeInsets.all(3), decoration: BoxDecoration(
                              color: color, shape: BoxShape.circle,
                              border: selected ? Border.all(color: blue, width: 2) : DateUtils.isSameDay(d, now) ? Border.all(color: muted) : null,
                            ), alignment: Alignment.center, child: Text('$day', style: TextStyle(color: color != null ? Colors.white : navy, fontWeight: selected ? FontWeight.bold : FontWeight.normal))),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 14, runSpacing: 8, children: [legend(red, 'Disabled date'), legend(green, 'Confirmed appointment')]),
                      const SizedBox(height: 16),
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: !disabled.containsKey(selectedKey) ? null : () {
                            final reason = disabled[selectedKey] ?? '';
                            final notes = disabledNotes[selectedKey] ?? '';
                            final dateLabel = local.formatFullDate(selectedDate);
                            showDialog<void>(
                              context: context,
                              builder: (detailsContext) => AlertDialog(
                                backgroundColor: cardBackground,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                title: Row(children: [
                                  Icon(Icons.event_busy, color: isDark ? Colors.red.shade200 : red),
                                  const SizedBox(width: 10),
                                  const Expanded(child: Text('Office Closure')),
                                ]),
                                content: SizedBox(
                                  width: 340,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(dateLabel, style: TextStyle(color: navy, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 16),
                                        Text('Reason for closure', style: TextStyle(color: muted, fontSize: 13)),
                                        const SizedBox(height: 8),
                                        SelectableText(reason.trim().isEmpty ? 'No reason provided.' : reason,
                                            style: TextStyle(color: navy, height: 1.5)),
                                        if (notes.isNotEmpty) ...[
                                          const SizedBox(height: 16),
                                          Text('Additional notes', style: TextStyle(color: muted, fontSize: 13)),
                                          const SizedBox(height: 8),
                                          SelectableText(notes, style: TextStyle(color: navy, height: 1.5)),
                                        ],
                                        const SizedBox(height: 16),
                                        Text('Please select another available date for your appointment.', style: TextStyle(color: muted)),
                                      ],
                                    ),
                                  ),
                                ),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(detailsContext), child: const Text('Close')),
                                ],
                              ),
                            );
                          },
                          child: Ink(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: disabled.containsKey(selectedKey)
                                  ? (isDark
                                  ? const Color(0xFF450A0A)
                                  : const Color(0xFFFEE2E2))
                                  : lightBlue,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Selected date',
                                  style: TextStyle(
                                    color: disabled.containsKey(selectedKey)
                                        ? (isDark ? Colors.red.shade200 : Colors.red.shade700)
                                        : muted,
                                    fontSize: 12,
                                  ),
                                ),

                                const SizedBox(height: 5),

                                Text(
                                  local.formatFullDate(selectedDate),
                                  style: TextStyle(
                                    color: disabled.containsKey(selectedKey)
                                        ? (isDark ? Colors.red.shade100 : Colors.red.shade900)
                                        : navy,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(height: 5),

                                Text(
                                  disabled.containsKey(selectedKey)
                                      ? 'Disabled: ${disabled[selectedKey]}'
                                      : booked.contains(selectedKey)
                                      ? 'Confirmed appointment'
                                      : disabledError != null || bookedError != null
                                      ? 'Date status unavailable'
                                      : 'No confirmed appointment',
                                  maxLines: disabled.containsKey(selectedKey) ? 2 : null,
                                  overflow: disabled.containsKey(selectedKey) ? TextOverflow.ellipsis : null,
                                  style: TextStyle(
                                    color: disabled.containsKey(selectedKey)
                                        ? (isDark ? Colors.red.shade200 : Colors.red.shade700)
                                        : muted,
                                  ),
                                ),
                                if (disabled.containsKey(selectedKey)) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(child: Text('View full details', style: TextStyle(
                                        color: isDark ? Colors.red.shade200 : Colors.red.shade700,
                                        fontWeight: FontWeight.bold, fontSize: 13,
                                      ))),
                                      Icon(Icons.chevron_right, color: isDark ? Colors.red.shade200 : Colors.red.shade700),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(dialogContext), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2857D9), foregroundColor: Colors.white), child: const Text('Close'))),
                    ]));
                  });
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LOG OUT CONFIRMATION
  // ==========================================

  Future<void> confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),

          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: Text(
              'Log Out',
              style: TextStyle(color: isDark ? const Color(0xFFFCA5A5) : Colors.red),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) {
      return;
    }

    try {
      await ApiService.logout();

      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        '/',
            (route) => false,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to log out. Please try again.',
          ),
        ),
      );
    }
  }

  // ==========================================
  // SHARED CARD DESIGN
  // ==========================================

  Widget dashboardCard({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(24),
    bool isDesktop = false,
    Gradient? gradient,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? cardBackground : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(
          isDesktop ? 16 : 20,
        ),
        border: Border.all(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: child,
    );
  }

  // ==========================================
  // SERVICE CARD
  // ==========================================

  Widget serviceCard(
      IconData icon,
      String title,
      int index, {
        bool isDesktop = false,
      }) {
    // DEFAULT COLORS
    List<Color> gradientColors = [
      const Color(0xFFBAE6FD),
      const Color(0xFFE0F7FF),
    ];

    Color iconColor = const Color(0xFF0369A1);

    // INDIVIDUAL TILE COLORS
    switch (title) {
      case 'Request Documents':
        gradientColors = [
          const Color(0xFFBAE6FD),
          const Color(0xFFE0F7FF),
        ];
        iconColor = const Color(0xFF0369A1);
        break;

      case 'View Announcements':
        gradientColors = [
          const Color(0xFFFED7AA),
          const Color(0xFFFFF1D6),
        ];
        iconColor = const Color(0xFFC2410C);
        break;

      case 'My Requests':
        gradientColors = [
          const Color(0xFFBBF7D0),
          const Color(0xFFE9FBE4),
        ];
        iconColor = const Color(0xFF15803D);
        break;

      case 'Calendar':
      case 'School Calendar':
        gradientColors = [
          const Color(0xFFDDD6FE),
          const Color(0xFFF3E8FF),
        ];
        iconColor = const Color(0xFF7C3AED);
        break;
    }

    // Dark variants preserve each shortcut's original color identity.
    if (isDark) {
      switch (title) {
        case 'View Announcements':
          gradientColors = const [Color(0xFF542B16), Color(0xFF38251D)];
          iconColor = const Color(0xFFFDBA74);
          break;
        case 'My Requests':
          gradientColors = const [Color(0xFF164536), Color(0xFF19352D)];
          iconColor = const Color(0xFF86EFAC);
          break;
        case 'Calendar':
        case 'School Calendar':
          gradientColors = const [Color(0xFF3D2B65), Color(0xFF2B2445)];
          iconColor = const Color(0xFFC4B5FD);
          break;
        default:
          gradientColors = const [Color(0xFF164563), Color(0xFF1C334A)];
          iconColor = const Color(0xFF7DD3FC);
      }
    }

    final radius = BorderRadius.circular(
      isDesktop ? 16 : 20,
    );

    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: iconColor.withOpacity(0.15),
          width: 1.5,
        ),
      ),

      // ANIMATED AURA TILE BACKGROUND
      child: _AnimatedDashboardGradient(
        tileColors: gradientColors,
        tileAccent: iconColor,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,

            // TILE NAVIGATION
            onTap: () {
              if (title == 'My Requests') {
                openMyRequests();
              } else if (
              title == 'Calendar' ||
                  title == 'School Calendar'
              ) {
                openCalendar();
              } else {
                changePage(index);
              }
            },

            child: Padding(
              padding: EdgeInsets.all(
                isDesktop ? 18 : 16,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
                children: [

                  // SERVICE ICON
                  Container(
                    width: isDesktop ? 48 : 52,
                    height: isDesktop ? 48 : 52,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black.withOpacity(0.20) : Colors.white.withOpacity(0.65),
                      borderRadius:
                      BorderRadius.circular(14),
                    ),
                    child: Icon(
                      icon,
                      color: iconColor,
                      size: isDesktop ? 25 : 28,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // SERVICE TITLE
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isDesktop ? 15 : 13,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE AT A GLANCE CARD
  // ==========================================

  Widget mobileGlanceCard({
    required IconData icon,
    required String label,
    required String title,
    required String subtitle,
    String? status,
    VoidCallback? onTap,
  }) {
    final isAnnouncement = label == 'Latest announcement';
    final gradientColors = isDark
        ? (isAnnouncement
        ? const [Color(0xFF542B16), Color(0xFF38251D)]
        : const [Color(0xFF164536), Color(0xFF19352D)])
        : (isAnnouncement
        ? const [Color(0xFFFFE7CC), Color(0xFFFFF7EA)]
        : const [Color(0xFFBBF7D0), Color(0xFFE9FBE4)]);

    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [

              // FULL-WIDTH TINTED HEADER
              Ink(
                width: double.infinity,
                color: isDark
                    ? gradientColors.first.withValues(alpha: 0.55)
                    : (isAnnouncement
                    ? const Color(0xFFFFDAB3)
                    : const Color(0xFFA7EDBE)).withValues(alpha: 0.55),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: blue,
                      size: 22,
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: blue,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // CARD CONTENT
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [

                    // TITLE
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: navy,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    // SUBTITLE
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),

                    // APPOINTMENT STATUS
                    if (status != null) ...[
                      const SizedBox(height: 14),

                      Container(
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: lightBlue,
                          borderRadius:
                          BorderRadius.circular(30),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: blue,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],

                    // VIEW DETAILS
                    if (onTap != null) ...[
                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment.end,
                        children: [
                          Text(
                            'View details',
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
  // ORIGINAL DESKTOP AT A GLANCE CARD
  // ==========================================

  Widget desktopGlanceCard({
    required IconData icon,
    required String label,
    required String title,
    required String subtitle,
    String? status,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: dashboardCard(
        isDesktop: true,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? (label == 'Latest announcement'
              ? const [Color(0xFF542B16), Color(0xFF38251D)]
              : const [Color(0xFF164536), Color(0xFF19352D)])
              : (label == 'Latest announcement'
              ? const [Color(0xFFFFE7CC), Color(0xFFFFF7EA)]
              : const [Color(0xFFBBF7D0), Color(0xFFE9FBE4)]),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: softIconBackground,
                    borderRadius:
                    BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: blue,
                    size: 22,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),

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

            const SizedBox(height: 8),

            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: muted,
              ),
            ),

            if (status != null) ...[
              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: lightBlue,
                  borderRadius:
                  BorderRadius.circular(30),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: blue,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],

            if (onTap != null) ...[
              const SizedBox(height: 14),

              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View details',
                      style: TextStyle(
                        color: blue,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(width: 5),

                    Icon(
                      Icons.arrow_forward,
                      size: 15,
                      color: blue,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // RESPONSIVE AT A GLANCE CARD
  // ==========================================

  Widget glanceCard({
    required IconData icon,
    required String label,
    required String title,
    required String subtitle,
    String? status,
    VoidCallback? onTap,
    bool isDesktop = false,
  }) {
    if (isDesktop) {
      return desktopGlanceCard(
        icon: icon,
        label: label,
        title: title,
        subtitle: subtitle,
        status: status,
        onTap: onTap,
      );
    }

    return mobileGlanceCard(
      icon: icon,
      label: label,
      title: title,
      subtitle: subtitle,
      status: status,
      onTap: onTap,
    );
  }

  // ==========================================
  // UPCOMING APPOINTMENT TILE
  // ==========================================

  Widget buildAppointmentTile(
      int index,
      bool isDesktop,
      ) {
    if (appointmentsLoading) {
      return glanceCard(
        icon: Icons.calendar_today_outlined,
        label: 'Upcoming appointment ${index + 1}',
        title: 'Loading appointments...',
        subtitle: 'Please wait',
        isDesktop: isDesktop,
      );
    }

    if (appointmentsError != null) {
      return glanceCard(
        icon: Icons.error_outline,
        label: 'Upcoming appointment ${index + 1}',
        title: 'Unable to load',
        subtitle: appointmentsError!,
        isDesktop: isDesktop,
      );
    }

    if (index >= upcomingAppointments.length) {
      return glanceCard(
        icon: Icons.calendar_today_outlined,
        label: 'Upcoming appointment ${index + 1}',
        title: 'No upcoming appointment',
        subtitle: 'No scheduled appointment to display.',
        isDesktop: isDesktop,
      );
    }

    final appointment = upcomingAppointments[index];

    final title = (
        appointment['student_requestType'] ??
            appointment['request_type'] ??
            'Registrar appointment'
    ).toString();

    final date = parseAppointmentDate(appointment);

    final subtitle = date != null
        ? formatDate(date)
        : 'Date unavailable';

    return glanceCard(
      icon: Icons.calendar_month_outlined,
      label: 'Upcoming appointment ${index + 1}',
      title: title,
      subtitle: subtitle,
      status: 'Upcoming',
      isDesktop: isDesktop,
      onTap: openMyRequests,
    );
  }

  // ==========================================
  // LATEST ANNOUNCEMENT TILE
  // ==========================================

  Widget buildAnnouncementTile(bool isDesktop) {
    if (announcementsLoading) {
      return glanceCard(
        icon: Icons.campaign_outlined,
        label: 'Latest announcement',
        title: 'Loading announcement...',
        subtitle: 'Please wait',
        isDesktop: isDesktop,
      );
    }

    if (announcementsError != null) {
      return glanceCard(
        icon: Icons.error_outline,
        label: 'Latest announcement',
        title: 'Unable to load',
        subtitle: announcementsError!,
        isDesktop: isDesktop,
      );
    }

    final announcement = latestAnnouncement;

    if (announcement == null ||
        isAnnouncementExpired(announcement)) {
      return glanceCard(
        icon: Icons.campaign_outlined,
        label: 'Latest announcement',
        title: 'No announcements yet',
        subtitle: 'Check back for registrar updates.',
        isDesktop: isDesktop,
      );
    }

    final title = (
        announcement['title'] ??
            'Registrar announcement'
    ).toString();

    final category = (
        announcement['category'] ?? 'General'
    ).toString();

    final date = formatAnnouncementDate(
      announcement['created_at'],
    );

    return glanceCard(
      icon: Icons.campaign_outlined,
      label: 'Latest announcement',
      title: title,
      subtitle: '$category · $date',
      isDesktop: isDesktop,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AnnouncementDetailScreen(
              announcement: announcement,
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // DESKTOP SIDEBAR ITEM
  // ==========================================

  Widget sidebarItem(
      IconData icon,
      String label,
      int index,
      ) {
    final isSelected = selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 4,
      ),
      child: Material(
        color: isSelected
            ? const Color(0xFF2857D9)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => changePage(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            child: Row(
              children: [
                index == 2
                    ? AnnouncementDot(
                  child: Icon(
                    icon,
                    size: 22,
                    color: isSelected
                        ? Colors.white
                        : Colors.white70,
                  ),
                )
                    : Icon(
                  icon,
                  size: 22,
                  color: isSelected
                      ? Colors.white
                      : Colors.white70,
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: isSelected
                          ? Colors.white
                          : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DESKTOP SIDEBAR
  // ==========================================

  Widget buildSidebar() {
    return _AnimatedDashboardGradient(
      width: 245,
      child: SafeArea(
        child: Column(
          children: [

            // ACADEASE LOGO
            Padding(
              padding: const EdgeInsets.fromLTRB(
                22,
                24,
                18,
                30,
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                      BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: const AcadeaseLogo(
                      size: 42,
                    ),
                  ),

                  const SizedBox(width: 12),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ACADEASE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        Text(
                          'Student Portal',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            sidebarItem(
              Icons.home_outlined,
              'Dashboard',
              0,
            ),

            sidebarItem(
              Icons.description_outlined,
              'Services',
              1,
            ),

            sidebarItem(
              Icons.campaign_outlined,
              'Announcements',
              2,
            ),

            sidebarItem(
              Icons.person_outline,
              'Profile',
              3,
            ),

            const Spacer(),

            // LOG OUT
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
              child: Material(
                color: const Color(0xFF2857D9),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: confirmLogout,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.logout,
                          color: Color(0xFFDF787C),
                          size: 22,
                        ),

                        SizedBox(width: 14),

                        Text(
                          'Log Out',
                          style: TextStyle(
                            color: Color(0xFFDF787C),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE BOTTOM NAVIGATION
  // ==========================================

  Widget buildNavItem(
      IconData icon,
      String label,
      int index,
      ) {
    final isSelected = selectedIndex == index;

    final iconWidget = Icon(
      icon,
      size: 29,
      color: isSelected
          ? blue
          : inactiveNavColor,
    );

    return Expanded(
      child: InkWell(
        onTap: () => changePage(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [

              // UNREAD ANNOUNCEMENT INDICATOR
              index == 2
                  ? AnnouncementDot(
                child: iconWidget,
              )
                  : iconWidget,

              const SizedBox(height: 5),

              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? blue
                      : inactiveNavColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
// WEATHER ICON
// ==========================================

  Widget buildWeatherIcon({bool isDesktop = false}) {
    IconData icon;
    List<Color> colors;

    final String weatherLabel = {
      '☀️': 'Sunny',
      '⛅': 'Partly Cloudy',
      '☁️': 'Cloudy',
      '🌧️': 'Rainy',
      '🌙': 'Clear Night',
      '⛈️': 'Stormy',
      '🌫️': 'Foggy',
      '❄️': 'Snowy',
    }[weatherIcon] ?? 'Unavailable';

    switch (weatherIcon) {
    // SUNNY
      case '☀️':
        icon = Icons.wb_sunny_rounded;
        colors = [
          const Color(0xFFFFF0A6),
          const Color(0xFFF5A623),
        ];
        break;

    // PARTLY CLOUDY
      case '⛅':
        icon = Icons.wb_cloudy_rounded;
        colors = [
          const Color(0xFFFFE899),
          const Color(0xFF92B9ED),
        ];
        break;

    // CLOUDY
      case '☁️':
        icon = Icons.cloud_rounded;
        colors = [
          const Color(0xFFF0F7FF),
          const Color(0xFF92B9ED),
        ];
        break;

    // RAINY
      case '🌧️':
        icon = Icons.water_drop_rounded;
        colors = [
          const Color(0xFFBAE6FD),
          const Color(0xFF438FE8),
        ];
        break;

    // CLEAR NIGHT
      case '🌙':
        icon = Icons.nights_stay_rounded;
        colors = [
          const Color(0xFFDDD6FE),
          const Color(0xFF8871DF),
        ];
        break;

    // THUNDERSTORM
      case '⛈️':
        icon = Icons.thunderstorm_rounded;
        colors = [
          const Color(0xFFC4B5FD),
          const Color(0xFF6366F1),
        ];
        break;

    // FOG
      case '🌫️':
        icon = Icons.foggy;
        colors = [
          const Color(0xFFE2E8F0),
          const Color(0xFF94A3B8),
        ];
        break;

    // SNOW
      case '❄️':
        icon = Icons.ac_unit_rounded;
        colors = [
          const Color(0xFFE0F7FF),
          const Color(0xFF60A5FA),
        ];
        break;

    // WEATHER UNAVAILABLE
      default:
        icon = Icons.cloud_off_outlined;
        colors = [
          const Color(0xFFCBD5E1),
          const Color(0xFF94A3B8),
        ];
    }

    return Tooltip(
      message: 'Weather at Colegio de Montalban',
      child: SizedBox(
        width: 80,
        height: 60,
        child: Center(
          child: weatherLoading
              ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: isDesktop
                  ? blue
                  : Colors.white,
            ),
          )
              : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // GRADIENT WEATHER ICON
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) {
                  return LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds);
                },
                child: Icon(
                  icon,
                  size: 32,
                  color: Colors.white,
                ),
              ),

              const SizedBox(height: 3),

              // WEATHER CONDITION LABEL
              Text(
                weatherLabel,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isDesktop
                      ? navy
                      : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  // ==========================================
  // NEW MOBILE NAVY HEADER
  // ==========================================

  Widget buildMobileHeader() {
    return _AnimatedDashboardGradient(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 22,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [

                // CURRENT DATE
                Text(
                  currentDate,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 8),

                // GREETING
                Text(
                  greeting,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8,),

          // WEATHER ICON
          buildWeatherIcon(),

          const SizedBox(width: 8,),

          // NOTIFICATION BUTTON
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(14),
            ),
            child: Center(
              child: NotificationDot(
                child: IconButton(
                  tooltip: 'Notifications',
                  onPressed: showNotifications,
                  icon: Icon(
                    Icons.notifications_none,
                    color: headerNavy,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ORIGINAL DESKTOP HEADER
  // ==========================================

  Widget buildHeader(bool isDesktop) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              if (isDesktop) ...[
                const SizedBox(height: 6),

                Text(
                  'Dashboard',
                  style: TextStyle(
                    color: navy,
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 16),
              ],

              Text(
                currentDate,
                style: TextStyle(
                  color: muted,
                  fontSize: isDesktop ? 14 : 12,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                greeting,
                style: TextStyle(
                  color: navy,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 12),

        buildWeatherIcon(isDesktop: isDesktop),

        const SizedBox(width: 8),


        Container(
          width: isDesktop ? 46 : 65,
          height: isDesktop ? 46 : 65,
          decoration: BoxDecoration(
            color: softIconBackground,
            borderRadius: BorderRadius.circular(
              isDesktop ? 14 : 23,
            ),
          ),
          child: Center(
            child: NotificationDot(
              child: IconButton(
                tooltip: 'Notifications',
                icon: Icon(
                  Icons.notifications_none,
                  color: blue,
                ),
                onPressed: showNotifications,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STUDENT INFORMATION
  // ==========================================

  Widget buildStudentAvatar(bool isDesktop) {
    final size = isDesktop ? 76.0 : 60.0;
    final names = widget.studentName.trim().split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty).toList();
    final initials = names.isEmpty ? 'S' : names.length == 1
        ? names.first.substring(0, 1).toUpperCase()
        : (names.first.substring(0, 1) + names.last.substring(0, 1)).toUpperCase();

    Widget fallback() => Center(
      child: Text(initials, style: TextStyle(
        color: blue, fontSize: isDesktop ? 26 : 22,
        fontWeight: FontWeight.bold,
      )),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: lightBlue, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: StreamBuilder<User?>(
        stream: _avatarAuthStream,
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, authSnapshot) {
          final uid = authSnapshot.data?.uid;
          if (uid == null) return fallback();
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(uid),
            stream: _studentAvatarStream(uid),
            builder: (context, snapshot) {
              if (snapshot.hasError || !snapshot.hasData ||
                  snapshot.data!.docs.isEmpty) return fallback();
              final id = snapshot.data!.docs.first.data()['avatar_id'];
              if (id is! String ||
                  !RegExp(r'^(male|female)_0[1-5]$').hasMatch(id)) {
                return fallback();
              }
              return Image.asset('assets/avatars/$id.png',
                fit: BoxFit.cover, width: size, height: size,
                errorBuilder: (context, error, stackTrace) => fallback(),
              );
            },
          );
        },
      ),
    );
  }

  Widget buildStudentInfo(bool isDesktop) {
    return dashboardCard(
      isDesktop: isDesktop,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          buildStudentAvatar(isDesktop),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.studentId} · ${widget.studentName}',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: isDesktop ? 18 : 16,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${widget.studentCourse} · ${widget.studentYear}',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: isDesktop ? 14 : 13,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // AT A GLANCE SECTION
  // ==========================================

  Widget buildAtAGlance(bool isDesktop) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final List<Widget> cards = [];

        // ONLY DISPLAY ACTUAL UPCOMING APPOINTMENTS
        if (appointmentsLoading) {
          cards.add(
            buildAppointmentTile(0, isDesktop),
          );
        } else if (appointmentsError == null) {
          for (
          int i = 0;
          i < upcomingAppointments.length && i < 2;
          i++
          ) {
            cards.add(
              buildAppointmentTile(i, isDesktop),
            );
          }
        }

        // ONLY DISPLAY AN ANNOUNCEMENT IF IT EXISTS
        if (announcementsLoading) {
          cards.add(
            buildAnnouncementTile(isDesktop),
          );
        } else if (
        announcementsError == null &&
            latestAnnouncement != null &&
            !isAnnouncementExpired(latestAnnouncement!)
        ) {
          cards.add(
            buildAnnouncementTile(isDesktop),
          );
        }

        // NOTHING TO DISPLAY
        if (cards.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 24,
            ),
            child: Center(
              child: Text(
                'No upcoming updates.',
                style: TextStyle(
                  color: muted,
                  fontSize: 14,
                ),
              ),
            ),
          );
        }

        // RESPONSIVE LAYOUT
        final int columns;

        if (width >= 900) {
          columns = 3;
        } else if (width >= 580) {
          columns = 2;
        } else {
          columns = 1;
        }

        const spacing = 16.0;

        final cardWidth =
            (width - (columns - 1) * spacing) /
                columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards.map((card) {
            return SizedBox(
              width: cardWidth,
              child: card,
            );
          }).toList(),
        );
      },
    );
  }

  // ==========================================
  // SERVICE GRID
  // ==========================================

  Widget buildServiceGrid(bool isDesktop) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = isDesktop
            ? (constraints.maxWidth >= 1000
            ? 4
            : 2)
            : 2;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics:
          const NeverScrollableScrollPhysics(),
          crossAxisSpacing: isDesktop ? 16 : 14,
          mainAxisSpacing: isDesktop ? 16 : 14,
          mainAxisExtent: isDesktop ? 140 : 140,
          children: [

            // REQUEST DOCUMENTS
            serviceCard(
              Icons.receipt_long_outlined,
              'Request Documents',
              1,
              isDesktop: isDesktop,
            ),

            // VIEW ANNOUNCEMENTS
            serviceCard(
              Icons.campaign_outlined,
              'View Announcements',
              2,
              isDesktop: isDesktop,
            ),

            // MY REQUESTS
            serviceCard(
              Icons.list_alt_outlined,
              'My Requests',
              1,
              isDesktop: isDesktop,
            ),

            // NEW CALENDAR TILE
            serviceCard(
              Icons.calendar_month_outlined,
              'School Calendar',
              0,
              isDesktop: isDesktop,
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // DASHBOARD CONTENT
  // ==========================================

  Widget buildDashboardContent(bool isDesktop) {
    return SafeArea(
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [

          // FIXED MOBILE NAVY HEADER
          if (!isDesktop)
            buildMobileHeader(),

          // SCROLLABLE CONTENT
          Expanded(
            child: SingleChildScrollView(
              physics:
              const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 28 : 20,
                isDesktop ? 28 : 20,
                isDesktop ? 28 : 20,
                25,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  // DESKTOP HEADER
                  if (isDesktop) ...[
                    buildHeader(isDesktop),

                    const SizedBox(height: 26),
                  ],

                  // STUDENT INFORMATION
                  buildStudentInfo(isDesktop),

                  SizedBox(
                    height: isDesktop ? 30 : 28,
                  ),

                  // SERVICE SECTION TITLE
                  Text(
                    'What would you like to do?',
                    style: TextStyle(
                      fontSize: isDesktop ? 20 : 18,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // FOUR SERVICE TILES
                  buildServiceGrid(isDesktop),

                  SizedBox(
                    height: isDesktop ? 30 : 28,
                  ),

                  // AT A GLANCE HEADER
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'At a glance',
                          style: TextStyle(
                            fontSize:
                            isDesktop ? 20 : 18,
                            fontWeight: FontWeight.bold,
                            color: navy,
                          ),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Refresh appointments',
                        onPressed: () {
                          loadUpcomingAppointments();
                        },
                        icon: Icon(
                          Icons.refresh,
                          color: blue,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // UPCOMING APPOINTMENTS
                  // AND LATEST ANNOUNCEMENT
                  buildAtAGlance(isDesktop),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SELECTED SCREEN
  // ==========================================

  Widget buildSelectedScreen(bool isDesktop) {
    switch (selectedIndex) {
      case 1:
        return const ServicesScreen();

      case 2:
        return const AnnouncementScreen();

      case 3:
        return ProfileScreen(
          onLogout: confirmLogout,
        );

      default:
        return buildDashboardContent(isDesktop);
    }
  }

  // ==========================================
  // MAIN BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        MediaQuery.of(context).size.width >= 800;

    return Scaffold(
      backgroundColor: background,

      // MAIN BODY
      body: Row(
        children: [

          // DESKTOP SIDEBAR
          if (isDesktop)
            buildSidebar(),

          // SELECTED SCREEN
          Expanded(
            child: buildSelectedScreen(isDesktop),
          ),
        ],
      ),

      // MOBILE BOTTOM NAVIGATION
      bottomNavigationBar: isDesktop
          ? null
          : Container(
        decoration: BoxDecoration(
          color: cardBackground,
          border: Border(
            top: BorderSide(
              color: isDark ? borderColor : const Color(0xFFE5EAF3),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              buildNavItem(
                Icons.home_outlined,
                'Home',
                0,
              ),

              buildNavItem(
                Icons.description_outlined,
                'Services',
                1,
              ),

              buildNavItem(
                Icons.campaign_outlined,
                'Announcements',
                2,
              ),

              buildNavItem(
                Icons.person_outline,
                'Profile',
                3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Animated background only; dashboard content is not rebuilt each frame.
class _AnimatedDashboardGradient extends StatefulWidget {
  final double? width;
  final EdgeInsetsGeometry? padding;
  final Widget child;
  final List<Color>? tileColors;
  final Color? tileAccent;

  const _AnimatedDashboardGradient({
    this.width,
    this.padding,
    this.tileColors,
    this.tileAccent,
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
          painter: _DashboardAuraPainter(t, widget.tileColors, widget.tileAccent),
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
  final List<Color>? tileColors;
  final Color? tileAccent;
  const _DashboardAuraPainter(this.t, this.tileColors, this.tileAccent);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      colors: tileColors ?? const [Color(0xFF173A9E), Color(0xFF2857D9), Color(0xFF397DE8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(rect));

    void glow(Alignment center, double radius, Color color) {
      canvas.drawRect(rect, Paint()..shader = RadialGradient(
        center: center,
        radius: radius,
        colors: [color, color.withOpacity(0.0)],
        stops: const [0.0, 1.0],
      ).createShader(rect));
    }

    if (tileColors != null && tileAccent != null) {
      final dark = ThemeData.estimateBrightnessForColor(tileColors!.first) == Brightness.dark;
      glow(Alignment(-1.2 + 2.4 * t, -0.8 + 1.4 * t),
          1.1, tileAccent!.withOpacity(dark ? 0.38 : 0.29));
      glow(Alignment(1.1 - 2.2 * t, 0.9 - 1.8 * t),
          0.95, Colors.white.withOpacity(dark ? 0.12 : 0.65));
      glow(Alignment(0.7 - 1.4 * t, -1.0 + 2.0 * t),
          0.8, tileAccent!.withOpacity(dark ? 0.24 : 0.18));
      canvas.restore();
      return;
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
      oldDelegate.t != t ||
          oldDelegate.tileColors != tileColors ||
          oldDelegate.tileAccent != tileAccent;
}
