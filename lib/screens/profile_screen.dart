import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/fcm_service.dart';
import '../services/api_service.dart';
import '../theme/theme_controller.dart';
import 'notifications_dot.dart';
import 'notifications_screen.dart';

const Color _blue = Color(0xFF2859D9);

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onLogout;
  final bool focusNotificationSettings;

  const ProfileScreen({
    super.key,
    this.onLogout,
    this.focusNotificationSettings = false,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final GlobalKey _notificationSettingsKey = GlobalKey();

  // ================= DYNAMIC THEME COLORS =================

  bool get isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get pageBackground =>
      Theme.of(context).scaffoldBackgroundColor;

  Color get cardBackground =>
      Theme.of(context).colorScheme.surface;

  Color get primaryText =>
      Theme.of(context).colorScheme.onSurface;

  Color get secondaryText =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  Color get accentColor =>
      Theme.of(context).colorScheme.primary;

  Color get borderColor =>
      Theme.of(context).colorScheme.outline;

  Color get softBlue => isDark
      ? const Color(0xFF253B60)
      : const Color(0xFFEAF1FF);

  StreamSubscription<User?>? _authSubscription;

  String? loadedUid;
  Map<String, dynamic>? studentData;

  static const _avatarIds = <String>[
    'male_01', 'male_02', 'male_03', 'male_04', 'male_05',
    'female_01', 'female_02', 'female_03', 'female_04', 'female_05',
  ];
  bool savingAvatar = false;

  String? get avatarId {
    final value = studentData?['avatar_id'];
    return value is String && _avatarIds.contains(value) ? value : null;
  }

  bool loadingProfile = true;
  String? profileError;

  bool notificationsEnabled = true;
  bool loadingPreferences = true;
  bool savingPreferences = false;
  String? preferenceError;

  bool enablingPhoneNotifications = false;
  bool phoneNotificationsReady = false;
  bool checkingPhoneNotifications = true;

  User? get currentUser => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();

    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen(
          _handleAuthChange,
        );

    _loadForUser(currentUser);
    if (widget.focusNotificationSettings) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = _notificationSettingsKey.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOut,
            alignment: 0.15,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _handleAuthChange(User? user) {
    if (!mounted) return;

    if (user?.uid != loadedUid) {
      _loadForUser(user);
    }
  }

  Future<void> _loadForUser(User? user) async {
    final uid = user?.uid;
    loadedUid = uid;

    setState(() {
      studentData = null;
      savingAvatar = false;
      profileError = null;
      loadingProfile = true;

      notificationsEnabled = true;
      loadingPreferences = true;
      savingPreferences = false;
      preferenceError = null;

      phoneNotificationsReady = false;
      enablingPhoneNotifications = false;
      checkingPhoneNotifications = uid != null;
    });

    if (uid == null) {
      setState(() {
        loadingProfile = false;
        loadingPreferences = false;
        profileError = 'Please sign in to view your profile.';
      });
      return;
    }

    await Future.wait([
      _loadStudent(uid),
      _loadPreferences(uid),
      _loadPhoneNotificationStatus(uid),
    ]);
  }

  // =====================================================
  // STUDENT PROFILE FROM FIRESTORE
  // =====================================================

  Future<void> _loadStudent(String uid) async {
    try {
      final matches = await FirebaseFirestore.instance
          .collection('students')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();

      if (!mounted || loadedUid != uid) return;

      final data = matches.docs.isNotEmpty
          ? matches.docs.first.data()
          : null;

      setState(() {
        studentData = data;
        loadingProfile = false;
        profileError = data == null
            ? 'No student record was found for this account.'
            : null;
      });
    } on FirebaseException catch (error) {
      debugPrint('Student profile error: ${error.code}');

      if (!mounted || loadedUid != uid) return;

      setState(() {
        loadingProfile = false;
        profileError = error.code == 'permission-denied'
            ? 'Unable to access your student record.'
            : 'Unable to load student information.';
      });
    } catch (error) {
      debugPrint('Student profile error: $error');

      if (!mounted || loadedUid != uid) return;

      setState(() {
        loadingProfile = false;
        profileError = 'Unable to load student information.';
      });
    }
  }

  // =====================================================
  // IN-APP NOTIFICATION PREFERENCES
  // =====================================================

  Future<void> _loadPreferences(String uid) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('student_preferences')
          .doc(uid)
          .get();

      if (!mounted || loadedUid != uid) return;

      setState(() {
        notificationsEnabled =
            snapshot.data()?['in_app_enabled'] as bool? ?? true;
        preferenceError = null;
      });
    } catch (error) {
      debugPrint('Preference loading error: $error');

      if (!mounted || loadedUid != uid) return;

      setState(() {
        preferenceError =
        'Unable to load notification preferences.';
      });
    } finally {
      if (mounted && loadedUid == uid) {
        setState(() => loadingPreferences = false);
      }
    }
  }

  Future<void> _updatePreferences(bool enabled) async {
    final uid = currentUser?.uid;

    if (uid == null ||
        uid != loadedUid ||
        savingPreferences ||
        loadingPreferences ||
        preferenceError != null) {
      return;
    }

    setState(() => savingPreferences = true);

    try {
      await FirebaseFirestore.instance
          .collection('student_preferences')
          .doc(uid)
          .set({
        'in_app_enabled': enabled,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted || loadedUid != uid) return;

      setState(() => notificationsEnabled = enabled);

      _message(
        enabled
            ? 'In-app notifications enabled.'
            : 'Optional in-app notifications disabled.',
      );
    } catch (error) {
      debugPrint('Preference update error: $error');

      if (mounted && loadedUid == uid) {
        _message('Unable to update notification preferences.');
      }
    } finally {
      if (mounted && loadedUid == uid) {
        setState(() => savingPreferences = false);
      }
    }
  }

  // =====================================================
  // FIREBASE CLOUD MESSAGING
  // =====================================================

  Future<void> _loadPhoneNotificationStatus(String uid) async {
    try {
      final enabled = await FcmService.isNotificationsEnabled();
      if (!mounted || loadedUid != uid) return;
      setState(() => phoneNotificationsReady = enabled);
    } catch (error) {
      debugPrint('Notification status error: $error');
      if (!mounted || loadedUid != uid) return;
      setState(() => phoneNotificationsReady = false);
    } finally {
      if (mounted && loadedUid == uid) {
        setState(() => checkingPhoneNotifications = false);
      }
    }
  }

  Future<void> _enablePhoneNotifications() async {
    final uid = currentUser?.uid;

    if (uid == null) {
      _message('Please sign in to enable phone notifications.');
      return;
    }

    if (enablingPhoneNotifications || checkingPhoneNotifications || loadedUid != uid) return;

    setState(() => enablingPhoneNotifications = true);

    try {
      final token = await FcmService.enableNotifications();

      if (!mounted || loadedUid != uid) return;

      if (token == null || token.isEmpty) {
        setState(() => phoneNotificationsReady = false);

        _message(FcmService.lastError ?? 'Unable to enable notifications.');
        return;
      }

      setState(() => phoneNotificationsReady = true);

      _message('Notification enabled successfully.');
    } catch (error) {
      debugPrint('Phone notification setup error: $error');

      if (!mounted || loadedUid != uid) return;

      setState(() => phoneNotificationsReady = false);

      _message(
        'Unable to enable phone notifications. '
            'Please try again.',
      );
    } finally {
      if (mounted && loadedUid == uid) {
        setState(() => enablingPhoneNotifications = false);
      }
    }
  }

  // =====================================================
  // STUDENT INFORMATION
  // =====================================================

  String _field(List<String> keys) {
    final data = studentData;

    if (data == null) return 'Not available';

    for (final key in keys) {
      final value = data[key];

      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return 'Not available';
  }

  String get studentName {
    final name = _field([
      'student_name',
      'full_name',
      'studentName',
      'fullName',
      'name',
    ]);

    if (name != 'Not available') return name;

    final first = _field(['first_name', 'firstName']);
    final middle = _field(['middle_name', 'middleName']);
    final last = _field(['last_name', 'lastName']);

    final parts = [first, middle, last]
        .where((part) => part != 'Not available')
        .toList();

    return parts.isEmpty ? 'Not available' : parts.join(' ');
  }

  String get studentId => _field([
    'student_id',
    'studentId',
    'studentID',
  ]);

  String get studentCourse => _field([
    'student_course',
    'course',
    'studentCourse',
    'program',
  ]);

  String get studentYear => _field([
    'student_year',
    'year_level',
    'yearLevel',
    'year',
  ]);

  String get studentEmail {
    final email = _field(['email', 'student_email']);

    if (email != 'Not available') return email;

    return currentUser?.email ?? 'Not available';
  }

  String get initials {
    if (studentData == null) return 'ST';

    final words = studentName
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty || studentName == 'Not available') {
      return 'ST';
    }

    if (words.length == 1) {
      return words.first[0].toUpperCase();
    }

    return '${words.first[0]}${words.last[0]}'
        .toUpperCase();
  }

  // =====================================================
  // DIALOGS
  // =====================================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _viewProfile() {
    if (studentData == null || loadingProfile) {
      _message(
        profileError ?? 'Student information is not available.',
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (_) => _ViewProfileDialog(
        name: studentName,
        studentId: studentId,
        course: studentCourse,
        year: studentYear,
        email: studentEmail,
      ),
    );
  }

  void _changePassword() {
    showDialog<void>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
  }

  void _simpleDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // PROFILE CARD
  // =====================================================

  Widget _avatarImage(String? id, double size) {
    final fallback = Center(
      child: Text(initials, style: TextStyle(
        fontSize: size * 0.34, color: accentColor,
        fontWeight: FontWeight.w600,
      )),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: softBlue, shape: BoxShape.circle),
      child: ClipOval(
        child: id == null ? fallback : Image.asset(
          'assets/avatars/$id.png',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }

  Future<void> _chooseAvatar() async {
    final uid = currentUser?.uid;
    if (uid == null || uid != loadedUid || loadingProfile ||
        studentData == null || savingAvatar) return;
    String? selected = avatarId;
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) {
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            title: const Text('Choose your avatar'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _avatarImage(selected, 90),
                    const SizedBox(height: 12),
                    const Text('Personalize your Acadease profile.'),
                    const SizedBox(height: 16),
                    LayoutBuilder(builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 340 ? 5 : 3;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: _avatarIds.length,
                        itemBuilder: (context, index) {
                          final id = _avatarIds[index];
                          final active = selected == id;
                          return Semantics(
                            button: true,
                            selected: active,
                            label: 'Avatar ${index + 1}',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => updateDialog(() => selected = id),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: active ? scheme.primary : scheme.outline,
                                    width: active ? 2 : 1,
                                  ),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipOval(child: Image.asset(
                                      'assets/avatars/$id.png', fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.person),
                                    )),
                                    if (active) Positioned(
                                      right: 0, bottom: 0,
                                      child: CircleAvatar(
                                        radius: 10, backgroundColor: scheme.primary,
                                        child: Icon(Icons.check, size: 14, color: scheme.onPrimary),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }),
                    if (avatarId != null) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(dialogContext, ''),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Remove Avatar'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.error,
                            side: BorderSide(color: scheme.error),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: selected == null || selected == avatarId ? null :
                    () => Navigator.pop(dialogContext, selected),
                style: ElevatedButton.styleFrom(backgroundColor: _blue, foregroundColor: Colors.white),
                child: const Text('Save Avatar'),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || currentUser?.uid != uid || loadedUid != uid ||
        choice == null || savingAvatar) return;
    final removing = choice.isEmpty;
    if (removing) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (confirmContext) => AlertDialog(
          title: const Text('Remove Avatar?'),
          content: const Text(
            'Your profile will display your initials instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(confirmContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(confirmContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(confirmContext).colorScheme.error,
                foregroundColor: Theme.of(confirmContext).colorScheme.onError,
              ),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || loadedUid != uid ||
          currentUser?.uid != uid || savingAvatar) return;
    }
    setState(() => savingAvatar = true);
    try {
      final result = removing
          ? await ApiService.removeAvatar()
          : await ApiService.updateAvatar(avatarId: choice);
      if (!mounted || loadedUid != uid || currentUser?.uid != uid) return;
      if (result['avatar_id'] != choice) throw Exception('Unexpected avatar response');
      setState(() {
        studentData = {...?studentData, 'avatar_id': choice};
      });
      _message(removing ? 'Avatar removed successfully.' : 'Avatar updated successfully.');
    } catch (error) {
      if (mounted && loadedUid == uid && currentUser?.uid == uid) {
        _message(removing ? 'Unable to remove avatar. Please try again.' : 'Unable to save avatar. Please try again.');
      }
    } finally {
      if (mounted && loadedUid == uid) setState(() => savingAvatar = false);
    }
  }

  Widget _avatar(bool desktop) {
    final size = desktop ? 66.0 : 112.0;
    final canEdit = !loadingProfile && studentData != null && currentUser != null && !savingAvatar;
    return SizedBox(
      width: size, height: size,
      child: Stack(
        children: [
          _avatarImage(avatarId, size),
          Positioned(
            right: 0, bottom: 0,
            child: Material(
              color: _blue,
              shape: CircleBorder(side: BorderSide(color: cardBackground, width: 2)),
              child: IconButton(
                tooltip: 'Change avatar',
                onPressed: canEdit ? _chooseAvatar : null,
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(width: desktop ? 28 : 36, height: desktop ? 28 : 36),
                icon: savingAvatar
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Icon(Icons.edit_outlined, color: Colors.white, size: desktop ? 15 : 19),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _studentDetails(bool desktop) {
    return Column(
      crossAxisAlignment: desktop
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          loadingProfile
              ? 'Loading profile...'
              : studentData == null
              ? 'Not available'
              : studentName,
          textAlign: desktop
              ? TextAlign.start
              : TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: primaryText,
          ),
        ),

        const SizedBox(height: 6),

        if (profileError != null)
          Text(
            profileError!,
            textAlign: desktop
                ? TextAlign.start
                : TextAlign.center,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          )
        else ...[
          Text(
            loadingProfile
                ? 'Loading student details...'
                : '$studentId · $studentCourse',
            textAlign: desktop
                ? TextAlign.start
                : TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: secondaryText,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            loadingProfile ? '' : studentYear,
            style: TextStyle(
              fontSize: 13,
              color: secondaryText,
            ),
          ),
        ],
      ],
    );
  }

  Widget _profileCard(bool desktop) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(
          desktop ? 16 : 30,
        ),
        border: Border.all(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          // DESKTOP PROFILE DESIGN
          if (desktop)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                22, 22, 22, 0,
              ),
              child: Row(
                children: [
                  _avatar(true),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _studentDetails(true),
                  ),
                ],
              ),
            )

          // MOBILE PROFILE DESIGN
          else ...[
            SizedBox(
              width: double.infinity,
              height: 172,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  // GRADIENT BACKGROUND
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: const SizedBox(
                      height: 110,
                      child: _AnimatedDashboardGradient(
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),

                  // OVERLAPPING PROFILE AVATAR
                  Positioned(
                    top: 50,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: cardBackground,
                        shape: BoxShape.circle,
                      ),
                      child: _avatar(false),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // STUDENT INFORMATION
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
              ),
              child: _studentDetails(false),
            ),
          ],

          SizedBox(height: desktop ? 24 : 26),

          // VIEW PROFILE BUTTON
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: desktop ? 22 : 24,
            ),
            child: SizedBox(
              width: double.infinity,
              height: desktop ? 44 : 54,
              child: ElevatedButton.icon(
                onPressed: loadingProfile ||
                    studentData == null
                    ? null
                    : _viewProfile,
                icon: const Icon(
                  Icons.visibility_outlined,
                ),
                label: const Text('View Profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: softBlue,
                  foregroundColor: accentColor,
                  disabledBackgroundColor: isDark
                      ? pageBackground
                      : const Color(0xFFF0F2F6),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      desktop ? 12 : 22,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // RETRY BUTTON
          if (profileError != null) ...[
            const SizedBox(height: 10),

            TextButton.icon(
              onPressed: () => _loadForUser(currentUser),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],

          SizedBox(height: desktop ? 22 : 24),
        ],
      ),
    );
  }

  // =====================================================
  // SETTINGS ITEMS
  // =====================================================

  Widget _settingsItem({
    required String title,
    required IconData icon,
    required bool desktop,
    required VoidCallback onTap,
  }) {
    final radius = desktop ? 12.0 : 20.0;

    return Material(
      color: cardBackground,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: desktop ? 14 : 20,
            vertical: desktop ? 13 : 18,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Row(
            children: [
              if (desktop) ...[
                Icon(
                  icon,
                  size: 20,
                  color: accentColor,
                ),
                const SizedBox(width: 12),
              ],

              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: desktop ? 14 : 15,
                    color: primaryText,
                  ),
                ),
              ),

              Icon(
                Icons.chevron_right,
                color: secondaryText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // PHONE NOTIFICATION CARD
  // =====================================================

  Widget _phoneNotificationCard(bool desktop) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? pageBackground
            : const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(
          desktop ? 12 : 20,
        ),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: softBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: accentColor,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notifications',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: primaryText,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      'Get announcement alerts and appointment '
                          'reminders on your device.',
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryText,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Icon(
                phoneNotificationsReady
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
                color: phoneNotificationsReady
                    ? Colors.green
                    : secondaryText,
                size: 17,
              ),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  checkingPhoneNotifications
                      ? 'Checking notification status...'
                      : phoneNotificationsReady
                      ? 'Notification enabled on this device'
                      : 'Push notifications not set up yet',
                  style: TextStyle(
                    fontSize: 12,
                    color: phoneNotificationsReady
                        ? Colors.green.shade700
                        : secondaryText,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: enablingPhoneNotifications ||
                  checkingPhoneNotifications ||
                  currentUser == null
                  ? null
                  : _enablePhoneNotifications,
              icon: (enablingPhoneNotifications || checkingPhoneNotifications)
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : Icon(
                phoneNotificationsReady
                    ? Icons.refresh
                    : Icons.notifications_active_outlined,
              ),
              label: Text(
                checkingPhoneNotifications
                    ? 'Checking...'
                    : enablingPhoneNotifications
                    ? 'Enabling...'
                    : phoneNotificationsReady
                    ? 'Refresh Notification Permission'
                    : 'Enable Notifications',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          Text(
            'Only announcements and appointment reminders '
                'will use phone push notifications. ',
            style: TextStyle(
              fontSize: 11,
              color: secondaryText,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // APPEARANCE SETTINGS
  // =====================================================

  Widget _appearanceCard(bool desktop) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(
          desktop ? 12 : 20,
        ),
        border: Border.all(
          color: scheme.outline,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_outlined,
                color: scheme.primary,
                size: 24,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      'Customize your app theme',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.themeMode,
            builder: (context, mode, child) {
              return RadioGroup<ThemeMode>(
                groupValue: mode,
                onChanged: (value) {
                  if (value != null) {
                    ThemeController.setTheme(value);
                  }
                },
                child: Column(
                  children: [
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.light,
                      activeColor: scheme.primary,
                      secondary: const Icon(
                        Icons.light_mode_outlined,
                      ),
                      title: const Text('Light mode'),
                    ),

                    RadioListTile<ThemeMode>(
                      value: ThemeMode.dark,
                      activeColor: scheme.primary,
                      secondary: const Icon(
                        Icons.dark_mode_outlined,
                      ),
                      title: const Text('Dark mode'),
                    ),

                    RadioListTile<ThemeMode>(
                      value: ThemeMode.system,
                      activeColor: scheme.primary,
                      secondary: const Icon(
                        Icons.devices_outlined,
                      ),
                      title: const Text('System default'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // =====================================================
  // PREFERENCES
  // =====================================================

  Widget _preferences(bool desktop) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(desktop ? 20 : 0),
      decoration: BoxDecoration(
        color: desktop
            ? cardBackground
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: desktop
            ? Border.all(
          color: borderColor,
          width: 1.5,
        )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Preferences',
            style: TextStyle(
              fontSize: desktop ? 18 : 20,
              fontWeight: FontWeight.bold,
              color: primaryText,
            ),
          ),

          const SizedBox(height: 18),

          _appearanceCard(desktop),

          const SizedBox(height: 14),

          // IN-APP NOTIFICATIONS
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: cardBackground,
              borderRadius: BorderRadius.circular(
                desktop ? 12 : 24,
              ),
              border: Border.all(
                color: borderColor,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                if (desktop) ...[
                  Icon(
                    Icons.notifications_outlined,
                    color: accentColor,
                  ),

                  const SizedBox(width: 12),
                ],

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Notification preferences',
                      ),

                      const SizedBox(height: 6),

                      Text(
                        'Optional in-app alerts',
                        style: TextStyle(
                          fontSize: 12,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),

                if (loadingPreferences ||
                    savingPreferences)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                else
                  Checkbox(
                    value: notificationsEnabled,
                    activeColor: accentColor,
                    onChanged: preferenceError != null
                        ? null
                        : (value) {
                      if (value != null) {
                        _updatePreferences(value);
                      }
                    },
                  ),
              ],
            ),
          ),

          if (preferenceError != null) ...[
            const SizedBox(height: 8),

            Text(
              preferenceError!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
              ),
            ),

            TextButton.icon(
              onPressed: currentUser == null
                  ? null
                  : () => _loadPreferences(
                currentUser!.uid,
              ),
              icon: const Icon(
                Icons.refresh,
                size: 18,
              ),
              label: const Text('Retry preferences'),
            ),
          ],

          const SizedBox(height: 14),

          // PHONE PUSH NOTIFICATIONS
          KeyedSubtree(
            key: _notificationSettingsKey,
            child: _phoneNotificationCard(desktop),
          ),

          const SizedBox(height: 14),

          _settingsItem(
            title: 'Change Password',
            icon: Icons.lock_outline,
            desktop: desktop,
            onTap: _changePassword,
          ),

          const SizedBox(height: 12),

          _settingsItem(
            title: 'Help and Support',
            icon: Icons.help_outline,
            desktop: desktop,
            onTap: () => _simpleDialog(
              'Help and Support',
              'Contact the registrar office for assistance.',
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // UPDATED MOBILE GRADIENT HEADER
  // =====================================================

  Widget _mobileHeader() {
    return _AnimatedDashboardGradient(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 22,
      ),
      child: Row(
        children: [
          // PROFILE ICON
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.16,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),

          const SizedBox(width: 12),

          // HEADER TITLE
          const Expanded(
            child: Text(
              'Profile & settings',
              maxLines: 2,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.2,
              ),
            ),
          ),

          const SizedBox(width: 10),

          // NOTIFICATION BELL
          Container(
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
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                      const NotificationsScreen(),
                    ),
                  ),
                  icon: const Icon(
                    Icons.notifications_none,
                    color: Color(0xFF071E42),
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

  // =====================================================
  // RESPONSIVE SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: pageBackground,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 600;

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  if (!desktop) _mobileHeader(),

                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      desktop ? 28 : 24,
                      desktop ? 26 : 24,
                      desktop ? 28 : 24,
                      30,
                    ),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        // DESKTOP HEADER
                        // ================= DESKTOP HEADER =================

                        if (desktop) ...[
                          const SizedBox(height: 6),

                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: softBlue,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.person_outline_rounded,
                                  color: accentColor,
                                  size: 27,
                                ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  'Profile & settings',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 26),
                        ],

                        // DESKTOP LAYOUT
                        if (desktop)
                          Row(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 4,
                                child: _profileCard(true),
                              ),

                              const SizedBox(width: 20),

                              Expanded(
                                flex: 5,
                                child: _preferences(true),
                              ),
                            ],
                          )

                        // MOBILE LAYOUT
                        else ...[
                          _profileCard(false),

                          const SizedBox(height: 42),

                          _preferences(false),

                          const SizedBox(height: 30),

                          // MOBILE LOG OUT BUTTON
                          if (widget.onLogout != null)
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: OutlinedButton.icon(
                                onPressed: widget.onLogout,
                                icon: const Icon(
                                  Icons.logout,
                                  color: Colors.red,
                                ),
                                label: const Text(
                                  'Log Out',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight:
                                    FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                                style:
                                OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: Colors.red,
                                    width: 1.5,
                                  ),
                                  shape:
                                  RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(
                                      20,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// =====================================================
// READ-ONLY STUDENT PROFILE
// =====================================================

class _ViewProfileDialog extends StatelessWidget {
  final String name;
  final String studentId;
  final String course;
  final String year;
  final String email;

  const _ViewProfileDialog({
    required this.name,
    required this.studentId,
    required this.course,
    required this.year,
    required this.email,
  });

  Widget _info(
      BuildContext context,
      String label,
      String value,
      IconData icon,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Theme.of(context).brightness ==
                  Brightness.dark
                  ? const Color(0xFF253B60)
                  : const Color(0xFFEAF1FF),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 19,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 5),

                SelectableText(
                  value,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor:
      Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      title: Row(
        children: [
          Icon(
            Icons.account_circle_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              'Student Profile',
              style: TextStyle(
                color:
                Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                'Your registered student information',
                style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness ==
                      Brightness.dark
                      ? Theme.of(context)
                      .scaffoldBackgroundColor
                      : const Color(0xFFF8FAFE),
                  border: Border.all(
                    color:
                    Theme.of(context).colorScheme.outline,
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    _info(
                      context,
                      'Full Name',
                      name,
                      Icons.person_outline,
                    ),

                    const Divider(),

                    _info(
                      context,
                      'Student ID',
                      studentId,
                      Icons.badge_outlined,
                    ),

                    const Divider(),

                    _info(
                      context,
                      'Course',
                      course,
                      Icons.school_outlined,
                    ),

                    const Divider(),

                    _info(
                      context,
                      'Year Level',
                      year,
                      Icons.calendar_today_outlined,
                    ),

                    const Divider(),

                    _info(
                      context,
                      'Email Address',
                      email,
                      Icons.email_outlined,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Text(
                'This information is view-only. '
                    'Contact the registrar office if you '
                    'need to correct your details.',
                style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

// =====================================================
// CHANGE PASSWORD
// =====================================================

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState
    extends State<_ChangePasswordDialog> {
  final formKey = GlobalKey<FormState>();

  final currentController = TextEditingController();
  final newController = TextEditingController();
  final confirmController = TextEditingController();

  bool showCurrent = false;
  bool showNew = false;
  bool showConfirm = false;
  bool loading = false;

  @override
  void dispose() {
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(
      String label,
      bool visible,
      VoidCallback toggle,
      ) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      suffixIcon: IconButton(
        onPressed: toggle,
        icon: Icon(
          visible
              ? Icons.visibility_off
              : Icons.visibility,
        ),
      ),
    );
  }

  Future<void> _updatePassword() async {
    if (loading || !formKey.currentState!.validate()) {
      return;
    }

    setState(() => loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null || user.email == null) {
        throw FirebaseAuthException(
          code: 'no-user',
          message: 'Please sign in again.',
        );
      }

      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentController.text,
      );

      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newController.text);

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (successContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Colors.green,
                ),

                SizedBox(width: 10),

                Expanded(
                  child: Text('Updated Successfully'),
                ),
              ],
            ),
            content: const Text(
              'Your password has been updated successfully.',
            ),
            actions: [
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(successContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (error) {
      String message;

      switch (error.code) {
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Current password is incorrect.';
          break;

        case 'weak-password':
          message = 'Please choose a stronger password.';
          break;

        case 'too-many-requests':
          message = 'Too many attempts. Try again later.';
          break;

        case 'requires-recent-login':
          message = 'Please sign in again and retry.';
          break;

        default:
          message =
              error.message ?? 'Unable to update password.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (error) {
      debugPrint('Password update error: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update password.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text('Change Password'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // CURRENT PASSWORD
                TextFormField(
                  controller: currentController,
                  obscureText: !showCurrent,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: _decoration(
                    'Current Password',
                    showCurrent,
                        () => setState(
                          () => showCurrent = !showCurrent,
                    ),
                  ),
                  validator: (value) =>
                  value == null || value.isEmpty
                      ? 'Enter current password'
                      : null,
                ),

                const SizedBox(height: 16),

                // NEW PASSWORD
                TextFormField(
                  controller: newController,
                  obscureText: !showNew,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: _decoration(
                    'New Password',
                    showNew,
                        () => setState(
                          () => showNew = !showNew,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Enter new password';
                    }

                    if (value.length < 8) {
                      return 'Use at least 8 characters';
                    }

                    if (value == currentController.text) {
                      return 'Choose a different password';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // CONFIRM NEW PASSWORD
                TextFormField(
                  controller: confirmController,
                  obscureText: !showConfirm,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: _decoration(
                    'Confirm New Password',
                    showConfirm,
                        () => setState(
                          () => showConfirm = !showConfirm,
                    ),
                  ),
                  validator: (value) =>
                  value != newController.text
                      ? 'Passwords do not match'
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: loading
              ? null
              : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: loading ? null : _updatePassword,
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
          ),
          child: loading
              ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
              : const Text('Update Password'),
        ),
      ],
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
