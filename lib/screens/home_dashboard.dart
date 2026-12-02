import 'dart:math' as math;
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/fcm_service.dart';
import 'package:table_calendar/table_calendar.dart';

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
  final LayerLink _profileLink = LayerLink();
  bool _showNotificationHint = false;
  bool _neverShowHint = false;
  bool _focusNotificationSettings = false;
  Timer? _hintTimer;

  String _hintKey(String uid) => 'notification_hint_dismissed_$uid';

  Future<void> _checkNotificationHint() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_hintKey(uid)) == true) return;
      final enabled = await FcmService.isNotificationsEnabled();
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid ||
          selectedIndex != 0 || enabled) return;
      setState(() => _showNotificationHint = true);
    } catch (e) {
      debugPrint('Notification hint check: $e');
    }
  }

  Future<void> _dismissNotificationHint() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final never = _neverShowHint;
    setState(() => _showNotificationHint = false);
    if (never && uid != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_hintKey(uid), true);
      } catch (e) {
        debugPrint('Notification hint preference: $e');
      }
    }
  }

  Future<void> _enableFromHint() async {
    await _dismissNotificationHint();
    if (!mounted) return;
    setState(() {
      _focusNotificationSettings = true;
      selectedIndex = 3;
    });
  }

  Widget _notificationHint(bool desktop) {
    final width = math.min(310.0, MediaQuery.sizeOf(context).width - 32);
    const surface = Color(0xFF2857D9);
    final card = Material(
      color: surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(color: Colors.white24,
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.notifications_active_outlined, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text('Enable notifications', style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
                IconButton(tooltip: 'Close', onPressed: _dismissNotificationHint,
                    icon: Icon(Icons.close, color: Colors.white, size: 20)),
              ]),
              const SizedBox(height: 10),
              Text('Never miss appointment reminders and announcements.',
                  style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: _enableFromHint,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white,
                    foregroundColor: surface, shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9))),
                child: const Text('Enable notifications'),
              )),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _neverShowHint,
                activeColor: Colors.white,
                checkColor: surface,
                side: const BorderSide(color: Colors.white, width: 1.5),
                onChanged: (value) => setState(() => _neverShowHint = value ?? false),
                title: const Text('Never show again', style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
    return CompositedTransformFollower(
      link: _profileLink,
      showWhenUnlinked: false,
      targetAnchor: desktop ? Alignment.centerRight : Alignment.topRight,
      followerAnchor: desktop ? Alignment.centerLeft : Alignment.bottomRight,
      offset: desktop ? const Offset(8, 0) : const Offset(-8, 0),
      child: desktop
          ? Row(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
          Padding(padding: const EdgeInsets.only(left: 28), child: card),
          Positioned(left: 0, child: CustomPaint(size: const Size(30, 32), painter: _HintArrow(const Color(0xFF2857D9), true))),
        ]),
      ])
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end,
        children: [card, Padding(padding: const EdgeInsets.only(right: 22),
            child: CustomPaint(size: const Size(26, 16), painter: _HintArrow(const Color(0xFF2857D9), false)))],
      ),
    );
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
    _hintTimer = Timer(const Duration(seconds: 2), _checkNotificationHint);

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
    _hintTimer?.cancel();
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
      _focusNotificationSettings = false;
      _showNotificationHint = false;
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

    DateTime selectedDate = now;
    DateTime focusedDate = now;

    final Map<String, String> disabledDates = {};
    final Set<String> appointmentDates = {};

    const red = Color(0xFFDC2626);
    const green = Color(0xFF16A34A);

    String dateKey(DateTime date) {
      return '${date.year}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }

    // ==========================================
    // LOAD CALENDAR DATA
    // ==========================================

    try {
      final disabled = await ApiService.getDisabledDates();

      for (final item in disabled) {
        final date = item['date']?.toString();

        if (date != null && item['disabled'] == true) {
          disabledDates[date] =
              item['reason']?.toString() ??
                  'Registrar unavailable';
        }
      }

      final appointments =
      await ApiService.getMyAppointments();

      for (final item in appointments) {
        if (item is! Map) continue;

        final appointment =
        Map<String, dynamic>.from(item);

        final status = (
            appointment['status'] ?? ''
        ).toString().trim().toLowerCase();

        if (status != 'confirmed') continue;

        final date = parseAppointmentDate(appointment);

        if (date != null) {
          appointmentDates.add(dateKey(date));
        }
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to load calendar data. Please try again.',
          ),
        ),
      );

      return;
    }

    if (!mounted) return;

    // ==========================================
    // CALENDAR DIALOG
    // ==========================================

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {

            final monthlyDisabledDates =
            disabledDates.entries.where((entry) {
              final date = DateTime.tryParse(entry.key);

              return date != null &&
                  date.year == focusedDate.year &&
                  date.month == focusedDate.month;
            }).toList()
              ..sort(
                    (a, b) => a.key.compareTo(b.key),
              );

            // CUSTOM CALENDAR DATE DESIGN

            Widget buildCalendarDay(DateTime day) {
              final key = dateKey(day);

              final isDisabled =
              disabledDates.containsKey(key);

              final hasAppointment =
              appointmentDates.contains(key);

              final isSelected =
              isSameDay(selectedDate, day);

              final isToday =
              isSameDay(now, day);

              Color dayBackground = Colors.transparent;
              Color textColor = navy;

              // Disabled dates have higher priority.
              if (isDisabled) {
                dayBackground = red;
                textColor = Colors.white;
              } else if (hasAppointment) {
                dayBackground = green;
                textColor = Colors.white;
              } else if (isSelected) {
                dayBackground = const Color(0xFF2857D9);
                textColor = Colors.white;
              } else if (isToday) {
                dayBackground = lightBlue;
                textColor = blue;
              }

              return Center(
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: dayBackground,
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(
                      color: blue,
                      width: 2,
                    )
                        : null,
                  ),
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: isSelected ||
                          isDisabled ||
                          hasAppointment
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }

            return Dialog(
              backgroundColor: cardBackground,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [

                      // ==================================
                      // GRADIENT HEADER
                      // ==================================

                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: primaryGradient,
                        ),
                        padding: const EdgeInsets.fromLTRB(
                          20, 14, 10, 14,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_outlined,
                              color: Colors.white,
                              size: 24,
                            ),

                            const SizedBox(width: 12),

                            const Expanded(
                              child: Text(
                                'Calendar',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            IconButton(
                              tooltip: 'Close calendar',
                              onPressed: () {
                                Navigator.pop(dialogContext);
                              },
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ==================================
                      // CALENDAR
                      // ==================================

                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: TableCalendar(
                          firstDay: DateTime(2020),
                          lastDay: DateTime(2100, 12, 31),
                          focusedDay: focusedDate,

                          calendarFormat: CalendarFormat.month,

                          availableCalendarFormats: const {
                            CalendarFormat.month: 'Month',
                          },

                          selectedDayPredicate: (day) {
                            return isSameDay(
                              selectedDate,
                              day,
                            );
                          },

                          onDaySelected: (
                              selectedDay,
                              focusedDay,
                              ) {
                            setDialogState(() {
                              selectedDate = selectedDay;
                              focusedDate = focusedDay;
                            });
                          },

                          onPageChanged: (focusedDay) {
                            setDialogState(() {
                              focusedDate = focusedDay;
                            });
                          },

                          rowHeight: 42,
                          daysOfWeekHeight: 28,

                          headerStyle: HeaderStyle(
                            formatButtonVisible: false,
                            titleCentered: true,
                            titleTextStyle: TextStyle(
                              color: navy,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            leftChevronIcon: Icon(
                              Icons.chevron_left,
                              color: muted,
                            ),
                            rightChevronIcon: Icon(
                              Icons.chevron_right,
                              color: muted,
                            ),
                          ),

                          daysOfWeekStyle: DaysOfWeekStyle(
                            weekdayStyle: TextStyle(
                              color: muted,
                            ),
                            weekendStyle: TextStyle(
                              color: muted,
                            ),
                          ),

                          calendarStyle: const CalendarStyle(
                            outsideDaysVisible: false,
                          ),

                          calendarBuilders: CalendarBuilders(
                            defaultBuilder: (
                                context, day, focusedDay,
                                ) {
                              return buildCalendarDay(day);
                            },

                            todayBuilder: (
                                context, day, focusedDay,
                                ) {
                              return buildCalendarDay(day);
                            },

                            selectedBuilder: (
                                context, day, focusedDay,
                                ) {
                              return buildCalendarDay(day);
                            },
                          ),
                        ),
                      ),

                      // ==================================
                      // CALENDAR LEGEND
                      // ==================================

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Wrap(
                          spacing: 18,
                          runSpacing: 10,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  color: red,
                                  size: 12,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Disabled date',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),

                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  color: green,
                                  size: 12,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'My appointment',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // ==================================
                      // DISABLED DATES SECTION
                      // ==================================

                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(
                          18, 8, 18, 18,
                        ),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF39252F)
                              : const Color(0xFFFEF2F2),
                          borderRadius:
                          BorderRadius.circular(12),
                          border: Border.all(
                            color: red.withOpacity(0.20),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.event_busy_outlined,
                                  color: isDark
                                      ? const Color(0xFFFCA5A5)
                                      : red,
                                  size: 22,
                                ),

                                const SizedBox(width: 10),

                                Expanded(
                                  child: Text(
                                    'Disabled Dates',
                                    style: TextStyle(
                                      color: isDark
                                          ? const Color(0xFFFCA5A5)
                                          : red,
                                      fontSize: 15,
                                      fontWeight:
                                      FontWeight.bold,
                                    ),
                                  ),
                                ),

                                Text(
                                  '${monthlyDisabledDates.length}',
                                  style: TextStyle(
                                    color: muted,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            if (monthlyDisabledDates.isEmpty)
                              Text(
                                'No disabled dates this month.',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                ),
                              ),

                            ...monthlyDisabledDates.map(
                                  (entry) {
                                final date =
                                DateTime.parse(entry.key);

                                return Padding(
                                  padding:
                                  const EdgeInsets.only(
                                    bottom: 12,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(
                                          top: 5,
                                        ),
                                        child: Icon(
                                          Icons.circle,
                                          color: red,
                                          size: 9,
                                        ),
                                      ),

                                      const SizedBox(width: 10),

                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              MaterialLocalizations.of(
                                                context,
                                              ).formatFullDate(date),
                                              style: TextStyle(
                                                color: navy,
                                                fontSize: 13,
                                                fontWeight:
                                                FontWeight.bold,
                                              ),
                                            ),

                                            const SizedBox(height: 4),

                                            Text(
                                              entry.value,
                                              style: TextStyle(
                                                color: muted,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      // ==================================
                      // CLOSE BUTTON
                      // ==================================

                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          18, 0, 18, 18,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                              const Color(0xFF2857D9),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding:
                              const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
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
    Color? customBackground,
    Color? customBorder,
    Gradient? customGradient,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: customGradient == null
            ? customBackground ?? cardBackground
            : null,
        gradient: customGradient,
        borderRadius: BorderRadius.circular(
          isDesktop ? 16 : 20,
        ),
        border: Border.all(
          color: customBorder ?? borderColor,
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
      const Color(0xFFA9DDF8),
      const Color(0xFFE8F7FF),
    ];

    Color iconColor = const Color(0xFF0369A1);

    // INDIVIDUAL TILE COLORS
    switch (title) {
      case 'Request Documents':
        gradientColors = [
          const Color(0xFFA9DDF8),
          const Color(0xFFE8F7FF),
        ];
        iconColor = const Color(0xFF0369A1);
        break;

      case 'View Announcements':
        gradientColors = [
          const Color(0xFFF8C99B),
          const Color(0xFFFFF2E2),
        ];
        iconColor = const Color(0xFFC2410C);
        break;

      case 'My Requests':
        gradientColors = [
          const Color(0xFFAEE9C7),
          const Color(0xFFE9FAEF),
        ];
        iconColor = const Color(0xFF15803D);
        break;

      case 'Calendar':
      case 'School Calendar':
        gradientColors = [
          const Color(0xFFD0C0FA),
          const Color(0xFFF4EEFF),
        ];
        iconColor = const Color(0xFF7C3AED);
        break;
    }

    // Dark variants preserve each shortcut's original color identity.
    if (isDark) {
      switch (title) {
        case 'View Announcements':
          gradientColors = const [Color(0xFF50321F), Color(0xFF30251F)];
          iconColor = const Color(0xFFFDBA74);
          break;
        case 'My Requests':
          gradientColors = const [Color(0xFF174B3D), Color(0xFF172F2B)];
          iconColor = const Color(0xFF86EFAC);
          break;
        case 'Calendar':
        case 'School Calendar':
          gradientColors = const [Color(0xFF403166), Color(0xFF27233E)];
          iconColor = const Color(0xFFC4B5FD);
          break;
        default:
          gradientColors = const [Color(0xFF194660), Color(0xFF192D42)];
          iconColor = const Color(0xFF7DD3FC);
      }
    }

    final radius = BorderRadius.circular(
      isDesktop ? 16 : 20,
    );

    return _FlowingGradient(
        duration: const Duration(seconds: 13),
        builder: (phase) => Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: iconColor.withOpacity(isDark ? 0.32 : 0.20),
              width: 1.0,
            ),
          ),

          // GRADIENT TILE BACKGROUND
          child: Ink(
            decoration: BoxDecoration(
              gradient: _travelingGlowGradient(gradientColors, phase, isDark),
              borderRadius: radius,
            ),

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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: isDesktop ? 48 : 52,
                          height: isDesktop ? 48 : 52,
                          decoration: BoxDecoration(
                            color: isDark ? iconColor.withOpacity(0.12) : Colors.white.withOpacity(0.72),
                            border: Border.all(color: iconColor.withOpacity(isDark ? 0.25 : 0.12)),
                            borderRadius:
                            BorderRadius.circular(14),
                          ),
                          child: Icon(
                            icon,
                            color: iconColor,
                            size: isDesktop ? 25 : 28,
                          ),
                        ),

                        Icon(Icons.arrow_outward_rounded,
                            size: 16, color: iconColor.withOpacity(0.85)),
                      ],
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
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: navy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }

  // ==========================================
  // MOBILE AT A GLANCE CARD
  // ==========================================

  LinearGradient? glanceGradient(String label) {
    final List<Color> colors;
    if (label.startsWith('Upcoming appointment')) {
      colors = isDark
          ? const [Color(0xFF164536), Color(0xFF19352D)]
          : const [Color(0xFFBBF7D0), Color(0xFFE9FBE4)];
    } else if (label == 'Latest announcement') {
      colors = isDark
          ? const [Color(0xFF542B16), Color(0xFF38251D)]
          : const [Color(0xFFFED7AA), Color(0xFFFFF1D6)];
    } else {
      return null;
    }
    return LinearGradient(
      colors: colors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  Color glanceIconColor(String label) {
    if (label.startsWith('Upcoming appointment')) {
      return isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);
    }
    if (label == 'Latest announcement') {
      return isDark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C);
    }
    return blue;
  }

  Color glanceIconBackground(String label) {
    if (label.startsWith('Upcoming appointment')) {
      return isDark ? const Color(0xFF14532D) : const Color(0xFFF0FDF4);
    }
    if (label == 'Latest announcement') {
      return isDark ? const Color(0xFF7C2D12) : const Color(0xFFFFF7ED);
    }
    return softIconBackground;
  }

  Widget mobileGlanceCard({
    required IconData icon,
    required String label,
    required String title,
    required String subtitle,
    String? status,
    VoidCallback? onTap,
  }) {
    return Material(
      color: glanceGradient(label) == null ? cardBackground : Colors.transparent,

      clipBehavior: Clip.antiAlias,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: label.startsWith('Upcoming appointment')
              ? (isDark
              ? const Color(0xFF285440)
              : const Color(0xFFA9F3BC))
              : borderColor,
          width: 1.5,
        ),
      ),
      child: Ink(
        decoration: BoxDecoration(
          gradient: glanceGradient(label),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [

              // FULL-WIDTH CARD HEADER
              Ink(
                width: double.infinity,
                color: Colors.transparent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: glanceIconColor(label),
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
        padding: const EdgeInsets.all(20),

        customGradient: glanceGradient(label),

        customBorder: label.startsWith('Upcoming appointment')
            ? (isDark
            ? const Color(0xFF285440)
            : const Color(0xFFD8ECDF))
            : null,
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
                    color: glanceIconBackground(label),
                    borderRadius:
                    BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: glanceIconColor(label),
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

    final item = Padding(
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
    return index == 3 ? CompositedTransformTarget(link: _profileLink, child: item) : item;
  }

  // ==========================================
  // DESKTOP SIDEBAR
  // ==========================================

  Widget buildSidebar() {
    return _FlowingGradient(builder: (phase) => Container(
      width: 245,
      decoration: BoxDecoration(
        gradient: _auroraGradient(phase),
      ),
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
                color: const Color(0xFF2F5CDA),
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
                          color: Color(0xFFD5676C),
                          size: 22,
                        ),

                        SizedBox(width: 14),

                        Text(
                          'Log Out',
                          style: TextStyle(
                            color: Color(0xFFD5676C),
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
    ));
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

    final item = InkWell(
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
    );
    return Expanded(child: index == 3 ? CompositedTransformTarget(link: _profileLink, child: item) : item);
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
    return _FlowingGradient(
        duration: const Duration(seconds: 7),
        builder: (phase) => Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: _breathingGradient(primaryGradient, phase),
          ),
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
        ));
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

  Widget buildStudentInfo(bool isDesktop) {
    return dashboardCard(
      isDesktop: isDesktop,
      padding: EdgeInsets.all(
        isDesktop ? 20 : 20,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [

          // STUDENT ID AND NAME
          Text(
            '${widget.studentId} · '
                '${widget.studentName}',
            softWrap: true,
            style: TextStyle(
              fontSize: isDesktop ? 18 : 16,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),

          const SizedBox(height: 12),

          // COURSE AND YEAR LEVEL
          Text(
            '${widget.studentCourse} · '
                '${widget.studentYear}',
            softWrap: true,
            style: TextStyle(
              fontSize: isDesktop ? 14 : 13,
              color: muted,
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
          focusNotificationSettings: _focusNotificationSettings,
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

    return Stack(children: [
      Scaffold(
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
      ),
      if (_showNotificationHint && selectedIndex == 0)
        Positioned.fill(child: Align(alignment: Alignment.topLeft, child: _notificationHint(isDesktop))),
    ]);
  }
}


// Animates only the selected gradient surfaces, not the whole screen.
class _FlowingGradient extends StatefulWidget {
  final Widget Function(double phase) builder;
  final Duration duration;
  const _FlowingGradient({
    required this.builder,
    this.duration = const Duration(seconds: 10),
  });

  @override
  State<_FlowingGradient> createState() => _FlowingGradientState();
}

class _FlowingGradientState extends State<_FlowingGradient>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations || !TickerMode.of(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => widget.builder(_controller.value),
  );
}

// Enhanced mobile breathing: smooth, visible color changes.
Gradient _breathingGradient(LinearGradient gradient, double phase) {
  final breath = (1.0 - math.cos(phase * 2 * math.pi)) / 2.0;
  return LinearGradient(
    colors: gradient.colors.map((color) =>
    Color.lerp(color, const Color(0xFF102C78), breath * 0.55)!
    ).toList(),
    stops: gradient.stops,
    begin: gradient.begin,
    end: gradient.end,
    tileMode: gradient.tileMode,
    transform: gradient.transform,
  );
}

Gradient _auroraGradient(double phase) {
  final angle = phase * 2 * math.pi;

  return LinearGradient(
    begin: Alignment(
      math.sin(angle) * 1.2,
      -1.0 + math.cos(angle) * 0.5,
    ),
    end: Alignment(
      -math.sin(angle) * 1.2,
      1.0 - math.cos(angle) * 0.5,
    ),
    colors: const [
      Color(0xFF102C78),
      Color(0xFF2857D9),
      Color(0xFF1685C9),
      Color(0xFF3276ED),
      Color(0xFF183C9E),
    ],
    stops: [
      0.0,
      0.25 + math.sin(angle) * 0.08,
      0.50 + math.cos(angle) * 0.08,
      0.75 + math.sin(angle) * 0.08,
      1.0,
    ],
  );
}

// Subtle white glow travels clockwise along the four corners.
Gradient _travelingGlowGradient(
    List<Color> colors,
    double phase,
    bool isDark,
    ) {
  const corners = [
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomRight,
    Alignment.bottomLeft,
    Alignment.topLeft,
  ];
  final position = (phase % 1.0) * 4;
  final segment = position.floor();
  final center = Alignment.lerp(
    corners[segment], corners[segment + 1], position - segment,
  )!;
  final base = Color.lerp(colors.first, colors.last, 0.20)!;
  return RadialGradient(
    center: center,
    radius: 1.4,
    colors: [
      Color.lerp(base, Colors.white, isDark ? 0.07 : 0.30)!,
      Color.lerp(base, Colors.white, isDark ? 0.025 : 0.12)!,
      colors.last,
    ],
    stops: const [0.0, 0.30, 1.0],
  );
}

class _HintArrow extends CustomPainter {
  final Color color;
  final bool desktop;
  _HintArrow(this.color, this.desktop);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (desktop) {
      path.moveTo(0, size.height / 2);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width / 2, size.height);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _HintArrow oldDelegate) =>
      color != oldDelegate.color || desktop != oldDelegate.desktop;
}
