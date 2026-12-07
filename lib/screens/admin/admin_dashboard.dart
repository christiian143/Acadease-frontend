import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../acadease_logo.dart';
import 'admin_appointment_tracker.dart';
import 'admin_schedule_manager.dart';
import 'admin_appointments_screen.dart';
import 'admin_announcements.dart';
import 'admin_activity_log_screen.dart';

import '../../theme/admin_theme.dart';
import '../../theme/theme_controller.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // ================= CONFIGURATION =================

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://acadease-backend.onrender.com',
  );

  AdminTheme get adminTheme => AdminTheme.of(context);

  bool get isDark => adminTheme.isDark;

  Color get background => adminTheme.background;
  Color get cardColor => adminTheme.cardColor;
  Color get green => adminTheme.green;
  Color get brightGreen => adminTheme.brightGreen;
  Color get border => adminTheme.border;
  Color get muted => adminTheme.muted;
  Color get textPrimary => adminTheme.textPrimary;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  StreamSubscription<User?>? _authSubscription;
  Timer? _clockTimer;
  Timer? _refreshTimer;

  bool isCheckingAccess = true;
  bool isAuthorized = false;
  bool isSuperAdmin = false;
  bool isSigningOut = false;
  bool isRedirecting = false;
  bool isLoadingStats = false;
  bool isLoadingSlots = false;

  int verificationVersion = 0;
  int selectedIndex = 0;
  int slotRequestVersion = 0;

  DateTime currentDateTime = DateTime.now();
  DateTime selectedSlotDate = DateTime.now();

  String? statsError;
  String? slotsError;

  Map<String, dynamic> dashboardStats = {};
  Map<String, dynamic> availabilityData = {};

  final List<Map<String, dynamic>> navigation = [
    {
      'title': 'Dashboard',
      'icon': Icons.home_outlined,
    },
    {
      'title': 'Schedule manager',
      'icon': Icons.calendar_month_outlined,
    },
    {
      'title': 'Appointments',
      'icon': Icons.access_time_outlined,
    },
    {
      'title': 'Announcements',
      'icon': Icons.campaign_outlined,
    },
  ];

  // ================= DATA HELPERS =================

  int stat(String key) {
    final value = dashboardStats[key];
    return value is num ? value.toInt() : 0;
  }

  Map<String, dynamic> get statuses {
    final value = dashboardStats['appointment_status'];
    return value is Map
        ? Map<String, dynamic>.from(value)
        : {};
  }

  int statusCount(String key) {
    final value = statuses[key];
    return value is num ? value.toInt() : 0;
  }

  List<Map<String, dynamic>> get bookingRows {
    final value = dashboardStats['bookings_next_7_days'];

    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<Map<String, dynamic>> get nextAppointmentRows {
    final value = dashboardStats['next_appointments'];

    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<Map<String, dynamic>> get slotRows {
    final value = availabilityData['slots'];

    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String textValue(dynamic value) {
    return value?.toString() ?? '';
  }

  int numberValue(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String displayDate(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December',
    ];

    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String weekdayFor(String dateString) {
    final parsed = DateTime.tryParse(dateString);
    if (parsed == null) return '—';

    const days = [
      'Mon', 'Tue', 'Wed', 'Thu',
      'Fri', 'Sat', 'Sun',
    ];

    return days[parsed.weekday - 1];
  }

  String get currentDate {
    const weekdays = [
      'Monday', 'Tuesday', 'Wednesday',
      'Thursday', 'Friday', 'Saturday', 'Sunday',
    ];

    return '${weekdays[currentDateTime.weekday - 1]}, '
        '${displayDate(currentDateTime)}';
  }

  String get currentTime {
    final hour = currentDateTime.hour;
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final period = hour >= 12 ? 'PM' : 'AM';

    return '${displayHour.toString().padLeft(2, '0')}:'
        '${currentDateTime.minute.toString().padLeft(2, '0')}:'
        '${currentDateTime.second.toString().padLeft(2, '0')} '
        '$period';
  }

  // ================= INITIALIZATION =================

  @override
  void initState() {
    super.initState();

    _authSubscription = _auth.authStateChanges().listen(
          (user) {
        if (isSigningOut || isRedirecting) return;

        if (user == null) {
          redirectToLogin();
        } else {
          verifyAdminAccess(user);
        }
      },
      onError: (Object error) {
        redirectToLogin();
      },
    );

    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        if (!mounted || !isAuthorized) return;

        setState(() {
          currentDateTime = DateTime.now();
        });
      },
    );

    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
          (_) {
        if (!mounted || !isAuthorized || selectedIndex != 0) {
          return;
        }

        loadDashboardStats();
        loadAvailableSlots();
      },
    );
  }

  // ================= AUTHENTICATION =================

  Future<void> verifyAdminAccess(User user) async {
    if (!mounted) return;
    final version = ++verificationVersion;

    setState(() {
      isAuthorized = false;
      isCheckingAccess = true;

    });

    try {
      final result = await user.getIdTokenResult(true);

      if (!mounted ||
          isRedirecting ||
          isSigningOut ||
          version != verificationVersion) {
        return;
      }

      if (_auth.currentUser?.uid != user.uid) {
        redirectToLogin();
        return;
      }

      if (result.claims?['admin'] != true) {
        await denyAccess();
        return;
      }

      setState(() {
        isAuthorized = true;
        isCheckingAccess = false;

        isSuperAdmin = result.claims?['super_admin'] == true;

        if (!isSuperAdmin && selectedIndex == 4) {
          selectedIndex = 0;
        }
      });

      await Future.wait([
        loadDashboardStats(),
        loadAvailableSlots(),
      ]);
    } catch (error) {
      debugPrint('Admin verification failed: $error');

      if (mounted && version == verificationVersion) {
        await denyAccess();
      }
    }
  }

  Future<void> denyAccess() async {
    if (isRedirecting || isSigningOut) return;

    isSigningOut = true;
    verificationVersion++;

    try {
      await _auth.signOut();
    } catch (error) {
      debugPrint('Sign-out error: $error');
    }

    if (mounted) redirectToLogin();
  }

  void redirectToLogin() {
    if (!mounted || isRedirecting) return;

    isRedirecting = true;

    Navigator.of(context).pushNamedAndRemoveUntil(
      '/admin/login',
          (route) => false,
    );
  }

  Future<void> confirmSignOut() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cardColor,
        title: Text(
          'Confirm Logout',
          style: TextStyle(color: textPrimary),
        ),
        content: Text(
          'Are you sure you want to log out of Acadease?',
          style: TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel', style: TextStyle(color: brightGreen)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      await signOut();
    }
  }

  Future<void> signOut() async {
    if (isSigningOut || isRedirecting) return;

    isSigningOut = true;
    verificationVersion++;

    try {
      await _auth.signOut();

      if (mounted) redirectToLogin();
    } catch (error) {
      debugPrint('Sign-out error: $error');

      isSigningOut = false;

      if (!mounted) return;

      final user = _auth.currentUser;

      if (user != null) {
        await verifyAdminAccess(user);
      } else {
        redirectToLogin();
      }
    }
  }

  // ================= DASHBOARD API =================

  Future<void> loadDashboardStats() async {
    if (!mounted ||
        !isAuthorized ||
        isLoadingStats ||
        isSigningOut) {
      return;
    }

    setState(() {
      isLoadingStats = true;
      statsError = null;
    });

    try {
      final user = _auth.currentUser;

      if (user == null) {
        redirectToLogin();
        return;
      }

      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Firebase authentication token missing.');
      }

      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/dashboard/stats'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to load dashboard '
              '(HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid dashboard API response.');
      }

      if (!mounted || !isAuthorized) return;

      setState(() {
        dashboardStats = decoded;
      });
    } catch (error) {
      debugPrint('Dashboard API error: $error');

      if (mounted) {
        setState(() {
          statsError = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoadingStats = false;
        });
      }
    }
  }

  // ================= AVAILABLE SLOTS API =================

  Future<void> loadAvailableSlots() async {
    if (!mounted || !isAuthorized || isSigningOut) return;

    final version = ++slotRequestVersion;
    final requestedDate = dateKey(selectedSlotDate);

    setState(() {
      isLoadingSlots = true;
      slotsError = null;
    });

    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw Exception('Admin session is missing.');
      }

      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Authentication token missing.');
      }

      final uri = Uri.parse(
        '$apiBaseUrl/appointments/availability',
      ).replace(
        queryParameters: {
          'appointment_date': requestedDate,
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception(
          'Unable to load slots '
              '(HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid availability response.');
      }

      if (!mounted || version != slotRequestVersion) return;

      setState(() {
        availabilityData = decoded;
        slotsError = null;
      });
    } catch (error) {
      if (!mounted || version != slotRequestVersion) return;

      setState(() {
        availabilityData = {};
        slotsError = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && version == slotRequestVersion) {
        setState(() {
          isLoadingSlots = false;
        });
      }
    }
  }

  Future<void> selectSlotDate() async {
    final today = DateTime.now();
    final firstDate = DateTime(today.year - 1, 1, 1);
    final lastDate = DateTime(today.year + 3, 12, 31);

    final selected = await showDatePicker(
      context: context,
      initialDate: selectedSlotDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: brightGreen,
              onPrimary: isDark ? background : Colors.white,
              surface: cardColor,
              onSurface: textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selected == null || !mounted) return;

    setState(() {
      selectedSlotDate = selected;
    });

    await loadAvailableSlots();
  }

  Future<void> refreshDashboard() async {
    await Future.wait([
      loadDashboardStats(),
      loadAvailableSlots(),
    ]);
  }

  // ================= NAVIGATION =================

  void changePage(int index) {
    if (!isAuthorized) return;

    // Restrict Activity Log to Super Admins.
    if (index == 4 && !isSuperAdmin) return;

    setState(() {
      selectedIndex = index;
    });

    if (index == 0) {
      refreshDashboard();
    }
  }

  Future<void> showAppearanceDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.themeMode,
          builder: (context, currentMode, child) {
            final colors = AdminTheme.of(context);

            return AlertDialog(
              backgroundColor: colors.cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                'Appearance',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 350,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.light,
                      groupValue: currentMode,
                      activeColor: colors.brightGreen,
                      secondary: Icon(
                        Icons.light_mode_outlined,
                        color: colors.textPrimary,
                      ),
                      title: Text(
                        'Light mode',
                        style: TextStyle(
                          color: colors.textPrimary,
                        ),
                      ),
                      onChanged: (mode) {
                        if (mode != null) {
                          ThemeController.setTheme(mode);
                        }
                      },
                    ),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.dark,
                      groupValue: currentMode,
                      activeColor: colors.brightGreen,
                      secondary: Icon(
                        Icons.dark_mode_outlined,
                        color: colors.textPrimary,
                      ),
                      title: Text(
                        'Dark mode',
                        style: TextStyle(
                          color: colors.textPrimary,
                        ),
                      ),
                      onChanged: (mode) {
                        if (mode != null) {
                          ThemeController.setTheme(mode);
                        }
                      },
                    ),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.system,
                      groupValue: currentMode,
                      activeColor: colors.brightGreen,
                      secondary: Icon(
                        Icons.desktop_windows_outlined,
                        color: colors.textPrimary,
                      ),
                      title: Text(
                        'System default',
                        style: TextStyle(
                          color: colors.textPrimary,
                        ),
                      ),
                      onChanged: (mode) {
                        if (mode != null) {
                          ThemeController.setTheme(mode);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: Text(
                    'Done',
                    style: TextStyle(
                      color: colors.brightGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ================= SIDEBAR =================

  Widget buildSidebar() {
    return _AdminAuroraSidebar(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 22, 12, 28),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const AcadeaseLogo(size: 38),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ACADEASE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Registrar admin',
                          style: TextStyle(
                            color: Color(0xFFB9D8CE),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            for (int i = 0; i < navigation.length; i++)
              buildSidebarItem(
                navigation[i]['icon'] as IconData,
                navigation[i]['title'] as String,
                i,
              ),

            if (isSuperAdmin)
              buildSidebarItem(
                Icons.history,
                'Activity Log',
                4,
              ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: showAppearanceDialog,
                  icon: Icon(
                    isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    size: 18,
                  ),
                  label: const Text('Appearance'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFB7E7D9),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 18,
              ),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: isSigningOut ? null : confirmSignOut,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Sign out'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFB7E7D9),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSidebarItem(
      IconData icon,
      String title,
      int index,
      ) {
    final selected = selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 4,
      ),
      child: Material(
        color: selected ? const Color(0xFF30D3A0) : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => changePage(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 13,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: selected
                      ? const Color(0xFF05291E)
                      : const Color(0xFFC5E2D7),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFF05291E)
                          : const Color(0xFFC5E2D7),
                      fontSize: 14,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ),
                if (index == 2) const AdminAppointmentDot(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================= SHARED PANEL =================

  Widget panel({
    required String title,
    required Widget child,
    double? height,
  }) {
    return Container(
      width: double.infinity,
      height: height,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          Expanded(child: child),
        ],
      ),
    );
  }

  // ================= STATISTICS =================

  Widget statCard(String number, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 5,
            height: double.infinity,
            decoration: BoxDecoration(
              color: brightGreen,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  number,
                  style: TextStyle(
                    color: brightGreen,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= BOOKINGS CHART =================

  Widget bookingsChart() {
    final rows = bookingRows;

    if (rows.isEmpty) {
      return Center(
        child: Text(
          'No booking data available',
          style: TextStyle(color: muted),
        ),
      );
    }

    final counts = rows
        .map((row) => numberValue(row['count']))
        .toList();

    final maxValue = counts.reduce(math.max);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(rows.length, (index) {
        final count = counts[index];

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: maxValue == 0
                          ? 0
                          : count / maxValue,
                      child: Container(
                        decoration: BoxDecoration(
                          color: brightGreen,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '$count',
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
                Text(
                  weekdayFor(textValue(rows[index]['date'])),
                  style: TextStyle(
                    color: muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  // ================= RECENT ADMIN ACTIVITY PANEL =================

  Widget recentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Admin session',
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _auth.currentUser?.email ?? 'Administrator',
          style: TextStyle(
            color: muted,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Admin access verified',
          style: TextStyle(
            color: brightGreen,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 15),
        ElevatedButton(
          onPressed: () => changePage(1),
          style: ElevatedButton.styleFrom(
            backgroundColor: isDark ? const Color(0xFF103D2F) : const Color(0xFFE0F2E9),
            foregroundColor: brightGreen,
            elevation: 0,
          ),
          child: Text('Open schedule manager'),
        ),
      ],
    );
  }

  // ================= APPOINTMENT STATUS CHART =================

  Widget statusChart() {
    final segments = [
      StatusSegment(
        'Confirmed',
        statusCount('confirmed'),
        const Color(0xFF12A65A),
      ),
      StatusSegment(
        'Completed',
        statusCount('completed'),
        const Color(0xFF13A8E7),
      ),
      StatusSegment(
        'Cancelled',
        statusCount('cancelled'),
        const Color(0xFFE92D2D),
      ),
      StatusSegment(
        'Missed',
        statusCount('missed'),
        const Color(0xFF94A3B8),
      ),
    ];

    final total = segments.fold<int>(
      0,
          (sum, segment) => sum + segment.count,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 450;
        final chartSize = compact ? 110.0 : 145.0;

        final chart = SizedBox(
          width: chartSize,
          height: chartSize,
          child: CustomPaint(
            painter: AppointmentDonutPainter(segments, emptyColor: border),
            child: Center(
              child: Text(
                '$total',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );

        final legend = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final segment in segments)
              statusLegend(
                segment.label,
                '${segment.count}',
                segment.color,
              ),
          ],
        );

        if (compact) {
          return Column(
            children: [
              chart,
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  child: legend,
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            chart,
            const SizedBox(width: 20),
            Expanded(child: legend),
          ],
        );
      },
    );
  }

  Widget statusLegend(
      String label,
      String count,
      Color color,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: textPrimary,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            count,
            style: TextStyle(
              color: textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ================= NEXT APPOINTMENTS =================

  Widget nextAppointments() {
    final appointments = nextAppointmentRows;

    if (appointments.isEmpty) {
      return Center(
        child: Text(
          'No upcoming appointments',
          style: TextStyle(color: muted),
        ),
      );
    }

    return ListView.separated(
      itemCount: appointments.length,
      separatorBuilder: (_, _) => Divider(
        color: border,
        height: 1,
      ),
      itemBuilder: (context, index) {
        final appointment = appointments[index];

        final name = textValue(appointment['student_name']);
        final service = textValue(appointment['service']);
        final date = textValue(appointment['date']);
        final time = textValue(appointment['time']);

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Unknown student' : name,
                      style: TextStyle(
                        color: textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      service,
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    date,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    time,
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ================= AVAILABLE SLOTS =================

  Widget availableSlotsPanel() {
    return panel(
      title: 'Available Slots',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            onPressed: selectSlotDate,
            icon: Icon(
              Icons.calendar_month_outlined,
              size: 17,
            ),
            label: Text(displayDate(selectedSlotDate)),
            style: OutlinedButton.styleFrom(
              foregroundColor: brightGreen,
              side: BorderSide(color: border),
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: isLoadingSlots
                ? Center(
              child: CircularProgressIndicator(
                color: brightGreen,
              ),
            )
                : slotsError != null
                ? Center(
              child: Text(
                slotsError!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: adminTheme.danger,
                  fontSize: 12,
                ),
              ),
            )
                : slotRows.isEmpty
                ? Center(
              child: Text(
                'No available time slots for this date.',
                style: TextStyle(color: muted),
              ),
            )
                : LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                constraints.maxWidth >= 480 ? 2 : 1;

                return GridView.builder(
                  itemCount: slotRows.length,
                  gridDelegate:
                  SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: 83,
                  ),
                  itemBuilder: (context, index) {
                    return slotCard(slotRows[index]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String formatSlotRange(String time) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
        caseSensitive: false).firstMatch(time.trim());
    if (match == null) return time;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final period = match.group(3)?.toUpperCase();
    if (minute > 59 || (period == null ? hour > 23 : hour < 1 || hour > 12)) {
      return time;
    }
    final start = period == null ? hour : hour % 12 + (period == 'PM' ? 12 : 0);
    String format(int h) {
      h %= 24;
      final displayHour = h % 12 == 0 ? 12 : h % 12;
      return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} ${h >= 12 ? 'PM' : 'AM'}';
    }
    return '${format(start)} - ${format(start + 1)}';
  }

  Widget slotCard(Map<String, dynamic> slot) {
    final time = formatSlotRange(textValue(slot['time']));
    final capacity = numberValue(slot['capacity']);
    final booked = numberValue(slot['booked']);
    final remaining = numberValue(slot['remaining']);
    final available = slot['available'] == true && remaining > 0;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: available
            ? (isDark ? const Color(0xFF103B2D) : const Color(0xFFE0F2E9))
            : (isDark ? const Color(0xFF26322E) : const Color(0xFFE9EEEB)),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: available ? brightGreen : border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  time,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$booked / $capacity booked',
                  style: TextStyle(
                    color: available ? brightGreen : muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (!available)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF52615C),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                remaining <= 0 ? 'Full' : 'Closed',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ================= SLOT SUMMARY =================

  Widget slotSummaryPanel() {
    final slots = slotRows;

    final totalCapacity = slots.fold<int>(
      0,
          (sum, slot) => sum + numberValue(slot['capacity']),
    );

    final reserved = slots.fold<int>(
      0,
          (sum, slot) => sum + numberValue(slot['booked']),
    );

    final remaining = slots.fold<int>(
      0,
          (sum, slot) {
        final available = slot['available'] == true;

        if (!available) return sum;

        return sum + math.max(
          0,
          numberValue(slot['remaining']),
        );
      },
    );

    return panel(
      title: 'Slot Summary',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            displayDate(selectedSlotDate),
            style: TextStyle(
              color: muted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 17),

          if (isLoadingSlots)
            Expanded(
              child: Center(
                child: CircularProgressIndicator(
                  color: brightGreen,
                ),
              ),
            )
          else if (slotsError != null)
            Expanded(
              child: Center(
                child: Text(
                  'Slot summary unavailable.',
                  style: TextStyle(color: muted),
                ),
              ),
            )
          else ...[
              summaryRow(
                'Available Slots',
                remaining,
                Icons.event_available_outlined,
                (isDark ? const Color(0xFF103B2D) : const Color(0xFFE0F2E9)),
                brightGreen,
              ),
              const SizedBox(height: 12),
              summaryRow(
                'Reserved Slots',
                reserved,
                Icons.event_note_outlined,
                (isDark ? const Color(0xFF263A34) : const Color(0xFFE9EEEB)),
                textPrimary,
              ),
              const SizedBox(height: 12),
              summaryRow(
                'Total Capacity',
                totalCapacity,
                Icons.grid_view_rounded,
                (isDark ? const Color(0xFF263A34) : const Color(0xFFE9EEEB)),
                textPrimary,
              ),
            ],
        ],
      ),
    );
  }

  Widget summaryRow(
      String label,
      int value,
      IconData icon,
      Color tileColor,
      Color foreground,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 13),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 14,
              ),
            ),
          ),
          Text(
            '$value',
            style: TextStyle(
              color: foreground,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ================= DASHBOARD HEADER =================

  Widget buildDateTimeDisplay() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_today_outlined,
            color: muted,
            size: 15,
          ),
          const SizedBox(width: 9),
          Text(
            '$currentDate  •  $currentTime',
            style: TextStyle(
              color: muted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget dashboardHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 7),
                  Text(
                    'Dashboard',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            buildDateTimeDisplay(),
            const SizedBox(width: 12),
            IconButton(
              tooltip: 'Refresh dashboard',
              onPressed: isLoadingStats || isLoadingSlots
                  ? null
                  : refreshDashboard,
              icon: Icon(
                Icons.refresh,
                color: brightGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),
        Text(
          'Good day, Administrator. Here is what is '
              'happening at the registrar today.',
          style: TextStyle(
            color: muted,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  // ================= DASHBOARD CONTENT =================

  Widget dashboardContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          dashboardHeader(),

          if (isLoadingStats) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              color: brightGreen,
              backgroundColor: cardColor,
            ),
          ],

          if (statsError != null) ...[
            const SizedBox(height: 12),
            Text(
              'Unable to refresh dashboard: $statsError',
              style: TextStyle(
                color: adminTheme.danger,
                fontSize: 12,
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Statistics cards
          SizedBox(
            height: 120,
            child: Row(
              children: [
                Expanded(
                  child: statCard(
                    '${stat('today_appointments')}',
                    "Today's appointments",
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: statCard(
                    '${stat('upcoming_appointments')}',
                    'Upcoming appointments',
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: statCard(
                    '${stat('active_closures')}',
                    'Active closures',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // Bookings and recent admin activity
          SizedBox(
            height: 210,
            child: Row(
              children: [
                Expanded(
                  child: panel(
                    title: 'Bookings, next 7 days',
                    child: bookingsChart(),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: panel(
                    title: 'Recent admin activity',
                    child: recentActivity(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // Status and upcoming appointments
          SizedBox(
            height: 385,
            child: Row(
              children: [
                Expanded(
                  child: panel(
                    title: 'Appointments by status',
                    child: statusChart(),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: panel(
                    title: 'Next appointments',
                    child: nextAppointments(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // NEW: Available slots and slot summary
          SizedBox(
            height: 365,
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: availableSlotsPanel(),
                ),
                const SizedBox(width: 15),
                Expanded(
                  flex: 5,
                  child: slotSummaryPanel(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }

  // ================= LOADING SCREEN =================

  Widget buildLoadingScreen() {
    return Scaffold(
      backgroundColor: background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: brightGreen),
            SizedBox(height: 20),
            Text(
              'Verifying administrator access...',
              style: TextStyle(
                color: textPrimary,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= DISPOSE =================

  @override
  void dispose() {
    verificationVersion++;
    slotRequestVersion++;

    _authSubscription?.cancel();
    _clockTimer?.cancel();
    _refreshTimer?.cancel();

    super.dispose();
  }

  // ================= MAIN BUILD =================

  @override
  Widget build(BuildContext context) {
    if (isCheckingAccess || !isAuthorized) {
      return buildLoadingScreen();
    }

    final width = MediaQuery.of(context).size.width;

    if (width < 800) {
      return Scaffold(
        backgroundColor: background,
        body: Center(
          child: Text(
            'Admin Portal is only available on desktop.',
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: background,
      body: Row(
        children: [
          buildSidebar(),
          Expanded(
            child: selectedIndex == 1
                ? const AdminScheduleManager()
                : selectedIndex == 2
                ? const AdminAppointmentsScreen()
                : selectedIndex == 3
                ? const AdminAnnouncements()
                : selectedIndex == 4 && isSuperAdmin
                ? const AdminActivityLogScreen()
                : dashboardContent(),
          ),
        ],
      ),
    );
  }
}

// ================= STATUS SEGMENT =================

class StatusSegment {
  final String label;
  final int count;
  final Color color;

  const StatusSegment(
      this.label,
      this.count,
      this.color,
      );
}

// ================= DONUT CHART PAINTER =================

class AppointmentDonutPainter extends CustomPainter {
  final List<StatusSegment> segments;

  final Color emptyColor;

  AppointmentDonutPainter(this.segments, {this.emptyColor = const Color(0xFF344D4C)});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius =
        math.min(size.width, size.height) / 2 - 12;

    const strokeWidth = 20.0;

    final total = segments.fold<int>(
      0,
          (sum, segment) => sum + segment.count,
    );

    final circleRect = Rect.fromCircle(
      center: center,
      radius: radius,
    );

    if (total == 0) {
      final emptyPaint = Paint()
        ..color = emptyColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;

      canvas.drawCircle(
        center,
        radius,
        emptyPaint,
      );

      return;
    }

    double startAngle = -math.pi / 2;

    for (final segment in segments) {
      if (segment.count <= 0) continue;

      final sweepAngle =
          (segment.count / total) * 2 * math.pi;

      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;

      canvas.drawArc(
        circleRect,
        startAngle,
        sweepAngle,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(
      covariant AppointmentDonutPainter oldDelegate,
      ) {
    return true;
  }
}

// ================= ANIMATED ADMIN SIDEBAR =================

class _AdminAuroraSidebar extends StatefulWidget {
  final Widget child;

  const _AdminAuroraSidebar({required this.child});

  @override
  State<_AdminAuroraSidebar> createState() => _AdminAuroraSidebarState();
}

class _AdminAuroraSidebarState extends State<_AdminAuroraSidebar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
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
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final angle = _controller.value * 2 * math.pi;
        return Container(
          width: 248,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(math.sin(angle) * 1.2,
                  -1.0 + math.cos(angle) * 0.5),
              end: Alignment(-math.sin(angle) * 1.2,
                  1.0 - math.cos(angle) * 0.5),
              colors: const [
                Color(0xFF063C30),
                Color(0xFF08765B),
                Color(0xFF0D8068),
                Color(0xFF075445),
                Color(0xFF063C30),
              ],
              stops: [
                0.0,
                0.25 + math.sin(angle) * 0.08,
                0.50 + math.cos(angle) * 0.08,
                0.75 + math.sin(angle) * 0.08,
                1.0,
              ],
            ),
          ),
          child: child,
        );
      },
    );
  }
}

