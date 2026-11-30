import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/admin_theme.dart';

class AdminActivityLogScreen extends StatefulWidget {
  const AdminActivityLogScreen({super.key});

  @override
  State<AdminActivityLogScreen> createState() =>
      _AdminActivityLogScreenState();
}

class _AdminActivityLogScreenState
    extends State<AdminActivityLogScreen> {

  // ================= COLORS =================

  AdminTheme get adminTheme => AdminTheme.of(context);
  bool get isDark => adminTheme.isDark;
  Color get background => adminTheme.background;
  Color get cardColor => adminTheme.cardColor;
  Color get green => adminTheme.green;
  Color get brightGreen => adminTheme.brightGreen;
  Color get border => adminTheme.border;
  Color get muted => adminTheme.muted;
  Color get red => adminTheme.danger;
  Color get textPrimary => adminTheme.textPrimary;

  // ================= STATE =================

  bool isLoading = true;
  bool isAuthorized = false;
  bool isUpdating = false;

  int selectedTab = 0;
  DateTime? selectedActivityDate;
  final TextEditingController activitySearchController = TextEditingController();

  String? errorMessage;

  Map<String, dynamic> accountData = {};

  List<dynamic> accounts = [];
  List<dynamic> activities = [];

  // ================= INITIALIZATION =================

  @override
  void initState() {
    super.initState();
    verifyAccess();
  }

  @override
  void dispose() {
    activitySearchController.dispose();
    super.dispose();
  }

  // ================= VERIFY SUPER ADMIN =================

  Future<void> verifyAccess() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Authentication required.');
      }

      final result = await user.getIdTokenResult(true);

      if (result.claims?['admin'] != true ||
          result.claims?['super_admin'] != true) {
        throw Exception('Super Admin access required.');
      }

      if (!mounted) return;

      setState(() {
        isAuthorized = true;
      });

      await loadData();

    } catch (error) {
      if (!mounted) return;

      setState(() {
        isAuthorized = false;
        isLoading = false;
        errorMessage = 'Super Admin access required.';
      });
    }
  }

  // ================= LOAD DATA =================

  Future<void> loadData() async {
    if (!mounted || !isAuthorized) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getAdminAccounts(),
        ApiService.getAdminActivityLogs(),
      ]);

      if (!mounted) return;

      final data = Map<String, dynamic>.from(
        results[0] as Map,
      );

      setState(() {
        accountData = data;

        accounts = List<dynamic>.from(
          data['accounts'] ?? [],
        );

        activities = List<dynamic>.from(
          results[1] as List,
        );
      });

    } catch (error) {
      if (!mounted) return;

      setState(() {
        accountData = {};
        accounts = [];
        activities = [];

        errorMessage = error.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });

    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ================= FORMAT DATE AND TIME =================

  String formatDateTime(dynamic value) {
    if (value == null) return 'Not available';

    final parsed = DateTime.tryParse(
      value.toString(),
    );

    if (parsed == null) return 'Not available';

    final date = parsed.toUtc().add(
      const Duration(hours: 8),
    );

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final hour = date.hour % 12 == 0
        ? 12
        : date.hour % 12;

    final minute = date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year} • '
        '$hour:$minute $period';
  }

  // ================= SNACKBAR =================

  void showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: isError
            ? const Color(0xFF9B3030)
            : green,
      ),
    );
  }

  // ================= ACCOUNT CONFIRMATION =================

  Future<void> confirmAccountAction(
      Map<String, dynamic> account,
      ) async {
    if (isUpdating || isLoading || !isAuthorized) return;

    final uid = account['uid']?.toString() ?? '';
    final email = account['email']?.toString() ?? '';
    final disabled = account['disabled'] == true;

    final currentUid =
        FirebaseAuth.instance.currentUser?.uid;

    if (uid.isEmpty ||
        currentUid == null ||
        uid == currentUid ||
        account['role'] != 'admin') {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: border),
          ),

          title: Row(
            children: [
              Icon(
                disabled
                    ? Icons.person_add_alt_1
                    : Icons.warning_amber_rounded,
                color: disabled ? brightGreen : red,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  disabled
                      ? 'Reactivate Administrator'
                      : 'Deactivate Administrator',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 20,
                  ),
                ),
              ),
            ],
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                email,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              Text(
                disabled
                    ? 'This administrator will be allowed '
                    'to sign in and access the Admin Portal again.'
                    : 'This administrator will no longer '
                    'be allowed to sign in. Existing sessions '
                    'will be revoked until the account is reactivated.',
                style: TextStyle(
                  color: muted,
                  height: 1.5,
                ),
              ),
            ],
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(
                'Cancel',
                style: TextStyle(color: muted),
              ),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: disabled
                    ? green
                    : const Color(0xFFB83232),
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: Text(
                disabled ? 'Reactivate' : 'Deactivate',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted || isUpdating) {
      return;
    }

    await updateAccount(
      uid: uid,
      disabled: disabled,
    );
  }

  // ================= UPDATE ACCOUNT =================

  Future<void> updateAccount({
    required String uid,
    required bool disabled,
  }) async {
    if (isUpdating || !isAuthorized) return;

    setState(() {
      isUpdating = true;
    });

    try {
      final result = disabled
          ? await ApiService.reactivateAdmin(uid: uid)
          : await ApiService.deactivateAdmin(uid: uid);

      if (!mounted) return;

      if (result['audit_logged'] == false) {
        showMessage(
          'Account status updated, but activity '
              'logging failed.',
          isError: true,
        );
      } else {
        showMessage(
          result['message']?.toString() ??
              'Account updated successfully.',
        );
      }

    } catch (error) {
      if (!mounted) return;

      showMessage(
        error.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );

    } finally {
      if (mounted) {
        // Refresh even after an error because the
        // backend may have partially completed an update.
        await loadData();

        if (mounted) {
          setState(() {
            isUpdating = false;
          });
        }
      }
    }
  }

  // ================= SHARED CARD =================

  Widget panel({
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  // ================= STATISTICS CARD =================

  Widget statCard({
    required String title,
    required dynamic value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: panel(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withAlpha(25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: color,
                size: 27,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${value ?? 0}',
                    style: TextStyle(
                      color: color,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    title,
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
      ),
    );
  }

  // ================= PAGE HEADER =================

  Widget buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Activity Log',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              SizedBox(height: 8),

              Text(
                'Monitor administrator accounts, '
                    'login history and administrative actions.',
                style: TextStyle(
                  color: muted,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),

        OutlinedButton.icon(
          onPressed: isLoading || isUpdating
              ? null
              : loadData,

          icon: const Icon(Icons.refresh),

          label: const Text('Refresh'),

          style: OutlinedButton.styleFrom(
            foregroundColor: brightGreen,
            side: BorderSide(color: border),
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 15,
            ),
          ),
        ),
      ],
    );
  }

  // ================= STATISTICS =================

  Widget buildStatistics() {
    return Row(
      children: [
        statCard(
          title: 'Total Administrators',
          value: accountData['total'],
          icon: Icons.groups_outlined,
          color: textPrimary,
        ),

        const SizedBox(width: 15),

        statCard(
          title: 'Active Accounts',
          value: accountData['active'],
          icon: Icons.verified_user_outlined,
          color: brightGreen,
        ),

        const SizedBox(width: 15),

        statCard(
          title: 'Deactivated Accounts',
          value: accountData['deactivated'],
          icon: Icons.person_off_outlined,
          color: red,
        ),
      ],
    );
  }

  // ================= TAB BUTTON =================

  Widget tabButton(
      String title,
      IconData icon,
      int index,
      ) {
    final selected = selectedTab == index;

    return InkWell(
      borderRadius: BorderRadius.circular(9),

      onTap: () {
        setState(() {
          selectedTab = index;
        });
      },

      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),

        decoration: BoxDecoration(
          color: selected
              ? brightGreen
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),

        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? (isDark ? background : Colors.white) : muted,
            ),

            const SizedBox(width: 9),

            Text(
              title,
              style: TextStyle(
                color: selected ? (isDark ? background : Colors.white) : muted,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= TABS =================

  Widget buildTabs() {
    return Container(
      padding: const EdgeInsets.all(5),

      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tabButton(
            'Admin Accounts',
            Icons.manage_accounts_outlined,
            0,
          ),

          const SizedBox(width: 5),

          tabButton(
            'Activity History',
            Icons.history,
            1,
          ),
        ],
      ),
    );
  }

  // ================= STATUS BADGE =================

  Widget statusBadge(bool disabled) {
    final color = disabled ? red : brightGreen;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),

      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),

          const SizedBox(width: 7),

          Text(
            disabled ? 'Deactivated' : 'Active',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ================= ADMIN ACCOUNT CARD =================

  Widget accountCard(Map<String, dynamic> account) {
    final uid = account['uid']?.toString() ?? '';

    final email =
        account['email']?.toString() ?? 'Unknown email';

    final displayName =
        account['display_name']?.toString().trim() ?? '';

    final isSuperAdmin =
        account['role'] == 'super_admin';

    final disabled =
        account['disabled'] == true;

    final currentUid =
        FirebaseAuth.instance.currentUser?.uid;

    final isProtected =
        isSuperAdmin ||
            uid.isEmpty ||
            currentUid == null ||
            uid == currentUid ||
            account['role'] != 'admin';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),

      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,

            decoration: BoxDecoration(
              color: isSuperAdmin
                  ? (isDark ? const Color(0xFF103D2F) : const Color(0xFFE0F2E9))
                  : (isDark ? const Color(0xFF263A34) : const Color(0xFFEFF4F1)),
              borderRadius: BorderRadius.circular(13),
            ),

            child: Icon(
              isSuperAdmin
                  ? Icons.admin_panel_settings_outlined
                  : Icons.person_outline,
              color: isSuperAdmin
                  ? brightGreen
                  : muted,
              size: 28,
            ),
          ),

          const SizedBox(width: 15),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName.isEmpty
                      ? email
                      : displayName,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (displayName.isNotEmpty) ...[
                  const SizedBox(height: 5),

                  Text(
                    email,
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ],

                const SizedBox(height: 7),

                Text(
                  isSuperAdmin
                      ? 'Super Admin'
                      : 'Regular Admin',
                  style: TextStyle(
                    color: isSuperAdmin
                        ? brightGreen
                        : muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Last login (PHT)',
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  formatDateTime(account['last_login']),
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          statusBadge(disabled),

          const SizedBox(width: 18),

          SizedBox(
            width: 135,

            child: isProtected
                ? Row(
              mainAxisAlignment:
              MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline,
                  color: muted,
                  size: 16,
                ),

                SizedBox(width: 6),

                Text(
                  'Protected',
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
              ],
            )
                : OutlinedButton(
              onPressed: isUpdating || isLoading
                  ? null
                  : () => confirmAccountAction(account),

              style: OutlinedButton.styleFrom(
                foregroundColor: disabled
                    ? brightGreen
                    : red,

                side: BorderSide(
                  color: disabled
                      ? brightGreen
                      : red,
                ),

                padding: const EdgeInsets.symmetric(
                  vertical: 13,
                ),
              ),

              child: Text(
                disabled
                    ? 'Reactivate'
                    : 'Deactivate',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= ADMIN ACCOUNTS PANEL =================

  Widget buildAccounts() {
    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Administrator Accounts',
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            'Manage administrator access to Acadease.',
            style: TextStyle(
              color: muted,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 18),

          if (accounts.isEmpty)
            Padding(
              padding: EdgeInsets.all(30),
              child: Center(
                child: Text(
                  'No administrator accounts found.',
                  style: TextStyle(color: muted),
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 850,
                ),
                child: SizedBox(
                  width: MediaQuery.of(context).size.width - 344
                      < 850
                      ? 850
                      : MediaQuery.of(context).size.width - 344,
                  child: Column(
                    children: [
                      for (int i = 0; i < accounts.length; i++) ...[
                        accountCard(
                          Map<String, dynamic>.from(
                            accounts[i] as Map,
                          ),
                        ),

                        if (i < accounts.length - 1)
                          Divider(
                            color: border,
                            height: 1,
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ================= ACTIVITY HELPERS =================

  String activityTitle(String action) {
    switch (action) {
      case 'LOGIN':
        return 'Successful Login';

      case 'DEACTIVATE_ADMIN':
        return 'Administrator Deactivated';

      case 'REACTIVATE_ADMIN':
        return 'Administrator Reactivated';

      default:
        return action.replaceAll('_', ' ');
    }
  }

  IconData activityIcon(String action) {
    switch (action) {
      case 'LOGIN':
        return Icons.login;

      case 'DEACTIVATE_ADMIN':
        return Icons.person_off_outlined;

      case 'REACTIVATE_ADMIN':
        return Icons.person_add_alt_1;

      default:
        return Icons.history;
    }
  }

  Color activityColor(String action) {
    switch (action) {
      case 'DEACTIVATE_ADMIN':
        return red;

      case 'LOGIN':
      case 'REACTIVATE_ADMIN':
        return brightGreen;

      default:
        return muted;
    }
  }

  // ================= ACTIVITY RECORD =================

  Widget activityCard(Map<String, dynamic> activity) {
    final action =
        activity['action']?.toString() ?? 'UNKNOWN';

    final email =
        activity['admin_email']?.toString() ??
            'Unknown administrator';

    final description =
        activity['description']?.toString() ?? '';

    final isSuperAdmin =
        activity['admin_role'] == 'super_admin';

    final color = activityColor(action);

    final timestamp = action == 'LOGIN'
        ? activity['login_at'] ?? activity['timestamp']
        : activity['timestamp'];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(
              activityIcon(action),
              color: color,
              size: 23,
            ),
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activityTitle(action),
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  description,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  '$email • '
                      '${isSuperAdmin ? "Super Admin" : "Admin"}',
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 15),

          Text(
            formatDateTime(timestamp),
            style: TextStyle(
              color: muted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ================= ACTIVITY HISTORY PANEL =================

  // Use the same timestamp as the activity card and group in PHT.
  DateTime? activityDateTime(Map<String, dynamic> activity) {
    final value = activity['action'] == 'LOGIN'
        ? activity['login_at'] ?? activity['timestamp']
        : activity['timestamp'];
    return DateTime.tryParse(value?.toString() ?? '')
        ?.toUtc().add(const Duration(hours: 8));
  }

  DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime get todayPht => dateOnly(
      DateTime.now().toUtc().add(const Duration(hours: 8)));

  String activityDateLabel(DateTime? date) {
    if (date == null) return 'Unknown date';
    final label = MaterialLocalizations.of(context).formatFullDate(date);
    if (date == todayPht) return 'Today — $label';
    if (date == DateTime(todayPht.year, todayPht.month, todayPht.day - 1)) {
      return 'Yesterday — $label';
    }
    return label;
  }

  Future<void> selectActivityDate() async {
    final today = todayPht;
    var first = DateTime(2000);
    for (final item in activities) {
      final date = activityDateTime(Map<String, dynamic>.from(item as Map));
      if (date != null && dateOnly(date).isBefore(first)) {
        first = dateOnly(date);
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedActivityDate ?? today,
      currentDate: today,
      firstDate: first,
      lastDate: today,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: green,
            brightness: isDark ? Brightness.dark : Brightness.light,
          ),
        ),
        child: child!,
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => selectedActivityDate = dateOnly(picked));
  }

  bool matchesActivitySearch(Map<String, dynamic> record) {
    final query = activitySearchController.text.trim().toLowerCase();
    if (query.isEmpty) return true;
    final email = record['admin_email']?.toString() ?? '';
    final role = record['admin_role'] == 'super_admin'
        ? 'Super Admin' : 'Regular Admin';
    final names = <String>[record['admin_name']?.toString() ?? ''];
    for (final item in accounts) {
      if (item is Map && email.isNotEmpty &&
          item['email']?.toString().toLowerCase() == email.toLowerCase()) {
        names.add(item['display_name']?.toString() ?? '');
      }
    }
    return [email, role, ...names].any(
          (value) => value.toLowerCase().contains(query),
    );
  }

  Widget buildActivitySearch() {
    return SizedBox(
      width: 280,
      child: TextField(
        controller: activitySearchController,
        onChanged: (_) => setState(() {}),
        style: TextStyle(color: textPrimary, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search administrator...',
          hintStyle: TextStyle(color: muted, fontSize: 13),
          prefixIcon: Icon(Icons.search, color: brightGreen, size: 20),
          suffixIcon: activitySearchController.text.isEmpty ? null : IconButton(
            tooltip: 'Clear search',
            icon: Icon(Icons.close, color: muted, size: 18),
            onPressed: () => setState(() => activitySearchController.clear()),
          ),
          isDense: true,
          filled: true,
          fillColor: cardColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: brightGreen)),
        ),
      ),
    );
  }

  Widget buildActivityHistory() {
    final records = activities.map((item) =>
    Map<String, dynamic>.from(item as Map)).toList();
    records.sort((a, b) {
      final first = activityDateTime(a);
      final second = activityDateTime(b);
      if (first == null) return second == null ? 0 : 1;
      if (second == null) return -1;
      return second.compareTo(first);
    });
    final groups = <DateTime?, List<Map<String, dynamic>>>{};
    for (final record in records) {
      if (!matchesActivitySearch(record)) continue;
      final timestamp = activityDateTime(record);
      final day = timestamp == null ? null : dateOnly(timestamp);
      if (selectedActivityDate != null && day != selectedActivityDate) {
        continue;
      }
      groups.putIfAbsent(day, () => []).add(record);
    }

    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text('Activity History', style: TextStyle(
                  color: textPrimary, fontSize: 18,
                  fontWeight: FontWeight.bold,
                )),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 8,
                  children: [
                    buildActivitySearch(),
                    OutlinedButton.icon(
                      onPressed: selectActivityDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(selectedActivityDate == null
                          ? 'All dates'
                          : MaterialLocalizations.of(context)
                          .formatMediumDate(selectedActivityDate!)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: brightGreen,
                        side: BorderSide(color: border),
                      ),
                    ),
                    if (selectedActivityDate != null)
                      TextButton(
                        onPressed: () => setState(() => selectedActivityDate = null),
                        child: Text('Clear filter', style: TextStyle(color: brightGreen)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Text('Recent administrator login and account management records. '
              'All times are in PHT. Search and date filters apply to loaded records.',
              style: TextStyle(color: muted, fontSize: 13)),
          const SizedBox(height: 20),
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(child: Text(
                activitySearchController.text.trim().isNotEmpty
                    ? 'No matching administrator activity found.'
                    : selectedActivityDate == null
                    ? 'No activity records found.'
                    : 'No loaded activity records for this date.',
                style: TextStyle(color: muted),
              )),
            ),
          for (final group in groups.entries) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: brightGreen.withAlpha(18),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: border),
              ),
              child: Row(children: [
                Icon(Icons.calendar_today_outlined, color: brightGreen, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(activityDateLabel(group.key),
                    style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600))),
                Text('${group.value.length} ${group.value.length == 1 ? "activity" : "activities"}',
                    style: TextStyle(color: muted, fontSize: 12)),
              ]),
            ),
            for (int i = 0; i < group.value.length; i++) ...[
              activityCard(group.value[i]),
              if (i < group.value.length - 1) Divider(color: border, height: 1),
            ],
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  // ================= ERROR DISPLAY =================

  Widget buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: red,
            size: 45,
          ),

          const SizedBox(height: 15),

          Text(
            errorMessage ?? 'Unable to load activity logs.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textPrimary,
            ),
          ),

          const SizedBox(height: 15),

          OutlinedButton.icon(
            onPressed: isAuthorized
                ? loadData
                : verifyAccess,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: brightGreen,
            ),
          ),
        ],
      ),
    );
  }

  // ================= MAIN BUILD =================

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: brightGreen,
        ),
      );
    }

    if (!isAuthorized || errorMessage != null) {
      return buildError();
    }

    return Container(
      color: background,

      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildHeader(),

            const SizedBox(height: 25),

            if (isUpdating) ...[
              LinearProgressIndicator(
                color: brightGreen,
                backgroundColor: cardColor,
              ),

              const SizedBox(height: 15),
            ],

            buildStatistics(),

            const SizedBox(height: 25),

            buildTabs(),

            const SizedBox(height: 20),

            if (selectedTab == 0)
              buildAccounts()
            else
              buildActivityHistory(),

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}
