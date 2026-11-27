import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'services_screen.dart';

class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({
    super.key,
    this.onNewServiceRequest,
  });

  final VoidCallback? onNewServiceRequest;

  @override
  State<MyRequestsScreen> createState() =>
      _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {

  // ================= COLORS =================

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  ColorScheme get scheme => Theme.of(context).colorScheme;
  Color get navy => scheme.onSurface;
  Color get blue => scheme.primary;
  Color get background => Theme.of(context).scaffoldBackgroundColor;
  Color get border => scheme.outline;
  Color get muted => scheme.onSurfaceVariant;
  Color get surface => scheme.surface;
  Color get lightBlue => isDark ? const Color(0xFF253B60) : const Color(0xFFEAF1FF);
  static const Color brandBlue = Color(0xFF2859D9);

  // ================= STATE =================

  List<Map<String, dynamic>> requests = [];

  bool loading = true;
  bool refreshing = false;
  bool cancellingAppointment = false;

  String? loadError;

  // ================= FILTERS =================

  DateTime? selectedDate;

  final TextEditingController referenceController =
  TextEditingController();

  String referenceQuery = '';

  bool get hasActiveFilters {
    return selectedDate != null ||
        referenceQuery.trim().isNotEmpty;
  }

  String formatDateForApi(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> selectAppointmentDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select Appointment Date',
    );

    if (!mounted || pickedDate == null) return;

    setState(() {
      selectedDate = pickedDate;
    });
  }

  void clearFilters() {
    referenceController.clear();

    setState(() {
      selectedDate = null;
      referenceQuery = '';
    });
  }

  List<Map<String, dynamic>> get filteredRequests {
    return requests.where((request) {

      // FILTER BY APPOINTMENT DATE

      if (selectedDate != null) {
        final requestedDate = requestValue(
          request,
          [
            'student_requestDate',
            'appointment_date',
          ],
        );

        final parsedDate =
        DateTime.tryParse(requestedDate);

        if (parsedDate == null) {
          return false;
        }

        if (formatDateForApi(selectedDate!) !=
            formatDateForApi(parsedDate)) {
          return false;
        }
      }

      // FILTER BY REFERENCE NUMBER

      final search = referenceQuery
          .trim()
          .toUpperCase()
          .replaceAll(RegExp(r'\s+'), '');

      if (search.isNotEmpty) {
        final reference = requestId(request)
            .toUpperCase()
            .replaceAll(RegExp(r'\s+'), '');

        final digitsOnly = search.startsWith('ACD-')
            ? search.substring(4)
            : search;

        final matchesReference =
            reference.contains(search) ||
                reference
                    .replaceFirst('ACD-', '')
                    .contains(digitsOnly);

        if (!matchesReference) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  // ================= INITIALIZATION =================

  @override
  void initState() {
    super.initState();
    loadRequests();
  }

  @override
  void dispose() {
    referenceController.dispose();
    super.dispose();
  }

  // ================= LOAD REQUESTS API =================

  Future<void> loadRequests({
    bool refresh = false,
  }) async {
    if (!mounted) return;

    setState(() {
      if (refresh) {
        refreshing = true;
      } else {
        loading = true;
      }

      loadError = null;
    });

    try {
      if (!ApiService.isLoggedIn) {
        throw Exception(
          'Your login session is missing. '
              'Please log in again.',
        );
      }

      final items =
      await ApiService.getMyAppointments();

      final loaded = items
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      // NEWEST REQUEST FIRST

      loaded.sort((a, b) {
        return sortDate(b).compareTo(sortDate(a));
      });

      if (!mounted) return;

      setState(() {
        requests = loaded;
        loading = false;
        refreshing = false;
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        loadError = error
            .toString()
            .replaceFirst('Exception: ', '');

        loading = false;
        refreshing = false;
      });
    }
  }

  DateTime sortDate(Map<String, dynamic> request) {
    for (final key in [
      'created_at',
      'submitted_at',
      'student_requestDate',
    ]) {
      final value = request[key];

      if (value is String) {
        final parsed = DateTime.tryParse(value);

        if (parsed != null) {
          return parsed;
        }
      }
    }

    return DateTime(1970);
  }

  // ================= REQUEST HELPERS =================

  String requestValue(
      Map<String, dynamic> request,
      List<String> keys, {
        String fallback = '',
      }) {
    for (final key in keys) {
      final value = request[key];

      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return fallback;
  }

  String requestTitle(Map<String, dynamic> request) {
    return requestValue(
      request,
      [
        'student_requestType',
        'request_type',
        'service',
        'title',
      ],
      fallback: 'Service Request',
    );
  }

  String requestId(Map<String, dynamic> request) {
    return requestValue(
      request,
      [
        'appointment_reference',
        'reference_id',
        'request_id',
        'appointment_id',
        'id',
      ],
      fallback: 'Reference unavailable',
    );
  }

  String requestStatus(Map<String, dynamic> request) {
    final raw = requestValue(
      request,
      ['status'],
      fallback: 'unknown',
    ).toLowerCase().replaceAll('_', ' ');

    switch (raw) {
      case 'confirmed':
        return 'Confirmed';

      case 'pending':
      case 'submitted':
        return 'Submitted';

      case 'processing':
        return 'Processing';

      case 'ready':
      case 'ready for release':
        return 'Ready for Release';

      case 'completed':
        return 'Completed';

      case 'missed':
        return 'Missed';

      case 'cancelled':
      case 'canceled':
        return 'Cancelled';

      case 'rejected':
        return 'Rejected';

      default:
        if (raw.isEmpty) {
          return 'Unknown';
        }

        return raw.split(' ').map((word) {
          if (word.isEmpty) return word;

          return word[0].toUpperCase() +
              word.substring(1);
        }).join(' ');
    }
  }

  String displayDate(String value) {
    if (value.isEmpty) {
      return 'Not specified';
    }

    final parsed = DateTime.tryParse(value);

    if (parsed == null) {
      return value;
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

    return '${months[parsed.month - 1]} '
        '${parsed.day}, ${parsed.year}';
  }

  String appointmentDate(
      Map<String, dynamic> request,
      ) {
    return displayDate(
      requestValue(
        request,
        [
          'student_requestDate',
          'appointment_date',
        ],
      ),
    );
  }

  String appointmentTime(
      Map<String, dynamic> request,
      ) {
    return requestValue(
      request,
      [
        'student_requestTime',
        'appointment_time',
      ],
      fallback: 'Not specified',
    );
  }

  String submittedDate(
      Map<String, dynamic> request,
      ) {
    final value = requestValue(
      request,
      [
        'created_at',
        'submitted_at',
      ],
    );

    return value.isEmpty
        ? 'Not available'
        : displayDate(value);
  }

  // ================= STATUS COLORS =================

  Color statusBackground(String status) {
    switch (status) {
      case 'Processing':
      case 'Submitted':
        return isDark ? const Color(0xFF493419) : const Color(0xFFFFF2DE);

      case 'Confirmed':
      case 'Ready for Release':
      case 'Completed':
        return isDark ? const Color(0xFF173D30) : const Color(0xFFE3F5EC);

      case 'Rejected':
      case 'Cancelled':
      case 'Missed':
        return isDark ? const Color(0xFF4C2631) : const Color(0xFFFFE9EB);

      default:
        return lightBlue;
    }
  }

  Color statusForeground(String status) {
    switch (status) {
      case 'Processing':
      case 'Submitted':
        return isDark ? const Color(0xFFFCD38A) : const Color(0xFFA46100);

      case 'Confirmed':
      case 'Ready for Release':
      case 'Completed':
        return isDark ? const Color(0xFF86EFAC) : const Color(0xFF14794F);

      case 'Rejected':
      case 'Cancelled':
      case 'Missed':
        return isDark ? const Color(0xFFFDA4AF) : const Color(0xFFC33345);

      default:
        return blue;
    }
  }

  Widget statusBadge(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: statusBackground(status),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: statusForeground(status),
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ================= DATE FILTER =================

  Widget dateFilter() {
    return InkWell(
      onTap: selectAppointmentDate,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
        ),
        decoration: BoxDecoration(
          color: surface,
          border: Border.all(
            color: border,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_month_outlined,
              color: blue,
              size: 20,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                selectedDate == null
                    ? 'Select appointment date'
                    : displayDate(
                  formatDateForApi(selectedDate!),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selectedDate == null
                      ? muted
                      : navy,
                  fontSize: 13,
                  fontWeight: selectedDate == null
                      ? FontWeight.normal
                      : FontWeight.w600,
                ),
              ),
            ),

            if (selectedDate != null)
              IconButton(
                tooltip: 'Clear date',
                constraints: const BoxConstraints(
                  minWidth: 30,
                  minHeight: 30,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: muted,
                ),
                onPressed: () {
                  setState(() {
                    selectedDate = null;
                  });
                },
              )
            else
              Icon(
                Icons.keyboard_arrow_down,
                color: muted,
              ),
          ],
        ),
      ),
    );
  }

  // ================= REFERENCE FILTER =================

  Widget referenceFilter() {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: referenceController,
        textInputAction: TextInputAction.search,
        onChanged: (value) {
          setState(() {
            referenceQuery = value;
          });
        },
        style: TextStyle(
          color: navy,
          fontSize: 13,
        ),
        decoration: InputDecoration(
          hintText: 'Enter reference number',
          hintStyle: TextStyle(
            color: muted,
            fontSize: 13,
          ),
          prefixIcon: Icon(
            Icons.search,
            color: blue,
            size: 21,
          ),
          suffixIcon: referenceQuery.isNotEmpty
              ? IconButton(
            tooltip: 'Clear reference',
            icon: Icon(
              Icons.close,
              color: muted,
              size: 18,
            ),
            onPressed: () {
              referenceController.clear();

              setState(() {
                referenceQuery = '';
              });
            },
          )
              : null,
          filled: true,
          fillColor: surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: border,
              width: 1.5,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: blue,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ================= FILTER BAR =================

  Widget filterBar(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.filter_list,
              color: navy,
              size: 21,
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                'Filter Requests',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            if (hasActiveFilters)
              TextButton(
                onPressed: clearFilters,
                child: Text(
                  isDesktop
                      ? 'Clear Filters'
                      : 'Clear',
                ),
              ),
          ],
        ),

        const SizedBox(height: 10),

        if (isDesktop)
          Row(
            children: [
              SizedBox(
                width: 245,
                child: dateFilter(),
              ),

              const SizedBox(width: 12),

              SizedBox(
                width: 280,
                child: referenceFilter(),
              ),
            ],
          )
        else
          Column(
            children: [
              dateFilter(),

              const SizedBox(height: 10),

              referenceFilter(),
            ],
          ),
      ],
    );
  }

  // ================= REQUEST DETAILS POPUP =================

  void showRequestDetails(
      BuildContext context,
      Map<String, dynamic> request,
      ) {
    final status = requestStatus(request);

    Widget detailRow(String label, String value) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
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

            const SizedBox(height: 4),

            Text(
              value,
              style: TextStyle(
                color: navy,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text(
          requestTitle(request),
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                statusBadge(status),

                const SizedBox(height: 18),

                detailRow(
                  'Request Reference',
                  requestId(request),
                ),

                detailRow(
                  'Status',
                  status,
                ),

                detailRow(
                  'Appointment Date',
                  appointmentDate(request),
                ),

                detailRow(
                  'Appointment Time',
                  appointmentTime(request),
                ),

                detailRow(
                  'Submitted',
                  submittedDate(request),
                ),

                if (requestValue(
                  request,
                  ['remarks', 'reason'],
                ).isNotEmpty)
                  detailRow(
                    'Remarks',
                    requestValue(
                      request,
                      ['remarks', 'reason'],
                    ),
                  ),

                if (status == 'Cancelled') ...[
                  detailRow(
                    'Cancellation Reason',
                    requestValue(
                      request,
                      ['cancellation_reason'],
                      fallback: 'Not specified',
                    ),
                  ),

                  if (requestValue(
                    request,
                    ['cancellation_notes'],
                  ).isNotEmpty)
                    detailRow(
                      'Cancellation Notes',
                      requestValue(
                        request,
                        ['cancellation_notes'],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext),
            child: Text(
              'Close',
              style: TextStyle(
                color: blue,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= CANCELLATION CONDITION =================

  bool canCancelAppointment(
      Map<String, dynamic> request,
      ) {
    if (requestStatus(request) != 'Confirmed') {
      return false;
    }

    final date = requestValue(
      request,
      ['student_requestDate', 'appointment_date'],
    );

    final time = requestValue(
      request,
      ['student_requestTime', 'appointment_time'],
    );

    final parsedDate = DateTime.tryParse(date);

    if (parsedDate == null) return false;

    final match = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*(AM|PM)?$',
    ).firstMatch(time.trim().toUpperCase());

    if (match == null) return false;

    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final period = match.group(3);

    if (period != null && (hour < 1 || hour > 12)) {
      return false;
    }

    if (period == 'PM' && hour != 12) {
      hour += 12;
    } else if (period == 'AM' && hour == 12) {
      hour = 0;
    }

    if (hour > 23 || minute > 59) return false;

    final scheduledAt = DateTime(
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      hour,
      minute,
    );

    return scheduledAt.isAfter(DateTime.now());
  }

  // ================= CANCEL APPOINTMENT =================

  Future<void> showCancelAppointmentDialog(
      Map<String, dynamic> request,
      ) async {
    if (cancellingAppointment) return;

    if (!canCancelAppointment(request)) return;

    final appointmentId =
    request['appointment_id']?.toString();

    if (appointmentId == null ||
        appointmentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Appointment ID is missing.',
          ),
        ),
      );

      return;
    }

    bool submitting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              dialogContext,
              setDialogState,
              ) {
            return PopScope(
              canPop: !submitting,
              child: AlertDialog(
                backgroundColor: surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                title: Text(
                  'Cancel Appointment',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: const Text(
                  'Are you sure you want to cancel this '
                      'appointment? Your reserved slot will '
                      'become available to other students.',
                ),
                actions: [
                  TextButton(
                    onPressed: submitting
                        ? null
                        : () =>
                        Navigator.pop(dialogContext),
                    child: const Text(
                      'Keep Appointment',
                    ),
                  ),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                      setDialogState(() {
                        submitting = true;
                      });

                      setState(() {
                        cancellingAppointment = true;
                      });

                      try {
                        await ApiService
                            .cancelAppointment(
                          appointmentId: appointmentId,
                        );

                        if (!mounted) return;

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }

                        ScaffoldMessenger.of(context)
                            .showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Appointment cancelled '
                                  'successfully.',
                            ),
                            backgroundColor:
                            Colors.green,
                          ),
                        );

                        await loadRequests(
                          refresh: true,
                        );

                      } catch (error) {
                        if (!mounted) return;

                        ScaffoldMessenger.of(context)
                            .showSnackBar(
                          SnackBar(
                            content: Text(
                              error
                                  .toString()
                                  .replaceFirst(
                                'Exception: ',
                                '',
                              ),
                            ),
                            backgroundColor:
                            Colors.red,
                          ),
                        );

                        if (dialogContext.mounted) {
                          setDialogState(() {
                            submitting = false;
                          });
                        }

                      } finally {
                        if (mounted) {
                          setState(() {
                            cancellingAppointment =
                            false;
                          });
                        }
                      }
                    },
                    child: submitting
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Text(
                      'Confirm Cancellation',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ================= CANCEL BUTTON =================

  Widget cancelButton(
      Map<String, dynamic> request,
      bool isDesktop,
      ) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: cancellingAppointment
            ? null
            : () => showCancelAppointmentDialog(
          request,
        ),
        icon: const Icon(
          Icons.cancel_outlined,
          size: 17,
        ),
        label: Text(
          'Cancel Appointment',
          style: TextStyle(
            fontSize: isDesktop ? 13 : 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: statusForeground('Cancelled'),
          side: BorderSide(
            color: isDark ? const Color(0xFF87515D) : const Color(0xFFE8B7BD),
          ),
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  // ================= MOBILE RECTANGULAR REQUEST TILE =================

  Widget mobileRequestCard(
      Map<String, dynamic> request,
      ) {
    final status = requestStatus(request);
    final canCancel = canCancelAppointment(request);

    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: border,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // CLICKABLE REQUEST DETAILS

          InkWell(
            onTap: () {
              showRequestDetails(context, request);
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  // ICON, TITLE AND REFERENCE

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: lightBlue,
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.receipt_long_outlined,
                          color: blue,
                          size: 24,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              requestTitle(request),
                              style: TextStyle(
                                color: navy,
                                fontSize: 14,
                                fontWeight:
                                FontWeight.bold,
                                height: 1.3,
                              ),
                            ),

                            const SizedBox(height: 5),

                            Text(
                              requestId(request),
                              maxLines: 1,
                              overflow:
                              TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 8),

                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: blue,
                        size: 16,
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // APPOINTMENT DATE AND STATUS

                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment:
                      WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              color: muted,
                              size: 15,
                            ),

                            const SizedBox(width: 6),

                            Text(
                              appointmentDate(request),
                              style: TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),

                        statusBadge(status),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // CANCEL APPOINTMENT BUTTON

          if (canCancel) ...[
            Divider(
              height: 1,
              thickness: 1,
              color: border,
              indent: 14,
              endIndent: 14,
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(
                14,
                6,
                14,
                8,
              ),
              child: cancelButton(
                request,
                false,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ================= DESKTOP REQUEST CARD =================

  Widget desktopRequestCard(
      Map<String, dynamic> request,
      ) {
    final status = requestStatus(request);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: border,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          statusBadge(status),

          const SizedBox(height: 14),

          Text(
            requestTitle(request),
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
            requestId(request),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: muted,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Appointment ${appointmentDate(request)}',
            style: TextStyle(
              fontSize: 12,
              color: muted,
            ),
          ),

          const Spacer(),

          if (canCancelAppointment(request)) ...[
            cancelButton(request, true),

            const SizedBox(height: 6),
          ],

          InkWell(
            onTap: () {
              showRequestDetails(context, request);
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Request Details',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: blue,
                    ),
                  ),

                  SizedBox(width: 6),

                  Icon(
                    Icons.arrow_forward,
                    color: blue,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= REQUEST LIST =================

  Widget buildRequestList(
      bool isDesktop,
      int columns,
      ) {
    final visibleRequests = filteredRequests;

    if (loading) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(45),
          child: CircularProgressIndicator(
            color: blue,
          ),
        ),
      );
    }

    if (loadError != null) {
      return errorState();
    }

    if (requests.isEmpty) {
      return emptyState();
    }

    if (visibleRequests.isEmpty) {
      return noMatchingRequests();
    }

    // DESKTOP GRID

    if (isDesktop) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: visibleRequests.length,
        gridDelegate:
        SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 290,
        ),
        itemBuilder: (context, index) {
          return desktopRequestCard(
            visibleRequests[index],
          );
        },
      );
    }

    // MOBILE RECTANGULAR LIST

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: visibleRequests.length,
      separatorBuilder: (context, index) {
        return const SizedBox(height: 10);
      },
      itemBuilder: (context, index) {
        return mobileRequestCard(
          visibleRequests[index],
        );
      },
    );
  }

  // ================= NEW REQUEST NAVIGATION =================

  Future<void> openNewServiceRequest() async {
    if (widget.onNewServiceRequest != null) {
      widget.onNewServiceRequest!();
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ServicesScreen(),
      ),
    );

    if (mounted) {
      await loadRequests(refresh: true);
    }
  }

  // ================= NEW REQUEST BUTTON =================

  Widget newRequestButton(bool isDesktop) {
    return SizedBox(
      width: isDesktop ? 235 : double.infinity,
      height: isDesktop ? 48 : 50,
      child: ElevatedButton.icon(
        onPressed: openNewServiceRequest,
        icon: const Icon(
          Icons.add_circle_outline,
          size: 21,
        ),
        label: Text(
          'New Service Request',
          style: TextStyle(
            fontSize: isDesktop ? 14 : 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: brandBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // ================= EMPTY STATE =================

  Widget emptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 40,
      ),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.assignment_outlined,
            size: 48,
            color: muted,
          ),

          const SizedBox(height: 15),

          Text(
            'No requests yet',
            style: TextStyle(
              color: navy,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'You have not submitted any '
                'appointment requests yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
            ),
          ),

          const SizedBox(height: 20),

          newRequestButton(false),
        ],
      ),
    );
  }

  // ================= NO MATCHING REQUESTS =================

  Widget noMatchingRequests() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 40,
      ),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: muted,
          ),

          const SizedBox(height: 15),

          Text(
            'No matching requests',
            style: TextStyle(
              color: navy,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'No appointments match the selected '
                'date or reference number.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
            ),
          ),

          const SizedBox(height: 20),

          OutlinedButton.icon(
            onPressed: clearFilters,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Clear Filters'),
          ),
        ],
      ),
    );
  }

  // ================= ERROR STATE =================

  Widget errorState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.redAccent,
            size: 42,
          ),

          const SizedBox(height: 12),

          Text(
            loadError ?? 'Could not load requests.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
            ),
          ),

          const SizedBox(height: 16),

          ElevatedButton(
            onPressed: () => loadRequests(),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  // ================= REFRESH BUTTON =================

  Widget refreshButton(bool isDesktop) {
    final iconColor =
    isDesktop ? blue : Colors.white;

    return IconButton(
      tooltip: 'Refresh requests',
      onPressed: loading || refreshing
          ? null
          : () => loadRequests(refresh: true),
      icon: refreshing
          ? SizedBox(
        width: 19,
        height: 19,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: iconColor,
        ),
      )
          : Icon(
        Icons.refresh,
        color: iconColor,
        size: 24,
      ),
    );
  }

  // ================= MOBILE NAVY HEADER =================

  Widget mobileHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF2857D9),
            Color(0xFF559BFF),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      child: Row(
        children: [

          // BACK BUTTON

          if (Navigator.canPop(context)) ...[
            IconButton(
              tooltip: 'Back',
              onPressed: () {
                Navigator.maybePop(context);
              },
              icon: const Icon(
                Icons.arrow_back,
                color: Colors.white,
              ),
            ),

            const SizedBox(width: 4),
          ],

          // PAGE TITLE

          const Expanded(
            child: Text(
              'My Requests',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          // REFRESH BUTTON

          refreshButton(false),
        ],
      ),
    );
  }

  // ================= DESKTOP HEADER =================

  Widget desktopHeader() {
    return Row(
      children: [

        if (Navigator.canPop(context)) ...[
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
        ],

        Expanded(
          child: Text(
            'My Requests',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
        ),

        refreshButton(true),

        const SizedBox(width: 10),

        newRequestButton(true),
      ],
    );
  }

  // ================= MAIN PAGE =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {

            final isDesktop =
                constraints.maxWidth >= 700;

            final columns =
            constraints.maxWidth >= 1100
                ? 3
                : constraints.maxWidth >= 700
                ? 2
                : 1;

            return Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [

                // FIXED MOBILE NAVY HEADER

                if (!isDesktop)
                  mobileHeader(),

                // SCROLLABLE CONTENT

                Expanded(
                  child: RefreshIndicator(
                    color: blue,
                    onRefresh: () =>
                        loadRequests(refresh: true),
                    child: SingleChildScrollView(
                      physics:
                      const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 28 : 18,
                        isDesktop ? 26 : 18,
                        isDesktop ? 28 : 18,
                        28,
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [

                          // DESKTOP HEADER

                          if (isDesktop) ...[
                            desktopHeader(),

                            const SizedBox(height: 8),
                          ],

                          // PAGE DESCRIPTION

                          Text(
                            'Track your appointment requests '
                                'and view their current status.',
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                              height: 1.5,
                            ),
                          ),

                          const SizedBox(height: 20),

                          // FILTERS

                          if (!loading &&
                              loadError == null &&
                              requests.isNotEmpty) ...[
                            filterBar(isDesktop),

                            SizedBox(
                              height: isDesktop ? 20 : 16,
                            ),
                          ],

                          // REQUEST LIST

                          buildRequestList(
                            isDesktop,
                            columns,
                          ),

                          // MOBILE NEW REQUEST BUTTON

                          if (!isDesktop &&
                              requests.isNotEmpty &&
                              loadError == null &&
                              !loading) ...[
                            const SizedBox(height: 18),

                            newRequestButton(false),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
