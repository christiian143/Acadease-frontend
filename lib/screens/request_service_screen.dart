// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class RequestServiceScreen extends StatefulWidget {
  final String selectedService;

  const RequestServiceScreen({
    super.key,
    required this.selectedService,
  });

  @override
  State<RequestServiceScreen> createState() =>
      _RequestServiceScreenState();
}

class _RequestServiceScreenState extends State<RequestServiceScreen> {
  final _formKey = GlobalKey<FormState>();

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get navy => isDark ? const Color(0xFFF1F5F9) : const Color(0xFF192B4A);
  Color get blue => isDark ? const Color(0xFF93C5FD) : const Color(0xFF2857D9);
  Color get muted => isDark ? const Color(0xFF94A3B8) : const Color(0xFF687A99);
  Color get borderColor => isDark ? const Color(0xFF334155) : const Color(0xFFDCE5F3);
  Color get background => isDark ? const Color(0xFF0F172A) : const Color(0xFFF7F9FC);
  Color get surface => Theme.of(context).colorScheme.surface;
  Color get softBlue => isDark ? const Color(0xFF253B60) : const Color(0xFFEAF0FD);
  Color get errorColor => isDark ? const Color(0xFFFDA4AF) : Colors.red;
  Color get successColor => isDark ? const Color(0xFF86EFAC) : Colors.green;
  Color get errorSurface => isDark ? const Color(0xFF4C2631) : const Color(0xFFFFF1F0);
  static const buttonBlue = Color(0xFF2857D9);

  final remarksController = TextEditingController();
  final representativeNameController = TextEditingController();
  final relationshipController = TextEditingController();

  final serviceOptions = <String>[
    'Certificate of Enrollment',
    'Transcript of Records (TOR)',
    'Good Moral Certificate',
    'Registration Form',
    'Certified True Copy of Documents',
    'Request for Student Records',
    'Statement of Grades (SOG)',
    'Certificate of Graduation',
    'Diploma',
    'Other Registrar Concerns',
  ];

  final purposeOptions = <String>[
    'Employment',
    'Scholarship',
    'Transfer to another school',
    'Personal records',
    'Government requirement',
    'Other',
  ];

  late String selectedService;
  String? selectedPurpose;
  String attendeeType = 'Student';

  DateTime? selectedDate;
  String? selectedTime;

  List<Map<String, dynamic>> appointmentSlots = [];

  bool isLoadingSlots = false;
  bool isSubmitting = false;
  bool isDateDisabled = false;

  String? slotError;
  String? disabledDateReason;
  String? disabledDateNotes;

  int availabilityRequestId = 0;

  @override
  void initState() {
    super.initState();
    selectedService =
        canonicalService(widget.selectedService) ?? '';
  }

  @override
  void dispose() {
    availabilityRequestId++;
    remarksController.dispose();
    representativeNameController.dispose();
    relationshipController.dispose();
    super.dispose();
  }

  // ================= SERVICE HELPERS =================

  String? canonicalService(String value) {
    final normalized = value.trim().toLowerCase();

    const aliases = <String, String>{
      'good moral': 'Good Moral Certificate',
      'tor': 'Transcript of Records (TOR)',
      'transcript of records': 'Transcript of Records (TOR)',
      'sog': 'Statement of Grades (SOG)',
      'certified true copy': 'Certified True Copy of Documents',
    };

    final candidate = aliases[normalized] ?? value.trim();

    for (final service in serviceOptions) {
      if (service.toLowerCase() == candidate.toLowerCase()) {
        return service;
      }
    }

    return null;
  }

  // Fallback only. The backend assigns the actual window.
  int getAssignedWindow(String service) {
    switch (service) {
      case 'Good Moral Certificate':
        return 1;

      case 'Certificate of Enrollment':
      case 'Diploma':
      case 'Statement of Grades (SOG)':
      case 'Certificate of Graduation':
        return 2;

      case 'Certified True Copy of Documents':
      case 'Transcript of Records (TOR)':
        return 4;

      default:
        return 0;
    }
  }

  // ================= DATE HELPERS =================

  String formatDateForApi(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String formatDateForDisplay(DateTime date) {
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

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year}';
  }

  // ================= TIME HELPERS =================

  String formatTimeRange(String startingTime) {
    try {
      final parts = startingTime.split(' ');
      final hourMinute = parts[0].split(':');

      var hour = int.parse(hourMinute[0]);
      final minute = int.parse(hourMinute[1]);

      if (parts[1] == 'PM' && hour != 12) hour += 12;
      if (parts[1] == 'AM' && hour == 12) hour = 0;

      final endingHour24 = (hour + 1) % 24;
      final endingPeriod = endingHour24 >= 12 ? 'PM' : 'AM';
      final endingHour12 =
      endingHour24 % 12 == 0 ? 12 : endingHour24 % 12;

      final endingTime =
          '${endingHour12.toString().padLeft(2, '0')}:'
          '${minute.toString().padLeft(2, '0')} '
          '$endingPeriod';

      return '$startingTime - $endingTime';
    } catch (_) {
      return startingTime;
    }
  }

  // ================= SLOT HELPERS =================

  int getRemainingSlots(Map<String, dynamic> slot) {
    final value = slot['remaining'];
    return value is num ? value.toInt() : 0;
  }

  int getCapacity(Map<String, dynamic> slot) {
    final value = slot['capacity'];
    return value is num ? value.toInt() : 0;
  }

  bool isAlreadyBooked(Map<String, dynamic> slot) {
    return slot['already_booked'] == true;
  }

  bool isSlotAvailable(Map<String, dynamic> slot) {
    return slot['available'] == true &&
        !isAlreadyBooked(slot) &&
        getRemainingSlots(slot) > 0;
  }

  // ================= ERROR POPUP =================

  Future<void> showMessage(String message) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: errorColor,
                size: 28,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Appointment Error',
                  style: TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              message,
              style: TextStyle(
                color: muted,
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  // ================= OFFICE CLOSURE POPUP =================

  Future<void> showOfficeClosurePopup({
    required DateTime date,
    required String reason,
    String notes = '',
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              Icon(
                Icons.event_busy_outlined,
                color: errorColor,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Appointment Unavailable',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "The registrar's office is unavailable "
                        'on ${formatDateForDisplay(date)}.',
                    style: TextStyle(
                      color: muted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: errorSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'REASON',
                          style: TextStyle(
                            color: errorColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(reason),
                        if (notes.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Divider(),
                          Text(
                            'ADDITIONAL NOTES',
                            style: TextStyle(
                              color: errorColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(notes),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Please select another available date.',
                    style: TextStyle(color: muted),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonBlue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Choose Another Date'),
            ),
          ],
        );
      },
    );
  }

  // ================= LOAD AVAILABILITY =================

  Future<bool> loadAppointmentSlots({
    bool showClosurePopup = true,
  }) async {
    if (selectedDate == null) return false;

    final requestId = ++availabilityRequestId;
    final requestedDate = selectedDate!;
    final date = formatDateForApi(requestedDate);

    setState(() {
      isLoadingSlots = true;
      slotError = null;
      disabledDateReason = null;
      disabledDateNotes = null;
      isDateDisabled = false;
      appointmentSlots = [];
      selectedTime = null;
    });

    try {
      final result =
      await ApiService.getAppointmentAvailability(
        appointmentDate: date,
      );

      if (!mounted || requestId != availabilityRequestId) {
        return false;
      }

      final rawSlots = result['slots'];

      final slots = rawSlots is List
          ? rawSlots
          .map(
            (slot) => Map<String, dynamic>.from(
          slot as Map,
        ),
      )
          .toList()
          : <Map<String, dynamic>>[];

      final disabled = result['disabled'] == true;

      final rawReason =
          result['reason']?.toString().trim() ?? '';

      final rawNotes =
          result['notes']?.toString().trim() ?? '';

      final reason = rawReason.isNotEmpty
          ? rawReason
          : (result['message']?.toString().trim().isNotEmpty ==
          true
          ? result['message'].toString()
          : 'Office Closure');

      setState(() {
        appointmentSlots = disabled ? [] : slots;
        isLoadingSlots = false;
        isDateDisabled = disabled;

        if (disabled) {
          disabledDateReason = reason;
          disabledDateNotes = rawNotes;
        } else if (result['message'] != null) {
          disabledDateReason = result['message'].toString();
        }
      });

      if (disabled && showClosurePopup) {
        await showOfficeClosurePopup(
          date: requestedDate,
          reason: reason,
          notes: rawNotes,
        );
      }

      return !disabled;
    } catch (e) {
      if (!mounted || requestId != availabilityRequestId) {
        return false;
      }

      setState(() {
        isLoadingSlots = false;
        slotError =
            e.toString().replaceFirst('Exception: ', '');
      });

      return false;
    }
  }

  // ================= DATE PICKER =================

  Future<void> pickAppointmentDate() async {
    final today = DateTime.now();

    final firstDate = DateTime(
      today.year,
      today.month,
      today.day,
    );

    final initialDate = selectedDate != null &&
        !selectedDate!.isBefore(firstDate)
        ? selectedDate!
        : firstDate;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: firstDate.add(
        const Duration(days: 365),
      ),
      helpText: 'Select Appointment Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme,
          ),
          child: child!,
        );
      },
    );

    if (!mounted || pickedDate == null) return;

    setState(() {
      selectedDate = pickedDate;
      selectedTime = null;
      isDateDisabled = false;
    });

    await loadAppointmentSlots();
  }

  // ================= INPUT DESIGN =================

  InputDecoration inputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: muted),
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 17,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: borderColor,
          width: 1.5,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: blue,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: errorColor),
      ),
    );
  }

  Widget sectionLabel(String title, bool isDesktop) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: isDesktop ? 15 : 14,
          fontWeight: FontWeight.bold,
          color: navy,
        ),
      ),
    );
  }

  // ================= STUDENT INFORMATION =================

  Widget studentInfoCard(bool isDesktop) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 22 : 20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Student information',
            style: TextStyle(
              fontSize: isDesktop ? 19 : 17,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Your verified student account will be used '
                'for this appointment.',
            style: TextStyle(
              fontSize: isDesktop ? 15 : 13,
              color: muted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ================= ATTENDEE BUTTON =================

  Widget attendeeButton(
      String type,
      IconData icon,
      bool isDesktop,
      ) {
    final isSelected = attendeeType == type;

    return InkWell(
      onTap: isSubmitting
          ? null
          : () {
        setState(() {
          attendeeType = type;
        });
      },
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 16,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? softBlue
              : surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? blue : borderColor,
            width: isSelected ? 2 : 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? blue : muted,
              size: isDesktop ? 20 : 18,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                type,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isDesktop ? 14 : 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? blue : navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= ATTENDEE CHOICE =================

  Widget attendeeChoice(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionLabel(
          'Who will attend the appointment?',
          isDesktop,
        ),
        Row(
          children: [
            Expanded(
              child: attendeeButton(
                'Student',
                Icons.school_outlined,
                isDesktop,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: attendeeButton(
                'Representative',
                Icons.people_outline,
                isDesktop,
              ),
            ),
          ],
        ),
        if (attendeeType == 'Representative') ...[
          const SizedBox(height: 20),
          sectionLabel(
            'Representative name',
            isDesktop,
          ),
          TextFormField(
            controller: representativeNameController,
            decoration: inputDecoration(
              hint: 'Enter representative full name',
            ),
            validator: (value) {
              if (attendeeType == 'Representative' &&
                  (value == null || value.trim().isEmpty)) {
                return 'Please enter representative name';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          sectionLabel(
            'Relationship to student',
            isDesktop,
          ),
          TextFormField(
            controller: relationshipController,
            decoration: inputDecoration(
              hint: 'e.g. Parent, sibling, guardian',
            ),
            validator: (value) {
              if (attendeeType == 'Representative' &&
                  (value == null || value.trim().isEmpty)) {
                return 'Please enter relationship to student';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }

  // ================= SLOT CARD =================

  Widget buildSlotCard(
      Map<String, dynamic> slot,
      bool isDesktop,
      ) {
    final time = slot['time'].toString();
    final remaining = getRemainingSlots(slot);
    final capacity = getCapacity(slot);

    final alreadyBooked = isAlreadyBooked(slot);
    final available = isSlotAvailable(slot);
    final isSelected = available && selectedTime == time;

    final statusColor = alreadyBooked
        ? (isDark ? muted : const Color(0xFF64748B))
        : !available
        ? errorColor
        : remaining <= 2
        ? (isDark ? const Color(0xFFFCD38A) : const Color(0xFFB7791F))
        : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF25804A));

    final statusText = alreadyBooked
        ? 'Already booked by you'
        : !available
        ? remaining == 0
        ? 'Fully booked'
        : 'Unavailable'
        : '$remaining slots left';

    return InkWell(
      onTap: available && !isSubmitting
          ? () {
        setState(() {
          selectedTime = time;
        });
      }
          : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: EdgeInsets.all(isDesktop ? 16 : 14),
        decoration: BoxDecoration(
          color: !available
              ? (isDark ? const Color(0xFF182233) : const Color(0xFFF5F6F8))
              : isSelected
              ? softBlue
              : surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? blue : borderColor,
            width: isSelected ? 2 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  alreadyBooked
                      ? Icons.lock_outline
                      : isSelected
                      ? Icons.check_circle
                      : Icons.access_time,
                  color: isSelected ? blue : muted,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    formatTimeRange(time),
                    style: TextStyle(
                      fontSize: isDesktop ? 14 : 13,
                      fontWeight: FontWeight.bold,
                      color: available ? navy : muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              statusText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '$capacity slots total',
              style: TextStyle(
                fontSize: 12,
                color: muted,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: capacity > 0
                    ? ((capacity - remaining) / capacity)
                    .clamp(0.0, 1.0)
                    : 0,
                minHeight: 6,
                backgroundColor: (isDark ? borderColor : const Color(0xFFE4EAF3)),
                valueColor: AlwaysStoppedAnimation<Color>(
                  statusColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= MESSAGE CARD =================

  Widget messageCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        message,
        style: TextStyle(color: muted),
      ),
    );
  }

  // ================= APPOINTMENT SCHEDULE =================

  Widget appointmentSchedule(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Appointment Schedule',
          style: TextStyle(
            fontSize: isDesktop ? 19 : 17,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Appointment dates and times depend on '
              "the registrar's current office schedule.",
          style: TextStyle(
            fontSize: isDesktop ? 14 : 12,
            color: muted,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 22),

        sectionLabel('Appointment Date', isDesktop),

        FormField<DateTime>(
          validator: (_) {
            if (selectedDate == null) {
              return 'Please select an appointment date';
            }
            if (isDateDisabled) {
              return 'The registrar is closed on this date';
            }
            if (slotError != null) {
              return 'Please check date availability';
            }
            return null;
          },
          builder: (field) {
            return InkWell(
              onTap: isSubmitting
                  ? null
                  : () async {
                await pickAppointmentDate();
                if (mounted) {
                  field.didChange(selectedDate);
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: InputDecorator(
                decoration: inputDecoration().copyWith(
                  errorText: field.errorText,
                  suffixIcon: Icon(
                    Icons.calendar_month_outlined,
                    color: blue,
                  ),
                ),
                child: Text(
                  selectedDate == null
                      ? 'Select appointment date'
                      : formatDateForDisplay(selectedDate!),
                  style: TextStyle(
                    color: selectedDate == null ? muted : navy,
                    fontSize: isDesktop ? 15 : 14,
                  ),
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            Expanded(
              child: sectionLabel(
                'Available Appointment Times',
                isDesktop,
              ),
            ),
            if (selectedDate != null)
              IconButton(
                tooltip: 'Refresh availability',
                onPressed: isLoadingSlots || isSubmitting
                    ? null
                    : () => loadAppointmentSlots(),
                icon: Icon(
                  Icons.refresh,
                  color: blue,
                ),
              ),
          ],
        ),

        const SizedBox(height: 8),

        if (selectedDate == null)
          messageCard(
            'Select an appointment date to view available slots.',
          )
        else if (isLoadingSlots)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          )
        else if (slotError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: errorSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slotError!,
                    style: TextStyle(color: errorColor),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => loadAppointmentSlots(),
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            )
          else if (isDateDisabled)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: errorSurface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_busy_outlined,
                      color: errorColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        disabledDateReason ?? 'Office Closure',
                        style: TextStyle(
                          color: errorColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'View closure details',
                      onPressed: () {
                        showOfficeClosurePopup(
                          date: selectedDate!,
                          reason:
                          disabledDateReason ?? 'Office Closure',
                          notes: disabledDateNotes ?? '',
                        );
                      },
                      icon: Icon(
                        Icons.info_outline,
                        color: errorColor,
                      ),
                    ),
                  ],
                ),
              )
            else if (appointmentSlots.isEmpty)
                messageCard(
                  disabledDateReason ??
                      'No appointment slots are available for this date.',
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                    constraints.maxWidth >= 600 ? 2 : 1;

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: appointmentSlots.length,
                      gridDelegate:
                      SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 140,
                      ),
                      itemBuilder: (context, index) {
                        return buildSlotCard(
                          appointmentSlots[index],
                          isDesktop,
                        );
                      },
                    );
                  },
                ),

        if (selectedTime != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: softBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Selected: ${formatTimeRange(selectedTime!)}',
              style: TextStyle(
                color: blue,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],

        const SizedBox(height: 12),
        Text(
          'Tap refresh to check for recent bookings.',
          style: TextStyle(
            fontSize: 12,
            color: muted,
          ),
        ),
      ],
    );
  }

  // ================= IMPORTANT REMINDERS =================

  Widget appointmentReminder(bool isDesktop) {
    final reminders = [
      'Valid School ID',
      'Complete Name and Student Number',
      'Payment Receipt (if available)',
      'Authorization Letter (if the document will '
          'be claimed by a representative)',
      'Valid IDs of the student and authorized representative',
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 24 : 18),
      decoration: BoxDecoration(
        color: (isDark ? softBlue : const Color(0xFFEFF5FF)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isDark ? borderColor : const Color(0xFFBBD0F5)),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: blue,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Important Reminder - What to Bring',
                  style: TextStyle(
                    fontSize: isDesktop ? 17 : 15,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Please prepare the following requirements '
                'before attending your appointment:',
            style: TextStyle(
              fontSize: isDesktop ? 14 : 13,
              color: muted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          ...reminders.map((reminder) {
            final representativeRequirement =
                reminder.startsWith('Authorization Letter') ||
                    reminder.startsWith(
                      'Valid IDs of the student',
                    );

            final highlighted =
                attendeeType == 'Representative' &&
                    representativeRequirement;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    highlighted
                        ? Icons.priority_high_rounded
                        : Icons.check_circle_outline_rounded,
                    color: highlighted ? blue : muted,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      reminder,
                      style: TextStyle(
                        fontSize: isDesktop ? 14 : 13,
                        fontWeight: highlighted
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: highlighted ? navy : muted,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
          Text(
            'Note: Requirements involving a representative '
                'apply when someone else will claim the document.',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: muted,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // NEW: APPOINTMENT DETAILS ROW
  // =====================================================

  Widget reviewDetailRow(
      String label,
      String value, {
        IconData? icon,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 20,
              color: blue,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: TextStyle(
                    color: navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // NEW: REVIEW APPOINTMENT DETAILS POPUP
  // =====================================================

  Future<bool> showReviewAppointmentPopup() async {
    if (!mounted ||
        selectedDate == null ||
        selectedTime == null) {
      return false;
    }

    // Capture the values being reviewed.
    final service = selectedService;
    final date = formatDateForDisplay(selectedDate!);
    final time = formatTimeRange(selectedTime!);
    final attendee = attendeeType;
    final purpose = selectedPurpose ?? 'Not specified';

    final remarks = remarksController.text.trim();

    final representativeName =
    representativeNameController.text.trim();

    final relationship =
    relationshipController.text.trim();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final screenWidth =
            MediaQuery.of(dialogContext).size.width;

        return Dialog(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 480,
              maxHeight: 650,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // HEADER
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    24, 24, 24, 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: softBlue,
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.fact_check_outlined,
                          color: blue,
                          size: 25,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Review Appointment Details',
                          style: TextStyle(
                            color: navy,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 24,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Please review your information '
                          'before submitting your appointment.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                const Divider(height: 1),

                // SCROLLABLE APPOINTMENT DETAILS
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: background,
                        borderRadius:
                        BorderRadius.circular(16),
                        border: Border.all(
                          color: borderColor,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          reviewDetailRow(
                            'Registrar Service',
                            service,
                            icon: Icons.description_outlined,
                          ),
                          reviewDetailRow(
                            'Who Will Attend',
                            attendee,
                            icon: Icons.person_outline,
                          ),

                          if (attendee == 'Representative') ...[
                            reviewDetailRow(
                              'Representative Name',
                              representativeName,
                              icon: Icons.badge_outlined,
                            ),
                            reviewDetailRow(
                              'Relationship to Student',
                              relationship,
                              icon: Icons.people_outline,
                            ),
                          ],

                          reviewDetailRow(
                            'Appointment Date',
                            date,
                            icon: Icons.calendar_today_outlined,
                          ),
                          reviewDetailRow(
                            'Appointment Time',
                            time,
                            icon: Icons.access_time_outlined,
                          ),
                          reviewDetailRow(
                            'Purpose of Request',
                            purpose,
                            icon: Icons.assignment_outlined,
                          ),
                          reviewDetailRow(
                            'Additional Instructions / Remarks',
                            remarks.isEmpty
                                ? 'None'
                                : remarks,
                            icon: Icons.notes_outlined,
                          ),

                          const Divider(height: 24),

                          Row(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: blue,
                                size: 18,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Your appointment will only '
                                      'be created after you click '
                                      'Submit Appointment.',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1),

                // CONFIRMATION BUTTONS BELOW DETAILS
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: screenWidth < 360
                      ? Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                    children: [
                      _reviewSubmitButton(
                        dialogContext,
                      ),
                      const SizedBox(height: 10),
                      _reviewCancelButton(
                        dialogContext,
                      ),
                    ],
                  )
                      : Row(
                    children: [
                      Expanded(
                        child: _reviewCancelButton(
                          dialogContext,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _reviewSubmitButton(
                          dialogContext,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    return confirmed == true;
  }

  // ================= REVIEW CANCEL BUTTON =================

  Widget _reviewCancelButton(BuildContext dialogContext) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: () {
          Navigator.of(dialogContext).pop(false);
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: navy,
          side: BorderSide(
            color: borderColor,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'Cancel',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ================= REVIEW SUBMIT BUTTON =================

  Widget _reviewSubmitButton(BuildContext dialogContext) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: () {
          Navigator.of(dialogContext).pop(true);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'Submit Appointment',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // =====================================================
  // UPDATED: SUBMIT APPOINTMENT
  // =====================================================

  Future<void> submitRequest() async {
    if (isSubmitting || isLoadingSlots) return;

    // Check office closure before showing the review popup.
    if (isDateDisabled && selectedDate != null) {
      await showOfficeClosurePopup(
        date: selectedDate!,
        reason: disabledDateReason ?? 'Office Closure',
        notes: disabledDateNotes ?? '',
      );
      return;
    }

    // Validate all required form fields.
    if (!_formKey.currentState!.validate()) return;

    if (selectedDate == null || selectedTime == null) {
      await showMessage(
        'Please select an appointment date and time.',
      );
      return;
    }

    // STEP 1: SHOW REVIEW POPUP
    final confirmed = await showReviewAppointmentPopup();

    if (!mounted || !confirmed) {
      return;
    }

    // STEP 2: CAPTURE CONFIRMED APPOINTMENT DETAILS
    final appointmentDate =
    formatDateForApi(selectedDate!);

    final appointmentTime = selectedTime!;
    final appointmentService = selectedService;

    setState(() {
      isSubmitting = true;
    });

    try {
      // STEP 3: RECHECK AVAILABILITY
      final latest =
      await ApiService.getAppointmentAvailability(
        appointmentDate: appointmentDate,
      );

      if (!mounted) return;

      if (latest['disabled'] == true) {
        final reason =
            latest['reason']?.toString().trim() ?? '';

        final notes =
            latest['notes']?.toString().trim() ?? '';

        final closureReason = reason.isNotEmpty
            ? reason
            : (latest['message']?.toString() ??
            'Office Closure');

        setState(() {
          isDateDisabled = true;
          disabledDateReason = closureReason;
          disabledDateNotes = notes;
          appointmentSlots = [];
          selectedTime = null;
        });

        await showOfficeClosurePopup(
          date: selectedDate!,
          reason: closureReason,
          notes: notes,
        );
        return;
      }

      final latestSlots = latest['slots'];

      if (latestSlots is! List) {
        await showMessage(
          'Unable to verify appointment availability.',
        );
        return;
      }

      Map<String, dynamic>? latestSelectedSlot;

      for (final item in latestSlots) {
        final slot = Map<String, dynamic>.from(
          item as Map,
        );

        if (slot['time'] == appointmentTime) {
          latestSelectedSlot = slot;
          break;
        }
      }

      if (latestSelectedSlot == null ||
          !isSlotAvailable(latestSelectedSlot)) {
        await loadAppointmentSlots(
          showClosurePopup: false,
        );

        if (!mounted) return;

        await showMessage(
          'This appointment time is no longer available. '
              'Please select another time.',
        );
        return;
      }

      // STEP 4: CREATE APPOINTMENT THROUGH FASTAPI
      final result = await ApiService.createAppointment(
        requestType: appointmentService,
        requestDate: appointmentDate,
        requestTime: appointmentTime,
        remarks: remarksController.text.trim(),
        purposeOfRequest: selectedPurpose!.trim(),
      );

      if (!mounted) return;

      final appointmentId =
          result['appointment_id']?.toString() ?? '';

      final appointmentReference =
          result['appointment_reference']?.toString() ??
              appointmentId;

      final assignedWindow =
          result['assigned_window']?.toString() ??
              'Not assigned';

      // Refresh availability after successful booking.
      await loadAppointmentSlots(
        showClosurePopup: false,
      );

      if (!mounted) return;

      // STEP 5: SUCCESS CONFIRMATION POPUP
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(
                Icons.check_circle,
                color: successColor,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text('Appointment Confirmed'),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Your appointment has been successfully booked!',
                ),
                const SizedBox(height: 18),
                Text(
                  'Appointment Reference:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  appointmentReference,
                  style: TextStyle(
                    color: blue,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),
                Text('Service: $appointmentService'),
                const SizedBox(height: 8),
                Text('Date: $appointmentDate'),
                const SizedBox(height: 8),
                Text(
                  'Time: ${formatTimeRange(appointmentTime)}',
                ),
                const SizedBox(height: 8),
                Text('Assigned Window: $assignedWindow'),
                const SizedBox(height: 8),
                const Text('Status: Confirmed'),
                const SizedBox(height: 16),
                const Text(
                  'Please keep your reference ID and '
                      'check your email for confirmation.',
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
                'OK',
                style: TextStyle(color: blue),
              ),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;

      final message =
      e.toString().replaceFirst('Exception: ', '');

      // Refresh available slots after a booking error.
      final available = await loadAppointmentSlots(
        showClosurePopup: false,
      );

      if (!mounted) return;

      if (isDateDisabled && selectedDate != null) {
        await showOfficeClosurePopup(
          date: selectedDate!,
          reason: disabledDateReason ?? 'Office Closure',
          notes: disabledDateNotes ?? '',
        );
      } else {
        await showMessage(
          available ? message : (slotError ?? message),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  // ================= MAIN BUILD =================

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        MediaQuery.of(context).size.width >= 800;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isDesktop ? 28 : 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 850,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [

                    // HEADER
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () {
                            Navigator.maybePop(context);
                          },
                          icon: Icon(
                            Icons.arrow_back,
                            color: navy,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Request a service',
                            style: TextStyle(
                              fontSize: isDesktop ? 27 : 23,
                              fontWeight: FontWeight.bold,
                              color: navy,
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: isDesktop ? 32 : 28),

                    SizedBox(height: isDesktop ? 32 : 28),

                    // SERVICE SELECTION
                    sectionLabel(
                      'Selected service',
                      isDesktop,
                    ),

                    DropdownButtonFormField<String>(
                      key: ValueKey(selectedService),
                      initialValue:
                      serviceOptions.contains(selectedService)
                          ? selectedService
                          : null,
                      isExpanded: true,
                      dropdownColor: surface,
                      decoration: inputDecoration(),
                      style: TextStyle(
                        fontSize: isDesktop ? 15 : 14,
                        color: navy,
                      ),
                      hint: Text(
                        'Select a registrar service',
                        style: TextStyle(color: muted),
                      ),
                      items: serviceOptions.map((service) {
                        return DropdownMenuItem<String>(
                          value: service,
                          child: Text(
                            service,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: isSubmitting
                          ? null
                          : (value) {
                        if (value != null) {
                          setState(() {
                            selectedService = value;
                          });
                        }
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select a service';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    studentInfoCard(isDesktop),

                    const SizedBox(height: 26),

                    attendeeChoice(isDesktop),

                    const SizedBox(height: 26),

                    appointmentSchedule(isDesktop),

                    const SizedBox(height: 26),

                    // PURPOSE OF REQUEST
                    sectionLabel(
                      'Purpose of request',
                      isDesktop,
                    ),

                    DropdownButtonFormField<String>(
                      initialValue: selectedPurpose,
                      isExpanded: true,
                      dropdownColor: surface,
                      hint: Text(
                        'Choose a purpose',
                        style: TextStyle(
                          fontSize: isDesktop ? 15 : 14,
                          color: muted,
                        ),
                      ),
                      decoration: inputDecoration(),
                      style: TextStyle(
                        fontSize: isDesktop ? 15 : 14,
                        color: navy,
                      ),
                      items: purposeOptions.map((purpose) {
                        return DropdownMenuItem<String>(
                          value: purpose,
                          child: Text(
                            purpose,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: isSubmitting
                          ? null
                          : (value) {
                        setState(() {
                          selectedPurpose = value;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select a purpose';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // REMARKS
                    sectionLabel(
                      'Additional instructions / remarks (Enter N/A if have you no remarks)',
                      isDesktop,
                    ),

                    TextFormField(
                      controller: remarksController,
                      maxLines: 4,
                      maxLength: 500,
                      style: TextStyle(
                        fontSize: isDesktop ? 14 : 13,
                      ),
                      decoration: inputDecoration(
                        hint: 'Optional details for the registrar',
                      ),
                    ),

                    const SizedBox(height: 30),

                    appointmentReminder(isDesktop),

                    const SizedBox(height: 30),

                    // SUBMIT BUTTON
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed:
                        isSubmitting || isLoadingSlots
                            ? null
                            : submitRequest,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: buttonBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(16),
                          ),
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                            : Text(
                          'Submit Request',
                          style: TextStyle(
                            fontSize: isDesktop ? 16 : 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
