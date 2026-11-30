import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../theme/admin_theme.dart';

class AdminScheduleManager extends StatefulWidget {
  const AdminScheduleManager({super.key});

  @override
  State<AdminScheduleManager> createState() =>
      _AdminScheduleManagerState();
}

class _AdminScheduleManagerState extends State<AdminScheduleManager> {
  // ================= API =================

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://acadease-backend.onrender.com',
  );

  // Expected backend routes:
  //
  // GET  /admin/schedule/settings
  // PUT  /admin/schedule/settings
  //
  // GET  /admin/schedule/dates
  // PUT  /admin/schedule/dates/YYYY-MM-DD/capacity
  //
  // PUT  /admin/schedule/dates/YYYY-MM-DD/availability
  //
  // These endpoints must be implemented in FastAPI.

  // ================= COLORS =================

  AdminTheme get adminTheme => AdminTheme.of(context);
  bool get isDark => adminTheme.isDark;
  Color get background => adminTheme.background;
  Color get cardColor => adminTheme.cardColor;
  Color get inputColor => adminTheme.inputBackground;
  Color get border => adminTheme.border;
  Color get green => adminTheme.green;
  Color get brightGreen => adminTheme.brightGreen;
  Color get muted => adminTheme.muted;
  Color get textPrimary => adminTheme.textPrimary;
  Color get softGreen => isDark ? const Color(0xFF103D2F) : const Color(0xFFE0F2E9);
  Color get errorBackground => isDark ? const Color(0xFF40211F) : const Color(0xFFFEE2E2);
  Color get errorText => isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB91C1C);
  Color get emptyCell => isDark ? closedColor : const Color(0xFFE8EEEA);
  static const availableGreen = Color(0xFF15803D);
  static const closedColor = Color(0xFF475569);
  static const disabledRed = Color(0xFFB91C1C);

  // ================= CALENDAR =================

  late DateTime displayedMonth;
  late DateTime selectedDate;

  static const months = [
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

  static const weekdays = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  // ================= OFFICE SETTINGS =================

  final List<bool> operatingDays = [
    false,
    true,
    true,
    true,
    true,
    true,
    false,
  ];

  final opensController =
  TextEditingController(text: '08:00');

  final lunchStartController =
  TextEditingController(text: '12:00');

  final lunchEndController =
  TextEditingController(text: '13:00');

  final closesController =
  TextEditingController(text: '17:00');

  // Default capacity for dates without an override.
  int defaultCapacity = 5;

  // Selected date capacity.
  final capacityController =
  TextEditingController(text: '5');

  // ================= DATE SETTINGS =================

  final Map<String, Map<String, dynamic>> dateSettings = {};

  String closureReason = 'Official Holiday';

  final notesController = TextEditingController();

  // ================= LOADING STATES =================

  bool loading = true;
  bool savingHours = false;
  bool savingCapacity = false;
  bool savingAvailability = false;
  bool savingDateHours = false;

  final dateOpensController = TextEditingController();
  final dateLunchStartController = TextEditingController();
  final dateLunchEndController = TextEditingController();
  final dateClosesController = TextEditingController();

  String? loadError;

  int selectionVersion = 0;

  // ================= INITIALIZATION =================

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    selectedDate = DateTime(
      now.year,
      now.month,
      now.day,
    );

    displayedMonth = DateTime(
      now.year,
      now.month,
    );

    loadSchedule();
  }

  @override
  void dispose() {
    opensController.dispose();
    lunchStartController.dispose();
    lunchEndController.dispose();
    closesController.dispose();
    capacityController.dispose();
    notesController.dispose();
    dateOpensController.dispose();
    dateLunchStartController.dispose();
    dateLunchEndController.dispose();
    dateClosesController.dispose();

    super.dispose();
  }

  // ================= API HELPERS =================

  Future<Map<String, String>> authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Administrator is not signed in.');
    }

    final tokenResult = await user.getIdTokenResult();

    if (tokenResult.claims?['admin'] != true) {
      throw Exception('Administrator access required.');
    }

    final token = tokenResult.token;

    if (token == null || token.isEmpty) {
      throw Exception('Authentication token is missing.');
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  Future<dynamic> apiRequest(
      String method,
      String path, {
        Map<String, dynamic>? body,
      }) async {
    final headers = await authHeaders();
    final uri = Uri.parse('$apiBaseUrl$path');

    late http.Response response;

    if (method == 'GET') {
      response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    } else if (method == 'PUT') {
      response = await http
          .put(
        uri,
        headers: headers,
        body: jsonEncode(body ?? {}),
      )
          .timeout(const Duration(seconds: 15));
    } else {
      throw Exception('Unsupported HTTP method.');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      String detail = 'HTTP ${response.statusCode}';

      try {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      } catch (_) {
        // Keep the HTTP status message.
      }

      throw Exception(detail);
    }

    if (response.body.trim().isEmpty) {
      return {};
    }

    return jsonDecode(response.body);
  }

  // ================= LOAD SETTINGS =================

  Future<void> loadSchedule() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      loadError = null;
    });

    try {
      final results = await Future.wait([
        apiRequest('GET', '/admin/schedule/settings'),
        apiRequest('GET', '/admin/schedule/dates'),
      ]);

      final settings = results[0];
      final dates = results[1];

      if (settings is! Map || dates is! Map) {
        throw Exception('Unexpected schedule response.');
      }

      if (!mounted) return;

      final days = settings['operating_days'];

      if (days is List && days.length == 7) {
        for (int i = 0; i < 7; i++) {
          operatingDays[i] = days[i] == true;
        }
      }

      opensController.text =
          settings['opens']?.toString() ?? '08:00';

      lunchStartController.text =
          settings['lunch_start']?.toString() ?? '12:00';

      lunchEndController.text =
          settings['lunch_end']?.toString() ?? '13:00';

      closesController.text =
          settings['closes']?.toString() ?? '17:00';

      final capacity = settings['default_capacity'];

      if (capacity is num && capacity > 0) {
        defaultCapacity = capacity.toInt();
      }

      dateSettings.clear();

      final dateMap = dates['dates'];

      if (dateMap is Map) {
        for (final entry in dateMap.entries) {
          if (entry.value is Map) {
            dateSettings[entry.key.toString()] =
            Map<String, dynamic>.from(entry.value);
          }
        }
      }

      updateSelectedDateFields();

      setState(() {
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        loading = false;
        loadError = error.toString();
      });
    }
  }

  // ================= DATE HELPERS =================

  String formatDate(DateTime date) {
    return '${months[date.month - 1]} '
        '${date.day}, ${date.year}';
  }

  String dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  bool sameDate(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }

  bool isPastDate(DateTime date) {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    return date.isBefore(today);
  }

  bool isOperatingDay(DateTime date) {
    return operatingDays[date.weekday % 7];
  }

  Map<String, dynamic> settingsFor(DateTime date) {
    return dateSettings[dateKey(date)] ?? {};
  }

  bool isDisabled(DateTime date) {
    return settingsFor(date)['disabled'] == true;
  }

  bool isClosed(DateTime date) {
    return !isOperatingDay(date) || isDisabled(date);
  }

  int capacityFor(DateTime date) {
    final value = settingsFor(date)['capacity'];

    if (value is num && value > 0) {
      return value.toInt();
    }

    return defaultCapacity;
  }

  void updateSelectedDateFields() {
    capacityController.text =
        capacityFor(selectedDate).toString();

    final settings = settingsFor(selectedDate);

    final reason = settings['reason']?.toString();

    closureReason = const [
      'Official Holiday',
      'Office Closure',
      'Staff Meeting',
      'Maintenance',
      'Other',
    ].contains(reason)
        ? reason!
        : 'Official Holiday';

    notesController.text =
        settings['notes']?.toString() ?? '';
    final override = settings['office_hours'];
    final hours = override is Map ? override : <String, dynamic>{};
    dateOpensController.text = (hours['opens'] ?? opensController.text).toString();
    dateLunchStartController.text = (hours['lunch_start'] ?? lunchStartController.text).toString();
    dateLunchEndController.text = (hours['lunch_end'] ?? lunchEndController.text).toString();
    dateClosesController.text = (hours['closes'] ?? closesController.text).toString();
  }

  void selectDate(DateTime date) {
    if (savingAvailability || savingCapacity || savingDateHours || savingHours || loading) return;

    setState(() {
      selectedDate = date;
      displayedMonth = DateTime(date.year, date.month);
      selectionVersion++;
      updateSelectedDateFields();
    });
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  // ================= CALENDAR NAVIGATION =================

  void changeMonth(int amount) {
    setState(() {
      displayedMonth = DateTime(
        displayedMonth.year,
        displayedMonth.month + amount,
      );
    });
  }

  // ================= TIME HELPERS =================

  int? parseTime(String value) {
    final parts = value.trim().split(':');

    if (parts.length != 2) return null;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    return hour * 60 + minute;
  }

  String formatTime(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;

    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour =
    hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:'
        '${minute.toString().padLeft(2, '0')} $period';
  }

  bool validOfficeHours() {
    final open = parseTime(opensController.text);
    final lunchStart = parseTime(lunchStartController.text);
    final lunchEnd = parseTime(lunchEndController.text);
    final close = parseTime(closesController.text);

    if (open == null ||
        lunchStart == null ||
        lunchEnd == null ||
        close == null) {
      return false;
    }

    if (open >= lunchStart ||
        lunchStart >= lunchEnd ||
        lunchEnd >= close) {
      return false;
    }

    // Appointment slots are fixed at 60 minutes.
    if (open % 60 != 0 ||
        lunchStart % 60 != 0 ||
        lunchEnd % 60 != 0 ||
        close % 60 != 0) {
      return false;
    }

    if (close - open < 60) {
      return false;
    }

    return operatingDays.contains(true);
  }

  // ================= SAVE OFFICE HOURS =================

  Future<void> saveOfficeHours() async {
    if (savingHours || savingDateHours || loading) return;

    if (!validOfficeHours()) {
      message(
        'Enter valid whole-hour office times, '
            'with a valid lunch break and at least one working day.',
      );
      return;
    }

    setState(() {
      savingHours = true;
    });

    try {
      await apiRequest(
        'PUT',
        '/admin/schedule/settings',
        body: {
          'operating_days': operatingDays,
          'opens': opensController.text.trim(),
          'lunch_start': lunchStartController.text.trim(),
          'lunch_end': lunchEndController.text.trim(),
          'closes': closesController.text.trim(),
          'slot_minutes': 60,
        },
      );

      message('Office hours saved successfully.');

      await loadSchedule();
    } catch (error) {
      message('Could not save office hours: $error');
    } finally {
      if (mounted) {
        setState(() {
          savingHours = false;
        });
      }
    }
  }

  // ================= SAVE DATE-SPECIFIC OFFICE HOURS =================

  Future<void> saveDateOfficeHours({bool reset = false}) async {
    if (loading || savingDateHours || savingAvailability || savingHours ||
        savingCapacity || isPastDate(selectedDate) || isClosed(selectedDate)) {
      return;
    }

    final selectedKey = dateKey(selectedDate);
    final proposed = <String, String>{
      'opens': dateOpensController.text.trim(),
      'lunch_start': dateLunchStartController.text.trim(),
      'lunch_end': dateLunchEndController.text.trim(),
      'closes': dateClosesController.text.trim(),
    };

    if (!reset) {
      final parsed = proposed.values.map(parseTime).toList();
      if (parsed.any((value) => value == null)) {
        message('Enter valid times in HH:MM format.');
        return;
      }
      final o = parsed[0]!;
      final ls = parsed[1]!;
      final le = parsed[2]!;
      final c = parsed[3]!;
      if (!(o < ls && ls < le && le < c) ||
          parsed.any((value) => value! % 60 != 0)) {
        message('Use valid whole-hour times and a valid lunch break.');
        return;
      }
    }

    setState(() => savingDateHours = true);
    try {
      final response = await apiRequest(
        'PUT',
        '/admin/schedule/dates/$selectedKey/hours',
        body: reset
            ? <String, dynamic>{'reset': true}
            : <String, dynamic>{...proposed, 'reset': false},
      );

      // Do not claim success just because the HTTP status was 200.
      // The admin backend must acknowledge the selected date.
      if (response is! Map) {
        throw Exception('The backend returned an invalid save response.');
      }

      // Read the server's schedule again, not the local form values.
      final fresh = await apiRequest('GET', '/admin/schedule/dates');
      if (fresh is! Map || fresh['dates'] is! Map) {
        throw Exception('Could not verify the saved schedule from the backend.');
      }
      final allDates = fresh['dates'] as Map;
      final selectedEntry = allDates[selectedKey];
      final selectedSettings = selectedEntry is Map ? selectedEntry : <String, dynamic>{};
      final storedHours = selectedSettings['office_hours'];

      if (reset) {
        if (storedHours is Map && storedHours.isNotEmpty) {
          throw Exception('The date still has custom hours after reset.');
        }
      } else {
        if (storedHours is! Map ||
            proposed.entries.any((entry) =>
            storedHours[entry.key]?.toString() != entry.value)) {
          throw Exception(
            'The backend did not return the saved custom hours for '
                '$selectedKey. Check admin_schedule.py and Firestore.',
          );
        }
      }

      // Only refresh the UI after the backend confirms the date override.
      await loadSchedule();
      message(reset
          ? 'Restored regular hours for $selectedKey.'
          : 'Verified special office hours for $selectedKey.');
    } catch (error) {
      message('Could not verify date hours: $error');
    } finally {
      if (mounted) setState(() => savingDateHours = false);
    }
  }

  Widget buildDateOfficeHours() {
    final disabled = loading || savingDateHours || savingAvailability ||
        isPastDate(selectedDate) || isClosed(selectedDate);
    final hasOverride = settingsFor(selectedDate)['office_hours'] is Map;
    return panel(
      'Office hours for ${formatDate(selectedDate)}',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hasOverride ? 'Custom hours are active for this date.' :
            'This date uses the regular weekly office hours.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(width: 170, child: field('Opens', dateOpensController, enabled: !disabled)),
              SizedBox(width: 170, child: field('Lunch starts', dateLunchStartController, enabled: !disabled)),
              SizedBox(width: 170, child: field('Lunch ends', dateLunchEndController, enabled: !disabled)),
              SizedBox(width: 170, child: field('Closes', dateClosesController, enabled: !disabled)),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              greenButton(savingDateHours ? 'Saving...' : 'Save hours for this date',
                  disabled ? null : () => saveDateOfficeHours()),
              if (hasOverride)
                OutlinedButton(
                  onPressed: disabled ? null : () => saveDateOfficeHours(reset: true),
                  child: const Text('Restore regular hours'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ================= SAVE DATE CAPACITY =================

  Future<void> saveDateCapacity() async {
    if (savingCapacity || loading) return;

    if (isPastDate(selectedDate)) {
      message('You cannot edit capacity for a past date.');
      return;
    }

    final capacity =
    int.tryParse(capacityController.text.trim());

    if (capacity == null || capacity < 1 || capacity > 500) {
      message('Enter a capacity between 1 and 500.');
      return;
    }

    final date = dateKey(selectedDate);

    setState(() {
      savingCapacity = true;
    });

    try {
      await apiRequest(
        'PUT',
        '/admin/schedule/dates/$date/capacity',
        body: {
          'capacity': capacity,
        },
      );

      dateSettings.putIfAbsent(date, () => {});
      dateSettings[date]!['capacity'] = capacity;

      if (mounted) {
        setState(() {});
      }

      message(
        'Slot capacity saved for ${formatDate(selectedDate)}.',
      );
    } catch (error) {
      message('Could not save slot capacity: $error');
    } finally {
      if (mounted) {
        setState(() {
          savingCapacity = false;
        });
      }
    }
  }

  // ================= DISABLE DATE =================

  Future<void> disableSelectedDate() async {
    if (savingAvailability || loading) return;

    if (isPastDate(selectedDate)) {
      message('You cannot disable a past date.');
      return;
    }

    if (!isOperatingDay(selectedDate)) {
      message(
        'This date is already closed by the office schedule.',
      );
      return;
    }

    if (isDisabled(selectedDate)) {
      message('This date is already disabled.');
      return;
    }

    final date = dateKey(selectedDate);
    final dateLabel = formatDate(selectedDate);
    final reason = closureReason;
    final notes = notesController.text.trim();

    int affectedCount;
    try {
      final affected = await apiRequest('GET',
          '/admin/schedule/dates/$date/affected-appointments');
      affectedCount = (affected is Map && affected['affected_count'] is num)
          ? (affected['affected_count'] as num).toInt() : 0;
    } catch (error) {
      message('Could not check existing appointments: $error');
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,
          titleTextStyle: TextStyle(color: textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
          contentTextStyle: TextStyle(color: textPrimary, fontSize: 14),
          title: const Text('Disable appointment date?'),
          content: Text(
            'Disable $dateLabel for new appointments?\n\n'
                '$affectedCount confirmed appointments will be cancelled. Students will be emailed. '
                'Please confirm that these appointments should be cancelled.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              style: TextButton.styleFrom(foregroundColor: brightGreen),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(backgroundColor: disabledRed, foregroundColor: Colors.white),
              child: const Text('Disable date'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      savingAvailability = true;
    });

    try {
      await apiRequest(
        'PUT',
        '/admin/schedule/dates/$date/availability',
        body: {
          'disabled': true,
          'reason': reason,
          'notes': notes,
          'confirm_cancellations': true,
        },
      );

      dateSettings.putIfAbsent(date, () => {});

      dateSettings[date]!.addAll({
        'disabled': true,
        'reason': reason,
        'notes': notes,
      });

      if (mounted) {
        setState(() {});
      }

      message('$dateLabel has been disabled.');
    } catch (error) {
      message('Could not disable date: $error');
    } finally {
      if (mounted) {
        setState(() {
          savingAvailability = false;
        });
      }
    }
  }

  // ================= ENABLE DATE =================

  Future<void> enableSelectedDate() async {
    if (savingAvailability || loading) return;

    if (!isDisabled(selectedDate)) {
      message('This date is already enabled.');
      return;
    }

    if (isPastDate(selectedDate)) {
      message('You cannot change a past date.');
      return;
    }

    final date = dateKey(selectedDate);

    setState(() {
      savingAvailability = true;
    });

    try {
      await apiRequest(
        'PUT',
        '/admin/schedule/dates/$date/availability',
        body: {
          'disabled': false,
          'reason': '',
          'notes': '',
        },
      );

      dateSettings.putIfAbsent(date, () => {});

      dateSettings[date]!.addAll({
        'disabled': false,
        'reason': '',
        'notes': '',
      });

      if (mounted) {
        setState(() {
          updateSelectedDateFields();
        });
      }

      message(
        '${formatDate(selectedDate)} has been enabled.',
      );
    } catch (error) {
      message('Could not enable date: $error');
    } finally {
      if (mounted) {
        setState(() {
          savingAvailability = false;
        });
      }
    }
  }

  // ================= SHARED PANEL =================

  Widget panel(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: TextStyle(
                color: textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
          ],
          child,
        ],
      ),
    );
  }

  // ================= INPUT FIELD =================

  Widget field(
      String label,
      TextEditingController controller, {
        bool number = false,
        bool enabled = true,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: number
              ? TextInputType.number
              : TextInputType.text,
          style: TextStyle(
            color: textPrimary,
            fontSize: 14,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: inputColor,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: green),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: border),
            ),
          ),
        ),
      ],
    );
  }

  // ================= GREEN BUTTON =================

  Widget greenButton(
      String label,
      VoidCallback? onPressed,
      ) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        disabledBackgroundColor: closedColor,
        disabledForegroundColor: Colors.white54,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ================= SMALL BUTTON =================

  Widget smallButton(
      String label,
      VoidCallback onPressed,
      ) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: softGreen,
        foregroundColor: brightGreen,
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
        ),
      ),
      child: Text(label),
    );
  }

  // ================= LEGEND =================

  Widget legend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // ================= CALENDAR =================

  Widget buildCalendar() {
    final firstDay = DateTime(
      displayedMonth.year,
      displayedMonth.month,
      1,
    );

    final daysInMonth = DateTime(
      displayedMonth.year,
      displayedMonth.month + 1,
      0,
    ).day;

    final offset = firstDay.weekday % 7;

    final cellCount =
        ((offset + daysInMonth + 6) ~/ 7) * 7;

    return panel(
      '',
      Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              smallButton(
                'Prev',
                    () => changeMonth(-1),
              ),
              Text(
                '${months[displayedMonth.month - 1]} '
                    '${displayedMonth.year}',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              smallButton(
                'Next',
                    () => changeMonth(1),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: weekdays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day.substring(0, 1),
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 8),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
              mainAxisExtent: 60,
            ),
            itemBuilder: (context, index) {
              final day = index - offset + 1;

              final valid =
                  day >= 1 && day <= daysInMonth;

              if (!valid) {
                return Container(
                  decoration: BoxDecoration(
                    color: emptyCell,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }

              final date = DateTime(
                displayedMonth.year,
                displayedMonth.month,
                day,
              );

              final selected =
              sameDate(date, selectedDate);

              final disabled = isDisabled(date);
              final closed = isClosed(date);
              final past = isPastDate(date);

              final available = !closed && !past;

              return InkWell(
                onTap: () => selectDate(date),
                child: Container(
                  decoration: BoxDecoration(
                    color: disabled
                        ? disabledRed
                        : available
                        ? availableGreen
                        : closedColor,
                    borderRadius: BorderRadius.circular(8),
                    border: selected
                        ? Border.all(
                      color: isDark ? brightGreen : const Color(0xFF102D22),
                      width: 3,
                    )
                        : null,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        if (disabled)
                          const Text(
                            'Disabled',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          )
                        else if (available)
                          const Text(
                            'Open',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          )
                        else
                          const Text(
                            'Closed',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              legend(availableGreen, 'Available'),
              legend(disabledRed, 'Disabled'),
              legend(closedColor, 'Closed'),
              legend(isDark ? brightGreen : const Color(0xFF102D22), 'Selected'),
            ],
          ),
        ],
      ),
    );
  }

  // ================= OFFICE HOURS =================

  Widget buildOfficeHours() {
    return panel(
      'Office hours and booking rules',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: List.generate(7, (index) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: operatingDays[index],
                    activeColor: green,
                    onChanged: loading || savingHours
                        ? null
                        : (value) {
                      setState(() {
                        operatingDays[index] =
                            value ?? false;
                      });
                    },
                  ),
                  Text(
                    weekdays[index],
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 12,
                    ),
                  ),
                ],
              );
            }),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: field(
                  'Opens',
                  opensController,
                  enabled: !loading && !savingHours,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: field(
                  'Lunch starts',
                  lunchStartController,
                  enabled: !loading && !savingHours,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: field(
                  'Lunch ends',
                  lunchEndController,
                  enabled: !loading && !savingHours,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: field(
                  'Closes',
                  closesController,
                  enabled: !loading && !savingHours,
                ),
              ),
              const SizedBox(width: 10),
              const Spacer(flex: 2),
            ],
          ),

          const SizedBox(height: 15),

          greenButton(
            savingHours
                ? 'Saving...'
                : 'Save office hours',
            loading || savingHours
                ? null
                : saveOfficeHours,
          ),
        ],
      ),
    );
  }

  // ================= TIME SLOTS =================

  Widget buildTimeSlots() {
    final closed = isClosed(selectedDate);
    final past = isPastDate(selectedDate);

    final override = settingsFor(selectedDate)['office_hours'];
    final savedHours = override is Map ? override : <String, dynamic>{};
    final open = parseTime((savedHours['opens'] ?? opensController.text).toString());
    final close = parseTime((savedHours['closes'] ?? closesController.text).toString());
    final lunchStart = parseTime((savedHours['lunch_start'] ?? lunchStartController.text).toString());
    final lunchEnd = parseTime((savedHours['lunch_end'] ?? lunchEndController.text).toString());

    final slots = <int>[];

    if (open != null &&
        close != null &&
        lunchStart != null &&
        lunchEnd != null &&
        open < close) {
      for (
      int current = open;
      current + 60 <= close;
      current += 60
      ) {
        if (current < lunchEnd &&
            current + 60 > lunchStart) {
          continue;
        }

        slots.add(current);
      }
    }

    return panel(
      'Time slots for ${formatDate(selectedDate)}',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (closed)
            Text(
              isDisabled(selectedDate)
                  ? 'This date has been disabled by the registrar.'
                  : 'The office is closed on this day.',
              style: TextStyle(
                color: muted,
                fontSize: 13,
              ),
            )
          else ...[
            Text(
              'Available appointment times',
              style: TextStyle(
                color: muted,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: slots.map((slot) {
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: softGreen,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: green),
                  ),
                  child: Column(
                    children: [
                      Text(
                        formatTime(slot),
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${capacityFor(selectedDate)} slots',
                        style: TextStyle(
                          color: brightGreen,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),

            if (slots.isEmpty)
              Text(
                'No time slots match the office hours.',
                style: TextStyle(color: muted),
              ),
          ],

          const SizedBox(height: 20),

          Divider(color: border),

          const SizedBox(height: 12),

          Text(
            'Slot capacity for selected date',
            style: TextStyle(
              color: textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Set how many students can book each '
                'time slot on ${formatDate(selectedDate)}.',
            style: TextStyle(
              color: muted,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: field(
                  'Students per slot',
                  capacityController,
                  number: true,
                  enabled: !loading &&
                      !savingCapacity &&
                      !past,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: greenButton(
                    savingCapacity
                        ? 'Saving...'
                        : 'Save capacity',
                    loading ||
                        savingCapacity ||
                        past
                        ? null
                        : saveDateCapacity,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Default capacity: $defaultCapacity '
                'students per slot.',
            style: TextStyle(
              color: muted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ================= MANAGE OFFICE AVAILABILITY =================

  Widget buildAvailability() {
    final disabled = isDisabled(selectedDate);
    final closedBySchedule =
    !isOperatingDay(selectedDate);
    final past = isPastDate(selectedDate);

    final currentSettings = settingsFor(selectedDate);

    return panel(
      'Manage office availability',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Select a date from the calendar '
                'to manage its availability.',
            style: TextStyle(
              color: muted,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            formatDate(selectedDate),
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Icon(
                disabled
                    ? Icons.event_busy
                    : closedBySchedule
                    ? Icons.event_note
                    : Icons.event_available,
                color: disabled
                    ? adminTheme.danger
                    : closedBySchedule
                    ? muted
                    : brightGreen,
              ),

              const SizedBox(width: 8),

              Flexible(
                child: Text(
                  disabled
                      ? 'Disabled by admin'
                      : closedBySchedule
                      ? 'Closed by office schedule'
                      : 'Available for appointments',
                  style: TextStyle(
                    color: disabled
                        ? adminTheme.danger
                        : closedBySchedule
                        ? muted
                        : brightGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          if (disabled) ...[
            const SizedBox(height: 10),
            Text(
              'Reason: '
                  '${currentSettings['reason'] ?? 'Not specified'}',
              style: TextStyle(color: muted),
            ),
            if ((currentSettings['notes'] ?? '')
                .toString()
                .isNotEmpty)
              Text(
                'Notes: ${currentSettings['notes']}',
                style: TextStyle(color: muted),
              ),
          ],

          const SizedBox(height: 20),

          DropdownButtonFormField<String>(
            key: ValueKey(dateKey(selectedDate)),
            initialValue: closureReason,
            dropdownColor: cardColor,
            style: TextStyle(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'Reason',
              labelStyle: TextStyle(color: muted),
              filled: true,
              fillColor: inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            items: const [
              'Official Holiday',
              'Office Closure',
              'Staff Meeting',
              'Maintenance',
              'Other',
            ].map((reason) {
              return DropdownMenuItem(
                value: reason,
                child: Text(reason),
              );
            }).toList(),
            onChanged: loading || savingAvailability
                ? null
                : (value) {
              if (value != null) {
                setState(() {
                  closureReason = value;
                });
              }
            },
          ),

          const SizedBox(height: 12),

          field(
            'Additional notes',
            notesController,
            enabled: !loading && !savingAvailability,
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: disabled ||
                      past ||
                      closedBySchedule ||
                      loading ||
                      savingAvailability
                      ? null
                      : disableSelectedDate,
                  icon: const Icon(Icons.event_busy),
                  label: const Text('Disable date'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: disabledRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: closedColor,
                    disabledForegroundColor: Colors.white54,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !disabled ||
                      past ||
                      loading ||
                      savingAvailability
                      ? null
                      : enableSelectedDate,
                  icon: const Icon(Icons.event_available),
                  label: const Text('Enable date'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: closedColor,
                    disabledForegroundColor: Colors.white54,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ================= DISABLED DATES LIST =================

  Widget buildClosures() {
    final entries = dateSettings.entries
        .where((entry) => entry.value['disabled'] == true)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return panel(
      'Disabled appointment dates',
      entries.isEmpty
          ? Text(
        'No disabled dates yet.',
        style: TextStyle(color: muted),
      )
          : Column(
        children: entries.map((entry) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.event_busy,
              color: adminTheme.danger,
            ),
            title: Text(
              entry.key,
              style: TextStyle(
                color: textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              [
                entry.value['reason']?.toString() ?? '',
                entry.value['notes']?.toString() ?? '',
              ].where((value) => value.isNotEmpty).join(' • '),
              style: TextStyle(color: muted),
            ),
            trailing: IconButton(
              tooltip: 'Select date',
              icon: Icon(
                Icons.arrow_forward_ios,
                color: brightGreen,
                size: 18,
              ),
              onPressed: () {
                final date = DateTime.tryParse(entry.key);

                if (date != null) {
                  selectDate(date);
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // ================= PAGE CONTENT =================

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final scheduleTheme = baseTheme.copyWith(
      colorScheme: baseTheme.colorScheme.copyWith(
        primary: green,
        onPrimary: Colors.white,
        surface: cardColor,
        onSurface: textPrimary,
        onSurfaceVariant: muted,
        outline: border,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: brightGreen,
        selectionColor: brightGreen.withAlpha(70),
        selectionHandleColor: brightGreen,
      ),
    );
    return Theme(
      data: scheduleTheme,
      child: Container(
        color: background,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;

            Widget paired(Widget left, Widget right) {
              if (!wide) {
                return Column(
                  children: [
                    left,
                    const SizedBox(height: 15),
                    right,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 15),
                  Expanded(child: right),
                ],
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  const SizedBox(height: 7),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Schedule manager',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Refresh schedule',
                        onPressed: loading ? null : loadSchedule,
                        icon: Icon(
                          Icons.refresh,
                          color: brightGreen,
                        ),
                      ),
                    ],
                  ),

                  if (loading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      color: brightGreen,
                      backgroundColor: cardColor,
                    ),
                  ],

                  if (loadError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: errorBackground,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Could not load schedule: $loadError',
                        style: TextStyle(
                          color: errorText,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 26),

                  paired(
                    buildCalendar(),
                    buildOfficeHours(),
                  ),

                  const SizedBox(height: 15),

                  paired(
                    buildTimeSlots(),
                    buildAvailability(),
                  ),

                  const SizedBox(height: 15),

                  buildDateOfficeHours(),

                  const SizedBox(height: 15),

                  buildClosures(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
