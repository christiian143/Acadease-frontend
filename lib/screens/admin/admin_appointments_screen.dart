import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_appointment_tracker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../services/api_service.dart';
import '../../theme/admin_theme.dart';

class AdminAppointmentsScreen extends StatefulWidget {
  const AdminAppointmentsScreen({super.key});

  @override
  State<AdminAppointmentsScreen> createState() =>
      _AdminAppointmentsScreenState();
}

class _AdminAppointmentsScreenState
    extends State<AdminAppointmentsScreen>
    with WidgetsBindingObserver {
  // ================= COLORS =================

  AdminTheme get adminTheme => AdminTheme.of(context);
  bool get isDark => adminTheme.isDark;
  Color get background => adminTheme.background;
  Color get cardColor => adminTheme.cardColor;
  Color get inputColor => adminTheme.inputBackground;
  Color get border => adminTheme.border;
  Color get muted => adminTheme.muted;
  Color get green => adminTheme.green;
  Color get textPrimary => adminTheme.textPrimary;
  Color get brightGreen => adminTheme.brightGreen;

  // ================= STATE =================

  final TextEditingController searchController =
  TextEditingController();

  String selectedStatus = 'All Requests';
  DateTime? selectedDate;

  List<Map<String, dynamic>> appointments = [];

  bool isLoading = true;
  bool isRefreshing = false;
  bool isRequesting = false;
  String? errorMessage;

  Timer? refreshTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _viewsSubscription;
  Set<String> viewedAppointmentIds = {};

  final List<String> statuses = [
    'All Requests',
    'Confirmed',
    'Completed',
    'Cancelled',
    'Missed',
  ];

  // ================= LIFECYCLE =================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _viewsSubscription = AdminAppointmentTracker.viewsStream().listen(
          (snapshot) {
        if (!mounted) return;
        setState(() {
          viewedAppointmentIds = AdminAppointmentTracker.viewedIds(snapshot);
        });
      },
      onError: (Object error) {
        debugPrint('Admin appointment view tracking error: $error');
      },
    );

    loadAppointments();

    // Refresh the table periodically while the
    // app is running in the foreground.
    refreshTimer = Timer.periodic(
      const Duration(seconds: 60),
          (_) {
        if (!mounted || isRequesting) return;

        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          loadAppointments(refresh: true);
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !isRequesting) {
      loadAppointments(refresh: true);
    }
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    _viewsSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    searchController.dispose();
    super.dispose();
  }

  // ================= AUTHENTICATION =================

  Future<String> getAdminToken() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception(
        'Admin session not found. Please sign in again.',
      );
    }

    final token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception(
        'Unable to obtain admin authentication token.',
      );
    }

    return token;
  }

  // ================= ERROR HELPERS =================

  String getServerError(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map && decoded['detail'] != null) {
        final detail = decoded['detail'];

        if (detail is String) {
          return detail;
        }

        return detail.toString();
      }
    } catch (_) {
      // Fall back to HTTP status.
    }

    return 'Server error (HTTP ${response.statusCode}).';
  }

  String cleanError(Object error) {
    return error.toString().replaceFirst(
      'Exception: ',
      '',
    );
  }

  String verificationErrorMessage(Object error) {
    final message = cleanError(error);
    final lower = message.toLowerCase();

    if (lower.contains('expired')) {
      return 'This Appointment ID has expired. '
          'The appointment can no longer be completed.';
    }

    if (lower.contains('already') &&
        lower.contains('completed')) {
      return 'This appointment has already been completed.';
    }

    if (lower.contains('reference') &&
        (lower.contains('invalid') ||
            lower.contains('incorrect') ||
            lower.contains('match'))) {
      return 'Incorrect Appointment ID. '
          'Please check the ID provided by the student.';
    }

    if (lower.contains('only confirmed') ||
        lower.contains('cannot be updated')) {
      return 'This appointment is no longer confirmed. '
          'Refresh the table to view its latest status.';
    }

    if (lower.contains('scheduled time') ||
        lower.contains('before its scheduled')) {
      return 'This appointment cannot be completed '
          'before its scheduled time.';
    }

    return message;
  }

  // ================= FETCH APPOINTMENTS =================

  Future<void> loadAppointments({
    bool refresh = false,
  }) async {
    if (!mounted || isRequesting) return;

    isRequesting = true;

    setState(() {
      if (refresh) {
        isRefreshing = true;
      } else {
        isLoading = true;
      }

      errorMessage = null;
    });

    try {
      final token = await getAdminToken();

      final uri = Uri.parse(
        '${ApiService.baseUrl}/appointments',
      );

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(getServerError(response));
      }

      final decoded = jsonDecode(response.body);

      List<dynamic> items;

      if (decoded is List) {
        items = decoded;
      } else if (decoded is Map &&
          decoded['appointments'] is List) {
        items = decoded['appointments'] as List;
      } else {
        throw Exception(
          'Unexpected appointments response format.',
        );
      }

      final loaded = items
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      loaded.sort((a, b) {
        final dateA = appointmentValue(
          a,
          [
            'student_requestDate',
            'appointment_date',
            'date',
          ],
        );

        final dateB = appointmentValue(
          b,
          [
            'student_requestDate',
            'appointment_date',
            'date',
          ],
        );

        return dateB.compareTo(dateA);
      });

      if (!mounted) return;

      setState(() {
        appointments = loaded;
        isLoading = false;
        isRefreshing = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = cleanError(error);
        isLoading = false;
        isRefreshing = false;
      });
    } finally {
      isRequesting = false;
    }
  }

  // ================= DATA HELPERS =================

  String appointmentValue(
      Map<String, dynamic> appointment,
      List<String> keys, {
        String fallback = '',
      }) {
    for (final key in keys) {
      final value = appointment[key];

      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return fallback;
  }

  String studentId(Map<String, dynamic> appointment) {
    return appointmentValue(
      appointment,
      ['student_id'],
      fallback: 'N/A',
    );
  }

  String studentName(Map<String, dynamic> appointment) {
    return appointmentValue(
      appointment,
      ['student_name', 'student'],
      fallback: 'Unknown Student',
    );
  }

  String studentCourse(Map<String, dynamic> appointment) {
    return appointmentValue(
      appointment,
      ['student_course', 'course'],
      fallback: 'Not provided',
    );
  }

  String serviceName(Map<String, dynamic> appointment) {
    return appointmentValue(
      appointment,
      [
        'student_requestType',
        'request_type',
        'service',
      ],
      fallback: 'Not specified',
    );
  }

  String appointmentDate(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      [
        'student_requestDate',
        'appointment_date',
        'date',
      ],
      fallback: 'Not specified',
    );
  }

  String appointmentTime(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      [
        'student_requestTime',
        'appointment_time',
        'time',
      ],
      fallback: 'Not specified',
    );
  }

  String appointmentStatus(
      Map<String, dynamic> appointment,
      ) {
    final raw = appointmentValue(
      appointment,
      ['status'],
      fallback: 'Unknown',
    );

    final normalized = raw
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim()
        .toLowerCase();

    switch (normalized) {
      case 'pending':
      case 'submitted':
        return 'Pending';

      case 'confirmed':
        return 'Confirmed';

      case 'processing':
        return 'Processing';

      case 'ready':
      case 'ready for release':
        return 'Ready for Release';

      case 'completed':
        return 'Completed';

      case 'cancelled':
      case 'canceled':
        return 'Cancelled';

      case 'rejected':
        return 'Rejected';

      case 'missed':
        return 'Missed';

      case 'no show':
        return 'No-Show';

      case 'rescheduling requested':
        return 'Rescheduling Requested';

      default:
        return normalized
            .split(' ')
            .map((word) {
          if (word.isEmpty) return word;

          return word[0].toUpperCase() +
              word.substring(1);
        })
            .join(' ');
    }
  }

  // ================= ADDITIONAL DETAILS =================

  String purposeOfRequest(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      [
        'purpose_of_request',
        'purpose',
        'request_purpose',
      ],
      fallback: 'Not provided',
    );
  }

  String additionalInstructions(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      [
        'additional_instructions',
        'instructions',
        'remarks',
      ],
      fallback: 'Not provided',
    );
  }

  String attendeeType(
      Map<String, dynamic> appointment,
      ) {
    final raw = appointmentValue(
      appointment,
      ['attendee_type'],
      fallback: 'Not specified',
    ).toLowerCase();

    if (raw == 'student') {
      return 'Student';
    }

    if (raw == 'representative') {
      return 'Representative';
    }

    return 'Not specified';
  }

  String representativeName(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      ['representative_name'],
      fallback: 'Not provided',
    );
  }

  String assignedWindow(
      Map<String, dynamic> appointment,
      ) {
    final raw = appointmentValue(
      appointment,
      ['assigned_window'],
      fallback: 'Not assigned',
    );

    if (raw == 'Not assigned') {
      return raw;
    }

    if (raw.toLowerCase().startsWith('window')) {
      return raw;
    }

    return 'Window $raw';
  }

  String appointmentDocumentId(
      Map<String, dynamic> appointment,
      ) {
    return appointmentValue(
      appointment,
      ['appointment_id'],
    );
  }

  bool isNewAppointment(Map<String, dynamic> appointment) {
    final id = appointmentDocumentId(appointment);
    final status = appointmentStatus(appointment);

    // Only Confirmed appointments can display NEW.
    if (status != 'Confirmed') {
      return false;
    }

    return id.isNotEmpty && !viewedAppointmentIds.contains(id);
  }

  Future<void> markAppointmentViewed(Map<String, dynamic> appointment) async {
    final id = appointmentDocumentId(appointment);
    if (id.isEmpty || viewedAppointmentIds.contains(id)) return;
    await AdminAppointmentTracker.markViewed(id);
  }

  // ================= FILTERING =================

  List<Map<String, dynamic>> get filteredAppointments {
    final search =
    searchController.text.trim().toLowerCase();

    return appointments.where((appointment) {
      final id = studentId(appointment).toLowerCase();
      final name = studentName(appointment).toLowerCase();

      final matchesSearch =
          id.contains(search) || name.contains(search);

      final matchesStatus =
          selectedStatus == 'All Requests' ||
              appointmentStatus(appointment) == selectedStatus;

      final rawDate = appointmentDate(appointment);
      final parsedDate = DateTime.tryParse(rawDate);
      final matchesDate = selectedDate == null ||
          (parsedDate != null &&
              parsedDate.year == selectedDate!.year &&
              parsedDate.month == selectedDate!.month &&
              parsedDate.day == selectedDate!.day);

      return matchesSearch && matchesStatus && matchesDate;
    }).toList();
  }

  // ================= STATUS COLORS =================

  Color statusColor(String status) {
    switch (status) {

      case 'Confirmed':
        return isDark ? const Color(0xFF22C55E) : const Color(0xFF15803D);

      case 'Completed':
        return isDark ? const Color(0xFF16A34A) : const Color(0xFF166534);

      case 'Cancelled':
      case 'Rejected':
        return isDark ? const Color(0xFFEF4444) : const Color(0xFFB91C1C);

      case 'Missed':
      case 'No-Show':
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

      case 'Rescheduling Requested':
        return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);

      default:
        return muted;
    }
  }

  // ================= STATUS BADGE =================

  Widget statusBadge(String status) {
    final color = statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ================= COMPLETE APPOINTMENT API =================

  Future<void> completeAppointment({
    required String appointmentId,
    required String appointmentReference,
  }) async {
    final token = await getAdminToken();

    final uri = Uri.parse(
      '${ApiService.baseUrl}/admin/appointments/'
          '${Uri.encodeComponent(appointmentId)}/status',
    );

    final response = await http.patch(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'status': 'completed',
        'appointment_reference':
        appointmentReference.trim(),
      }),
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(getServerError(response));
    }
  }

  // ================= DETAIL SECTION UI =================

  Widget detailSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 8,
        bottom: 14,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget detailItem(
      String label,
      String value,
      ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: muted,
              fontSize: 12,
            ),
          ),
          SizedBox(height: 5),
          SelectableText(
            value,
            style: TextStyle(
              color: textPrimary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget detailDivider() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Divider(
        color: border,
        height: 1,
      ),
    );
  }

  Widget detailPair(
      String firstLabel,
      String firstValue,
      String secondLabel,
      String secondValue,
      ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              detailItem(firstLabel, firstValue),
              detailItem(secondLabel, secondValue),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: detailItem(
                firstLabel,
                firstValue,
              ),
            ),
            SizedBox(width: 14),
            Expanded(
              child: detailItem(
                secondLabel,
                secondValue,
              ),
            ),
          ],
        );
      },
    );
  }

  // ================= APPOINTMENT DETAILS DIALOG =================

  Future<void> showAppointmentDetails(
      Map<String, dynamic> appointment,
      ) async {
    try {
      await markAppointmentViewed(appointment);
    } catch (error) {
      debugPrint('Could not mark appointment viewed: $error');
    }

    final referenceController = TextEditingController();

    final appointmentId =
    appointmentDocumentId(appointment);

    final status = appointmentStatus(appointment);

    final canComplete =
        status == 'Confirmed' && appointmentId.isNotEmpty;

    bool isSubmitting = false;
    String? verificationError;
    bool completedSuccessfully = false;
    bool shouldRefresh = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> verifyAndComplete() async {
              if (isSubmitting) return;

              final enteredReference =
              referenceController.text.trim();

              if (enteredReference.isEmpty) {
                setDialogState(() {
                  verificationError =
                  'Please enter the Appointment ID.';
                });
                return;
              }

              if (!enteredReference
                  .toUpperCase()
                  .startsWith('ACD-')) {
                setDialogState(() {
                  verificationError =
                  'Invalid Appointment ID format. '
                      'The ID must start with ACD-.';
                });
                return;
              }

              if (appointmentId.isEmpty) {
                setDialogState(() {
                  verificationError =
                  'Appointment document ID is missing.';
                });
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                verificationError = null;
              });

              try {
                await completeAppointment(
                  appointmentId: appointmentId,
                  appointmentReference: enteredReference,
                );

                completedSuccessfully = true;
                shouldRefresh = true;

                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              } catch (error) {
                if (!dialogContext.mounted) return;

                final message =
                verificationErrorMessage(error);

                // The backend may have updated an expired
                // appointment to Missed. Refresh after closing.
                if (message.toLowerCase().contains('expired') ||
                    message.toLowerCase().contains(
                      'no longer confirmed',
                    )) {
                  shouldRefresh = true;
                }

                setDialogState(() {
                  verificationError = message;
                  isSubmitting = false;
                });
              }
            }

            final screenSize =
            MediaQuery.sizeOf(dialogContext);

            return Dialog(
              backgroundColor: cardColor,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: border),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 650,
                  maxHeight: screenSize.height * 0.9,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // DIALOG HEADER

                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        24,
                        22,
                        24,
                        15,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Appointment Details',
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          statusBadge(status),
                        ],
                      ),
                    ),

                    Divider(
                      color: border,
                      height: 1,
                    ),

                    // SCROLLABLE DETAILS

                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            detailSectionTitle(
                              'Student Information',
                            ),

                            detailPair(
                              'Student Name',
                              studentName(appointment),
                              'Student ID',
                              studentId(appointment),
                            ),

                            detailPair(
                              'Course',
                              studentCourse(appointment),
                              'Attendee Type',
                              attendeeType(appointment),
                            ),

                            if (attendeeType(appointment) ==
                                'Representative')
                              detailItem(
                                'Representative Name',
                                representativeName(appointment),
                              ),

                            detailDivider(),

                            detailSectionTitle(
                              'Request Information',
                            ),

                            detailItem(
                              'Request Type',
                              serviceName(appointment),
                            ),

                            detailItem(
                              'Purpose of Request',
                              purposeOfRequest(appointment),
                            ),

                            detailItem(
                              'Additional Instructions',
                              additionalInstructions(appointment),
                            ),

                            detailDivider(),

                            detailSectionTitle(
                              'Appointment Schedule',
                            ),

                            detailPair(
                              'Date',
                              appointmentDate(appointment),
                              'Time',
                              appointmentTime(appointment),
                            ),

                            detailPair(
                              'Assigned Window',
                              assignedWindow(appointment),
                              'Status',
                              status,
                            ),

                            detailDivider(),

                            detailSectionTitle(
                              'Appointment Verification',
                            ),

                            if (canComplete) ...[
                              Text(
                                'Enter the Appointment ID '
                                    'provided by the student or '
                                    'authorized representative.',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),

                              SizedBox(height: 8),

                              Row(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.schedule,
                                    color: adminTheme.warning,
                                    size: 17,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Appointment IDs expire '
                                          'at midnight after the '
                                          'scheduled appointment date '
                                          '(Philippine time).',
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: 16),

                              TextField(
                                controller: referenceController,
                                enabled: !isSubmitting,
                                textCapitalization:
                                TextCapitalization.characters,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Appointment ID',
                                  hintText: 'ACD-...',
                                  labelStyle: TextStyle(
                                    color: muted,
                                  ),
                                  hintStyle: TextStyle(
                                    color: muted,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.verified_outlined,
                                    color: muted,
                                  ),
                                  filled: true,
                                  fillColor: inputColor,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(8),
                                    borderSide:
                                    BorderSide(
                                      color: border,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(8),
                                    borderSide:
                                    BorderSide(
                                      color: green,
                                      width: 1.5,
                                    ),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(8),
                                  ),
                                ),
                                onChanged: (_) {
                                  if (verificationError != null) {
                                    setDialogState(() {
                                      verificationError = null;
                                    });
                                  }
                                },
                                onSubmitted: (_) {
                                  if (!isSubmitting) {
                                    verifyAndComplete();
                                  }
                                },
                              ),
                            ] else ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: inputColor,
                                  borderRadius:
                                  BorderRadius.circular(8),
                                  border:
                                  Border.all(color: border),
                                ),
                                child: Text(
                                  status == 'Completed'
                                      ? 'This appointment has '
                                      'already been completed.'
                                      : status == 'Missed'
                                      ? 'This appointment was '
                                      'marked as Missed. '
                                      'Its Appointment ID '
                                      'can no longer be used.'
                                      : status == 'Confirmed'
                                      ? 'This appointment '
                                      'cannot be verified '
                                      'because its document '
                                      'ID is missing.'
                                      : 'Only confirmed '
                                      'appointments can '
                                      'be marked as completed.',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],

                            if (verificationError != null) ...[
                              SizedBox(height: 12),

                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: (isDark ? const Color(0xFF3A1D1D) : const Color(0xFFFDECEC)),
                                  borderRadius:
                                  BorderRadius.circular(8),
                                  border: Border.all(
                                    color: adminTheme.danger,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color: adminTheme.danger,
                                      size: 19,
                                    ),
                                    SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        verificationError!,
                                        style: TextStyle(
                                          color: textPrimary,
                                          fontSize: 13,
                                          height: 1.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // DIALOG FOOTER

                    Divider(
                      color: border,
                      height: 1,
                    ),

                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: isSubmitting
                                ? null
                                : () {
                              Navigator.of(
                                dialogContext,
                              ).pop();
                            },
                            icon: Icon(
                              Icons.arrow_back,
                              size: 17,
                            ),
                            label: Text('Back'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: textPrimary,
                              side: BorderSide(
                                color: border,
                              ),
                              padding:
                              const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                            ),
                          ),

                          if (canComplete)
                            ElevatedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : verifyAndComplete,
                              icon: isSubmitting
                                  ? SizedBox(
                                width: 17,
                                height: 17,
                                child:
                                CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                                  : Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              label: Text(
                                isSubmitting
                                    ? 'Verifying...'
                                    : 'Verify & Complete',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: green,
                                foregroundColor: Colors.white,
                                padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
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
      },
    );

    referenceController.dispose();

    if (!mounted) return;

    if (completedSuccessfully) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Appointment verified and marked as Completed.',
          ),
          backgroundColor: green,
        ),
      );
    }

    if (shouldRefresh) {
      await loadAppointments(refresh: true);
    }
  }

  // ================= SEARCH BAR =================

  Widget buildSearchBar() {
    return TextField(
      controller: searchController,
      onChanged: (_) {
        setState(() {});
      },
      style: TextStyle(
        color: textPrimary,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        hintText: 'Search by Student ID or student name',
        hintStyle: TextStyle(
          color: muted,
          fontSize: 14,
        ),
        prefixIcon: Icon(
          Icons.search,
          color: muted,
          size: 20,
        ),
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
          borderSide: BorderSide(
            color: green,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // ================= STATUS FILTER =================

  Widget buildStatusFilter() {
    return DropdownButtonFormField<String>(
      key: ValueKey(selectedStatus),
      initialValue: selectedStatus,
      dropdownColor: cardColor,
      isExpanded: true,
      icon: Icon(
        Icons.keyboard_arrow_down,
        color: textPrimary,
      ),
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
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: green,
            width: 1.5,
          ),
        ),
      ),
      items: statuses.map((status) {
        return DropdownMenuItem<String>(
          value: status,
          child: Text(
            status,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() {
            selectedStatus = value;
          });
        }
      },
    );
  }

  // ================= TABLE TEXT =================

  Widget tableText(
      String text, {
        bool header = false,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 12,
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: header
              ? muted
              : textPrimary,
          fontSize: header ? 12 : 13,
          fontWeight: header
              ? FontWeight.w600
              : FontWeight.normal,
        ),
      ),
    );
  }

  // ================= CLICKABLE TABLE CELL =================

  Widget clickableCell(
      Map<String, dynamic> appointment,
      Widget child,
      ) {
    return InkWell(
      onTap: () {
        showAppointmentDetails(appointment);
      },
      hoverColor: green.withValues(alpha: 0.12),
      splashColor: green.withValues(alpha: 0.18),
      child: child,
    );
  }

  // ================= APPOINTMENTS TABLE =================

  Widget buildAppointmentsTable(List<Map<String, dynamic>> data) {
    if (data.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 45),
        child: Center(
          child: Text(
            'No appointments found.',
            style: TextStyle(
              color: muted,
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    const columnWidths = <int, TableColumnWidth>{
      0: FlexColumnWidth(1.3),
      1: FlexColumnWidth(1.5),
      2: FlexColumnWidth(2.5),
      3: FlexColumnWidth(1.3),
      4: FlexColumnWidth(1.2),
      5: FlexColumnWidth(2.0),
    };

    return Table(
      columnWidths: columnWidths,
      defaultVerticalAlignment:
      TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(
          color: border,
          width: 1,
        ),
      ),
      children: [
        TableRow(
          children: [
            tableText('Student ID', header: true),
            tableText('Student', header: true),
            tableText('Service', header: true),
            tableText('Date', header: true),
            tableText('Time', header: true),
            tableText('Status', header: true),
          ],
        ),

        ...data.map((appointment) {
          final isNew = isNewAppointment(appointment);
          return TableRow(
            decoration: BoxDecoration(
              color: isNew
                  ? (isDark ? const Color(0xFF1B3B2E) : const Color(0xFFE6F5EC))
                  : Colors.transparent,
            ),
            children: [
              clickableCell(
                appointment,
                tableText(studentId(appointment)),
              ),
              clickableCell(
                appointment,
                Row(
                  children: [
                    Expanded(child: tableText(studentName(appointment))),
                    if (isNew)
                      Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Text(
                          'NEW',
                          style: TextStyle(
                            color: brightGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              clickableCell(
                appointment,
                tableText(serviceName(appointment)),
              ),
              clickableCell(
                appointment,
                tableText(appointmentDate(appointment)),
              ),
              clickableCell(
                appointment,
                tableText(appointmentTime(appointment)),
              ),
              clickableCell(
                appointment,
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: statusBadge(
                      appointmentStatus(appointment),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  // ================= DATE PICKER =================

  String formattedDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> selectAppointmentDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Filter appointments by date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: green,
            onPrimary: Colors.white,
            surface: cardColor,
            onSurface: textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => selectedDate = picked);
  }

  Widget buildDateFilter() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: selectAppointmentDate,
            icon: Icon(Icons.calendar_month_outlined, size: 19),
            label: Text(
              selectedDate == null
                  ? 'All Dates'
                  : formattedDate(selectedDate!),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: textPrimary,
              alignment: Alignment.centerLeft,
              side: BorderSide(color: border),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 17,
              ),
            ),
          ),
        ),
        if (selectedDate != null)
          IconButton(
            tooltip: 'Clear date filter',
            onPressed: () => setState(() => selectedDate = null),
            icon: Icon(Icons.close, color: muted),
          ),
      ],
    );
  }

  // ================= SEARCH AND FILTER ROW =================

  Widget buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 850) {
          return Column(
            children: [
              buildSearchBar(),
              SizedBox(height: 10),
              buildStatusFilter(),
              SizedBox(height: 10),
              buildDateFilter(),
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: buildSearchBar()),
            SizedBox(width: 12),
            Expanded(flex: 2, child: buildStatusFilter()),
            SizedBox(width: 12),
            Expanded(flex: 2, child: buildDateFilter()),
          ],
        );
      },
    );
  }

  // ================= GROUP BY APPOINTMENT DATE =================

  Widget buildScrollableTable() {
    final data = filteredAppointments;
    if (data.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 45),
        child: Center(
          child: Text('No appointments found.',
              style: TextStyle(color: muted, fontSize: 14)),
        ),
      );
    }

    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final appointment in data) {
      final date = appointmentDate(appointment);
      grouped.putIfAbsent(date, () => []).add(appointment);
    }
    final dates = grouped.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final date in dates) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 10),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    color: brightGreen, size: 17),
                SizedBox(width: 9),
                Text(
                  date,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(width: 10),
                Text(
                  '${grouped[date]!.length} appointment(s)',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final tableWidth = constraints.maxWidth > 950
                  ? constraints.maxWidth
                  : 950.0;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: buildAppointmentsTable(grouped[date]!),
                ),
              );
            },
          ),
          SizedBox(height: 20),
        ],
      ],
    );
  }

  // ================= LOADING / ERROR =================

  Widget buildAppointmentsContent() {
    if (isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 55),
        child: Center(
          child: CircularProgressIndicator(
            color: green,
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 35,
          horizontal: 12,
        ),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.error_outline,
                color: adminTheme.danger,
                size: 36,
              ),
              SizedBox(height: 12),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 14,
                ),
              ),
              SizedBox(height: 15),
              ElevatedButton.icon(
                onPressed: () => loadAppointments(),
                icon: Icon(Icons.refresh),
                label: Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    return buildScrollableTable();
  }

  // ================= MAIN PAGE =================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: background,
      child: RefreshIndicator(
        color: brightGreen,
        backgroundColor: cardColor,
        onRefresh: () =>
            loadAppointments(refresh: true),
        child: SingleChildScrollView(
          physics:
          AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [

              SizedBox(height: 7),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Appointments',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Refresh appointments',
                    onPressed: isLoading ||
                        isRefreshing ||
                        isRequesting
                        ? null
                        : () => loadAppointments(
                      refresh: true,
                    ),
                    icon: isRefreshing
                        ? SizedBox(
                      width: 20,
                      height: 20,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                        color: green,
                      ),
                    )
                        : Icon(
                      Icons.refresh,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),

              SizedBox(height: 10),


              SizedBox(height: 26),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius:
                  BorderRadius.circular(13),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    buildFilters(),
                    SizedBox(height: 15),
                    buildAppointmentsContent(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
